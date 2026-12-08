import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../theme/app_theme.dart';

/// The paper "desk" background: base colour + two layers of tiny dots
/// (6px and 9px grids), switched off by the "Paper texture" setting.
class Desk extends StatelessWidget {
  final Widget child;
  final Color? color;
  final bool? grain;
  const Desk({super.key, required this.child, this.color, this.grain});

  @override
  Widget build(BuildContext context) {
    final t = NgTheme.of(context);
    final showGrain = grain ?? t.grain;
    return ColoredBox(
      color: color ?? t.c.paper,
      child: showGrain
          ? CustomPaint(painter: const _GrainPainter(), isComplex: true, child: child)
          : child,
    );
  }
}

class _GrainPainter extends CustomPainter {
  const _GrainPainter();

  static const _a = Color(0x17786446); // rgba(120,100,70,.09)
  static const _b = Color(0x0D8B4513); // rgba(139,69,19,.05)

  @override
  void paint(Canvas canvas, Size size) {
    final pa = <Offset>[];
    for (double y = 3; y < size.height; y += 6) {
      for (double x = 3; x < size.width; x += 6) {
        pa.add(Offset(x, y));
      }
    }
    final pb = <Offset>[];
    for (double y = 8.5 - 9; y < size.height; y += 9) {
      for (double x = 7.5 - 9; x < size.width; x += 9) {
        pb.add(Offset(x, y));
      }
    }
    final p = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.3;
    canvas.drawPoints(ui.PointMode.points, pa, p..color = _a);
    canvas.drawPoints(ui.PointMode.points, pb, p..color = _b);
  }

  @override
  bool shouldRepaint(_GrainPainter oldDelegate) => false;
}

/// Ruled notebook lines + rust margin line, as in the editor paper.
class RuledPainter extends CustomPainter {
  final double marginX;
  final double lineGap;
  final double firstLine;
  const RuledPainter({this.marginX = 30, this.lineGap = 28, this.firstLine = 27});

  @override
  void paint(Canvas canvas, Size size) {
    final lines = Paint()
      ..color = const Color(0x214A4A4A) // rgba(74,74,74,.13)
      ..strokeWidth = 1;
    for (double y = firstLine + .5; y < size.height; y += lineGap) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), lines);
    }
    final margin = Paint()
      ..color = const Color(0x598B4513) // rgba(139,69,19,.35)
      ..strokeWidth = 1.5;
    canvas.drawLine(Offset(marginX + .75, 0), Offset(marginX + .75, size.height), margin);
  }

  @override
  bool shouldRepaint(RuledPainter old) => old.marginX != marginX || old.lineGap != lineGap;
}

/// Note paper pattern: ruled (lines + rust margin), plain (margin only),
/// graph (squares) or dotted (dot grid). Graph & dotted are NotesGo Pro.
class PaperPainter extends CustomPainter {
  final String pattern;

  /// A y the ruled lines (and grid / dot rows) pass through, so they can sit
  /// just under the writing. Null keeps the default spacing from the top.
  final double? lineY;

  const PaperPainter({this.pattern = 'ruled', this.lineY});

  /// First line at or below the top for a [gap] spaced pattern.
  double _first(double fallback, double gap) {
    final y = lineY;
    if (y == null) return fallback;
    final r = y % gap;
    return r < 1 ? r + gap : r;
  }

  static const _line = Color(0x214A4A4A); // rgba(74,74,74,.13)
  static const _margin = Color(0x598B4513); // rgba(139,69,19,.35)

