import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'atlas.dart';
import 'book.dart';

void main() => runApp(const PageWalker());

class PageWalker extends StatelessWidget {
  const PageWalker({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'PageWalker',
    theme: ThemeData(
      fontFamily: Platform.isWindows ? 'Microsoft YaHei' : null,
      colorScheme: ColorScheme.fromSeed(
        seedColor: pine,
        primary: pine,
        surface: paper,
      ),
      scaffoldBackgroundColor: linen,
      dividerColor: line,
      iconTheme: const IconThemeData(color: pine),
    ),
    home: const Reader(),
  );
}

class Reader extends StatefulWidget {
  const Reader({super.key});
  @override
  State<Reader> createState() => _ReaderState();
}

class _ReaderState extends State<Reader> {
  Book? current;
  Book get book => current!;
  int index = 0;
  Passage get page => book.pages[index];
  Visit? get visit => page.visit == null ? null : book.stops[page.visit!];
  bool busy = false, compact = false, hideMap = false;
  String? failure;
  double fontSize = 20;
  Directory? folder;
  Future<void> writes = Future.value();
  final readerScroll = ScrollController();

  @override
  void dispose() {
    readerScroll.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    load(true);
  }

  Future<void> load(bool sample) async {
    if (busy) return;
    setState(() {
      busy = true;
      failure = null;
    });
    try {
      final next = await (sample ? sampleBook() : pickBook());
      if (next == null) return;
      int saved = 0;
      try {
        await writes;
        folder ??= await progressFolder();
        final f = File('${folder!.path}/${next.id}.txt');
        if (await f.exists()) saved = int.tryParse(await f.readAsString()) ?? 0;
      } on FileSystemException {
        folder = null;
      }
      if (mounted) {
        setState(() {
          current = next;
          index = saved.clamp(0, next.pages.length - 1);
        });
      }
    } catch (e) {
      if (!mounted) return;
      final msg = e is FormatException
          ? e.message
          : '无法打开文本，请检查 UTF-8 编码、4 MB 限制及本地解析库。';
      if (current == null) {
        failure = msg;
      } else {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
      debugPrint('$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void go(int next) {
    if (next < 0 || next >= book.pages.length || next == index) return;
    if (readerScroll.hasClients) readerScroll.jumpTo(0);
    setState(() => index = next);
    if (folder == null) return;
    final file = File('${folder!.path}/${book.id}.txt');
    writes = writes.then((_) async {
      try {
        await file.writeAsString('$next');
      } on FileSystemException {
        folder = null;
      }
    });
  }

  Future<void> toggleWindow() async {
    final next = !compact;
    if (next) setState(() => compact = true);
    try {
      await host.invokeMethod<void>('compact', next);
      if (mounted) setState(() => compact = next);
    } on PlatformException {
      if (mounted) {
        setState(() => compact = !next);
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('无法切换置顶小窗')));
      }
    }
  }

  void history() {
    final last = page.visit;
    if (last == null) return;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: last + 1,
          itemBuilder: (ctx, i) {
            final s = book.stops[last - i];
            return ListTile(
              leading: Icon(
                i == 0 ? Icons.location_on : Icons.place_outlined,
                color: pine,
              ),
              title: Text(s.place),
              subtitle: Text(
                '第 ${s.page + 1} 段 · ${s.evidence}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(Icons.arrow_forward_rounded),
              onTap: () {
                Navigator.pop(ctx);
                go(s.page);
              },
            );
          },
        ),
      ),
    );
  }

