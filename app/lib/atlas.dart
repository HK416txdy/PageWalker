import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show listEquals;

import 'book.dart';

const pine = Color(0xff194e40);
const ink = Color(0xff263e36);
const muted = Color(0xff64746a);
const ochre = Color(0xff94511d);
const paper = Color(0xfffffdf6);
const line = Color(0xffdcded1);
const linen = Color(0xfff4f3ea);

const demoPoints = {
  '红瓦旅店': Offset(83, 94),
  '旧木桥': Offset(158, 94),
  '东岸路标': Offset(204, 94),
  '松林': Offset(263, 67),
};

Offset point(String name, Book book) {
  if (demoPoints.containsKey(name)) return demoPoints[name]!;
  // Coordinates are illustrative. A place keeps its position on replay.
  const others = [
    Offset(40, 100),
    Offset(82, 138),
    Offset(119, 95),
    Offset(189, 94),
    Offset(230, 86),
    Offset(260, 72),
    Offset(19, 97),
    Offset(143, 93),
  ];
  final slot = book.mapSlots[name] ?? 0;
  return others[slot % others.length];
}

class Valley extends StatelessWidget {
  const Valley({super.key, required this.book, required this.index});
  final Book book;
  final int index;
  @override
  Widget build(BuildContext context) {
    final page = book.pages[index];
    final stop = page.visit;
    final at = stop == null ? null : point(book.stops[stop].place, book);
    final path = stop == null
        ? <Offset>[]
        : book.stops
              .skip((stop - 63).clamp(0, stop))
              .take(64.clamp(1, stop + 1))
              .map((s) => point(s.place, book))
              .toList();
    final goal = page.goal;
    return AspectRatio(
      aspectRatio: 288 / 160,
      child: LayoutBuilder(
        builder: (context, box) {
          final scale = box.maxWidth / 288;
          return ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/valley.png',
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.none,
                ),
                CustomPaint(
                  painter: RouteInk(
                    path,
                    goal == null ? null : point(goal, book),
                  ),
                ),
                if (at != null)
                  AnimatedPositioned(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 360),
                    curve: Curves.easeInOut,
                    left: (at.dx - 14) * scale,
                    top: (at.dy - 31) * scale,
                    width: 28 * scale,
                    height: 34 * scale,
                    child: Image.asset(
                      'assets/traveler.png',
                      filterQuality: FilterQuality.none,
                      semanticLabel: '当前位置 ${book.stops[stop!].place}',
                    ),
                  ),
                Positioned(
                  top: 10,
                  left: 10,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xda163c33),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Text(
                        book.title == '河谷来信' ? '青溪河谷' : '河谷示意图',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class RouteInk extends CustomPainter {
  RouteInk(this.path, this.goal);
  final List<Offset> path;
  final Offset? goal;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 288);
    final brush = Paint()..color = const Color(0xcc874325);
    for (int i = 1; i < path.length; i++) {
      final span = path[i] - path[i - 1];
      for (double d = 4; d < span.distance - 4; d += 5) {
        canvas.drawCircle(
          path[i - 1] + span * (d / span.distance),
          1.12,
          brush,
        );
      }
    }
    for (final p in path.toSet()) {
      canvas.drawCircle(p, 3.4, brush..color = const Color(0xff733923));
      canvas.drawCircle(p, 2, brush..color = const Color(0xffffe49d));
    }
    if (goal != null) {
      canvas.drawCircle(goal!, 5, brush..color = const Color(0xff194e40));
      canvas.drawCircle(goal!, 3, brush..color = const Color(0xffffdc72));
    }
  }

  @override
  bool shouldRepaint(RouteInk old) =>
      old.goal != goal || !listEquals(old.path, path);
}