  @override
  void paint(Canvas canvas, Size size) {
    switch (pattern) {
      case 'graph':
        final p = Paint()
          ..color = const Color(0x1C4A6A8A)
          ..strokeWidth = 1;
        for (double y = _first(13.5, 14); y < size.height; y += 14) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
        }
        for (double x = 13.5; x < size.width; x += 14) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
        }
        break;
      case 'dotted':
        final pts = <Offset>[];
        for (double y = _first(14, 14); y < size.height; y += 14) {
          for (double x = 14; x < size.width; x += 14) {
            pts.add(Offset(x, y));
          }
        }
        canvas.drawPoints(
          ui.PointMode.points,
          pts,
          Paint()
            ..color = const Color(0x4D4A4A4A)
            ..strokeWidth = 2.2
            ..strokeCap = StrokeCap.round,
        );
        break;
      case 'plain':
        break;
      default: // ruled
        final lines = Paint()
          ..color = _line
          ..strokeWidth = 1;
        for (double y = _first(27.5, 28); y < size.height; y += 28) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), lines);
        }
    }
    if (pattern == 'ruled' || pattern == 'plain') {
      canvas.drawLine(
        const Offset(30.75, 0),
        Offset(30.75, size.height),
        Paint()
          ..color = _margin
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(PaperPainter old) => old.pattern != pattern || old.lineY != lineY;
}

/// Rounds its child's height up to whole [step]s, so whatever comes after it
/// starts on a ruled row (the note editor's body text lines up with the
/// paper's lines however tall the title and chips above it are).
class SnapToRows extends SingleChildRenderObjectWidget {
  final double step;
  const SnapToRows({super.key, required this.step, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => RenderSnapToRows(step);

  @override
  void updateRenderObject(BuildContext context, RenderSnapToRows renderObject) => renderObject.step = step;
}

/// Render object for [SnapToRows].
class RenderSnapToRows extends RenderProxyBox {
  RenderSnapToRows(this._step);

  double _step;
  set step(double v) {
    if (v == _step) return;
    _step = v;
    markNeedsLayout();
  }

  // The small slack keeps float noise (168.0000001) from adding a whole row.
  double _snap(double h) => (h / _step - .001).ceil().clamp(0, 1 << 20) * _step;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final s = child?.getDryLayout(constraints.copyWith(minHeight: 0)) ?? constraints.smallest;
    return constraints.constrain(Size(s.width, _snap(s.height)));
  }

  @override
  void performLayout() {
    final c = child;
    if (c == null) {
      size = constraints.smallest;
      return;
    }
    c.layout(constraints.copyWith(minHeight: 0), parentUsesSize: true);
    size = constraints.constrain(Size(c.size.width, _snap(c.size.height)));
  }
}

/// Hand-drawn squiggle underline (rust) under page titles.
/// [progress] 0…1 draws it partially (used by the splash animation).
class Squiggle extends StatelessWidget {
  final double width;
  final Color color;
  final double strokeWidth;
  final double progress;
  const Squiggle({super.key, this.width = 150, this.color = Ng.rust, this.strokeWidth = 2, this.progress = 1});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(width, 10),
        painter: _SquigglePainter(color, strokeWidth, progress),
      );
}

class _SquigglePainter extends CustomPainter {
  final Color color;
  final double sw;
  final double progress;
  _SquigglePainter(this.color, this.sw, this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    // M2 6c20-4 40 2 60-1s45-3 86 1 (viewBox 150x10), scaled to width.
    final sx = size.width / 150;
    var path = Path()
      ..moveTo(2 * sx, 6)
      ..relativeCubicTo(20 * sx, -4, 40 * sx, 2, 60 * sx, -1)
      ..relativeCubicTo(20 * sx, -3, 45 * sx, -3, 86 * sx, 1);
    if (progress < 1) {
      final partial = Path();
      for (final m in path.computeMetrics()) {
        partial.addPath(m.extractPath(0, m.length * progress), Offset.zero);
      }
      path = partial;
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = sw
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_SquigglePainter old) => old.color != color || old.progress != progress;
}

/// Thin wavy kraft rule used in dividers ("or", month headings).
class WavyRule extends StatelessWidget {
  final Color color;
  const WavyRule({super.key, this.color = Ng.kraft});
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(double.infinity, 6), painter: _WavyPainter(color));
}

class _WavyPainter extends CustomPainter {
  final Color color;
  _WavyPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    // M1 3c20-2 40 1 60 0s40-1 58 1 in a 120x6 box, stretched.
    final sx = size.width / 120;
    final path = Path()
      ..moveTo(1 * sx, 3)
      ..relativeCubicTo(20 * sx, -2, 40 * sx, 1, 60 * sx, 0)
      ..relativeCubicTo(20 * sx, -1, 40 * sx, -1, 58 * sx, 1);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_WavyPainter old) => old.color != color;
}