  Widget header(bool narrow) {
    return Row(
      children: [
        Image.asset(
          'assets/traveler.png',
          height: 38,
          filterQuality: FilterQuality.none,
        ),
        const SizedBox(width: 8),
        const Expanded(
          child: Text(
            'PageWalker',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Georgia',
              fontSize: 24,
              color: pine,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        if (!narrow)
          TextButton.icon(
            onPressed: () => load(true),
            icon: const Icon(Icons.auto_stories_outlined, size: 19),
            label: const Text('示例故事'),
          ),
        if (!narrow) const SizedBox(width: 10),
        if (narrow)
          IconButton(
            tooltip: '导入 TXT',
            onPressed: () => load(false),
            icon: const Icon(Icons.file_open_outlined),
          )
        else
          OutlinedButton.icon(
            onPressed: () => load(false),
            icon: const Icon(Icons.file_open_outlined, size: 18),
            label: const Text('导入 TXT'),
          ),
        if (Platform.isWindows)
          IconButton(
            tooltip: '置顶小窗',
            icon: const Icon(Icons.picture_in_picture_alt_rounded),
            onPressed: toggleWindow,
          ),
        PopupMenuButton<String>(
          tooltip: '阅读选项',
          icon: const Icon(Icons.more_horiz),
          onSelected: (v) {
            switch (v) {
              case 'demo':
                load(true);
              case 'start':
                go(0);
              case 'size':
                setState(
                  () => fontSize = fontSize == 24
                      ? 17
                      : fontSize == 20
                      ? 24
                      : 20,
                );
              case 'map':
                setState(() => hideMap = !hideMap);
            }
          },
          itemBuilder: (_) => [
            if (narrow)
              const PopupMenuItem(value: 'demo', child: Text('打开示例故事')),
            const PopupMenuItem(value: 'start', child: Text('回到开头')),
            PopupMenuItem(
              value: 'size',
              child: Text('切换字号  ·  ${fontSize.toInt()}'),
            ),
            PopupMenuItem(value: 'map', child: Text(hideMap ? '展开地图' : '收起地图')),
          ],
        ),
      ],
    );
  }

  Widget prose(bool small) {
    final parts = page.chapter.split(RegExp(r'\s+'));
    final heading = parts.length > 1 ? parts.skip(1).join(' ') : page.chapter;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.bookmark_rounded, color: ochre, size: 18),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                [book.title, if (parts.length > 1) parts.first].join('   /   '),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ochre,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: small ? 10 : 18),
        Text(
          heading,
          style: TextStyle(
            fontSize: small ? 24 : 32,
            fontWeight: FontWeight.bold,
            color: ink,
            letterSpacing: 1.2,
          ),
        ),
        SizedBox(height: small ? 12 : 23),
        SelectableText(
          page.text,
          key: ValueKey(index),
          style: TextStyle(
            fontFamily: Platform.isWindows ? 'SimSun' : null,
            fontSize: fontSize,
            height: 1.95,
            color: ink,
            letterSpacing: 0.45,
          ),
        ),
      ],
    );
  }

  Widget placeLine() {
    final name = visit?.place;
    return Row(
      children: [
        const Icon(Icons.place_rounded, color: pine, size: 20),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            name ?? '尚未识别地点',
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 17,
              color: pine,
            ),
          ),
        ),
        if (page.goal != null)
          Flexible(
            child: Text(
              '计划去 ${page.goal}',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: ochre),
            ),
          ),
      ],
    );
  }

  Widget mapPanel({bool small = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(child: placeLine()),
            if (compact)
              IconButton(
                tooltip: '返回阅读器',
                onPressed: toggleWindow,
                icon: const Icon(Icons.open_in_full, size: 20),
              )
            else
              TextButton(
                onPressed: visit == null ? null : history,
                child: const Text('查看足迹'),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Valley(book: book, index: index),
        if (!small && !compact) ...[
          const SizedBox(height: 16),
          Text(
            visit == null
                ? '可识别“抵达、来到、走进”等明确移动语句。'
                : '第 ${visit!.page + 1} 段  ·  ${visit!.evidence}',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: muted, fontSize: 14, height: 1.6),
          ),
          if (visit != null) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (
                  int i = (page.visit! - 2).clamp(0, page.visit!);
                  i <= page.visit!;
                  i++
                )
                  ActionChip(
                    backgroundColor: i == page.visit
                        ? const Color(0xffdeebd9)
                        : paper,
                    side: BorderSide.none,
                    label: Text(
                      book.stops[i].place,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: () => go(book.stops[i].page),
                  ),
              ],
            ),
          ],
        ],
      ],
    );
  }

  Widget navigation(bool narrow) {
    final n = book.pages.length;
    return Row(
      children: [
        IconButton(
          tooltip: '上一段',
          onPressed: index == 0 ? null : () => go(index - 1),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        if (!narrow) const SizedBox(width: 8),
        Text(
          '${index + 1} / $n',
          style: const TextStyle(color: muted, fontSize: 13),
        ),
        Expanded(
          child: Slider(
            min: 0,
            max: n == 1 ? 1 : n - 1.0,
            value: index.toDouble(),
            onChanged: n == 1 ? null : (v) => go(v.round()),
          ),
        ),
        if (narrow)
          IconButton.filled(
            tooltip: '下一段',
            onPressed: index == n - 1 ? null : () => go(index + 1),
            icon: Icon(
              Icons.arrow_forward,
              color: index == n - 1 ? null : Colors.white,
            ),
          )
        else
          FilledButton.icon(
            onPressed: n == 1 ? null : () => go(index == n - 1 ? 0 : index + 1),
            icon: Icon(
              index == n - 1 ? Icons.replay : Icons.arrow_forward,
              size: 18,
            ),
            label: Text(index == n - 1 ? '从头读' : '下一段'),
          ),
      ],
    );
  }

  Widget layout(BuildContext context, BoxConstraints size) {
    final small = size.maxWidth < 800;
    if (compact) {
      return Column(
        children: [
          Expanded(child: SingleChildScrollView(child: mapPanel(small: true))),
          navigation(true),
        ],
      );
    }
    final pad = small ? 18.0 : 32.0;
    final text = prose(small);
    return Column(
      children: [
        header(small),
        SizedBox(height: small ? 8 : 20),
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: paper,
              border: Border.all(color: line),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(pad, pad, pad, 12),
              child: Column(
                children: [
                  Expanded(
                    child: small || hideMap
                        ? SingleChildScrollView(
                            controller: readerScroll,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (!hideMap) ...[
                                  mapPanel(small: true),
                                  const SizedBox(height: 22),
                                ] else
                                  TextButton(
                                    onPressed: () =>
                                        setState(() => hideMap = false),
                                    child: placeLine(),
                                  ),
                                text,
                              ],
                            ),
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 11,
                                child: SingleChildScrollView(
                                  key: ValueKey('text-${book.id}-$index'),
                                  child: text,
                                ),
                              ),
                              const SizedBox(width: 38),
                              Expanded(
                                flex: 10,
                                child: SingleChildScrollView(child: mapPanel()),
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 10),
                  const Divider(color: line),
                  navigation(small),
                ],
              ),
            ),
          ),
        ),
        if (!small)
          const Padding(
            padding: EdgeInsets.only(top: 14),
            child: Text(
              '←  →  翻段      ·      仅在本机解析      ·      位置由关键词推断',
              style: TextStyle(fontSize: 13, color: muted),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final inset = compact
        ? 10.0
        : width < 800
        ? 12.0
        : 28.0;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1190, maxHeight: 860),
            child: Padding(
              padding: EdgeInsets.all(inset),
              child: busy
                  ? const Center(child: CircularProgressIndicator())
                  : current == null
                  ? Center(child: Text(failure ?? '正在打开…'))
                  : CallbackShortcuts(
                      bindings: {
                        const SingleActivator(
                          LogicalKeyboardKey.arrowRight,
                        ): () =>
                            go(index + 1),
                        const SingleActivator(
                          LogicalKeyboardKey.arrowLeft,
                        ): () =>
                            go(index - 1),
                        if (compact)
                          const SingleActivator(LogicalKeyboardKey.escape):
                              toggleWindow,
                      },
                      child: Focus(
                        autofocus: true,
                        child: LayoutBuilder(builder: layout),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
