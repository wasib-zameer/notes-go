import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'wobbly.dart';

/// A hand-drawn tick box (checklist item), painted rather than a font glyph so
/// it looks the same on every phone.
///
/// Ticked boxes are filled with [accent] and show a [tick] mark; with
/// [solid] off they stay an outline with an ink tick (toolbar icon).
class TickBox extends StatelessWidget {
  final bool done;
  final double size;
  final Color color;
  final Color accent;
  final Color tick;
  final Color fill;
  final bool solid;
  final Wob variant;

  const TickBox({
    super.key,
    required this.done,
    this.size = 16,
    this.color = Ng.ink,
    this.accent = Ng.rust,
    this.tick = Ng.note,
    this.fill = const Color(0x99FFFFFF),
    this.solid = true,
    this.variant = Wob.a,
  });

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _TickBoxPainter(done, color, accent, tick, fill, solid, variant),
      );
}

class _TickBoxPainter extends CustomPainter {
  final bool done;
  final Color color;
  final Color accent;
  final Color tick;
  final Color fill;
  final bool solid;
  final Wob variant;
  const _TickBoxPainter(this.done, this.color, this.accent, this.tick, this.fill, this.solid, this.variant);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final stroke = (s * .1).clamp(1.4, 2.2);
    final filled = done && solid;
    final box = wobRRect((Offset.zero & size).deflate(stroke / 2), variant);
    canvas.drawRRect(box, Paint()..color = filled ? accent : fill);
    canvas.drawRRect(
      box,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = filled ? accent : color,
    );
    if (!done) return;
    final path = Path()
      ..moveTo(s * .24, s * .53)
      ..lineTo(s * .43, s * .72)
      ..lineTo(s * .78, s * .30);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * .14
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = filled ? tick : color,
    );
  }

  @override
  bool shouldRepaint(_TickBoxPainter o) =>
      o.done != done ||
      o.color != color ||
      o.accent != accent ||
      o.tick != tick ||
      o.fill != fill ||
      o.solid != solid ||
      o.variant != variant;
}
