import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';

const host = MethodChannel('pagewalker/host');
const maxBytes = 4 * 1024 * 1024;

class Passage {
  final String chapter;
  final String text;
  final int? visit;
  final String? goal;
  Passage(Map<String, dynamic> json)
    : chapter = json['chapter'],
      text = json['text'],
      visit = json['visit'],
      goal = json['goal'];
}

class Visit {
  final String place;
  final String evidence;
  final int page;
  Visit(Map<String, dynamic> json)
    : place = json['place'],
      evidence = json['evidence'],
      page = json['page'];
}

class Book {
  final String title;
  final List<Passage> pages;
  final List<Visit> stops;
  final String id;
  // Assign slots on first mention so replay and plans share coordinates.
  late final Map<String, int> mapSlots = _indexPlaces();

  Map<String, int> _indexPlaces() {
    final slots = <String, int>{};
    var next = 0;
    for (final page in pages) {
      while (next <= (page.visit ?? -1)) {
        slots.putIfAbsent(stops[next++].place, () => slots.length);
      }
      if (page.goal != null) {
        slots.putIfAbsent(page.goal!, () => slots.length);
      }
    }
    return slots;
  }

  Book(this.title, this.id, Map<String, dynamic> data)
    : pages = (data['pages'] as List)
          .cast<Map<String, dynamic>>()
          .map(Passage.new)
          .toList(),
      stops = (data['stops'] as List)
          .cast<Map<String, dynamic>>()
          .map(Visit.new)
          .toList();
}

Future<Book?> pickBook() async {
  final file = await host.invokeMethod<Object>('openText');
  if (file == null) return null;
  if (file is String) {
    final input = File(file);
    if (await input.length() > maxBytes) {
      throw const FormatException('文件超过 4 MB，请分卷导入');
    }
    return parseText(input.uri.pathSegments.last, await input.readAsBytes());
  }
  final data = file as List;
  return parseText(data.first as String, data.last as Uint8List);
}

Future<Book> sampleBook() async {
  final data = await rootBundle.load('assets/story.txt');
  return parseText(
    '河谷来信',
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
}

// Copy the native response once, on a worker isolate. No Flutter pointers persist.
Future<Book> parseText(String title, Uint8List bytes) => Isolate.run(() {
  if (bytes.length > maxBytes) throw const FormatException('文件超过 4 MB，请分卷导入');
  final String text;
  try {
    text = utf8.decode(bytes);
  } on FormatException {
    throw const FormatException('请将 TXT 文件另存为 UTF-8 编码');
  }
  if (text.contains('\u0000') || text.trim().isEmpty) {
    throw const FormatException('请选择含有正文的 UTF-8 TXT 文件');
  }
  // Keep pathological inputs with millions of tiny lines from expanding
  // into millions of page objects during the native JSON round trip.
  if (LineSplitter.split(text).skip(80000).isNotEmpty) {
    throw const FormatException('段落过多，请分卷导入（每卷最多 8 万行）');
  }
  final lib = DynamicLibrary.open(
    Platform.isWindows ? 'pagewalker_core.dll' : 'libpagewalker_core.so',
  );
  final parse = lib
      .lookupFunction<
        Pointer<Utf8> Function(Pointer<Utf8>),
        Pointer<Utf8> Function(Pointer<Utf8>)
      >('pw_parse');
  final release = lib
      .lookupFunction<
        Void Function(Pointer<Utf8>),
        void Function(Pointer<Utf8>)
      >('pw_free');
  final input = text.toNativeUtf8();
  Pointer<Utf8> result = nullptr;
  try {
    result = parse(input);
    if (result == nullptr) throw const FormatException('无法解析正文');
    final book = Book(
      title.replaceFirst(RegExp(r'\.txt$', caseSensitive: false), ''),
      sha256.convert(bytes).toString(),
      jsonDecode(result.toDartString()),
    );
    if (book.pages.isEmpty) throw const FormatException('没有找到可阅读的段落');
    return book;
  } finally {
    malloc.free(input);
    if (result != nullptr) release(result);
  }
});

// Only reading positions are persisted, never the book.
Future<Directory> progressFolder() async {
  final root = Platform.isWindows
      ? Platform.environment['LOCALAPPDATA']!
      : (await host.invokeMethod<String>('storage'))!;
  return Directory('$root/PageWalker').create(recursive: true);
}
