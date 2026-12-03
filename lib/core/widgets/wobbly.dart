import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// The two asymmetric "wobbly" corner recipes from the design system:
///  wob  : border-radius: 255px 14px 225px 14px / 14px 225px 14px 255px
///  wob2 : border-radius: 14px 225px 14px 255px / 255px 14px 225px 14px
enum Wob { a, b }

RRect wobRRect(Rect rect, Wob variant) {
  final RRect r = variant == Wob.a
      ? RRect.fromRectAndCorners(
          rect,
          topLeft: const Radius.elliptical(255, 14),
          topRight: const Radius.elliptical(14, 225),
          bottomRight: const Radius.elliptical(225, 14),
          bottomLeft: const Radius.elliptical(14, 255),
        )
      : RRect.fromRectAndCorners(
          rect,
          topLeft: const Radius.elliptical(14, 255),
          topRight: const Radius.elliptical(225, 14),
          bottomRight: const Radius.elliptical(14, 225),
          bottomLeft: const Radius.elliptical(255, 14),
        );
  // Same clamping rule CSS uses when radii are larger than the box.
  return r.scaleRadii();
}

/// Draws [source] as a dashed stroke.
Path dashPath(Path source, {required double dash, required double gap}) {
  final out = Path();
  for (final ui.PathMetric m in source.computeMetrics()) {
    double d = 0;
    while (d < m.length) {
      final len = math.min(dash, m.length - d);
      out.addPath(m.extractPath(d, d + len), Offset.zero);
      d += dash + gap;
    }
  }
  return out;
}

class WobblyBorder extends ShapeBorder {
  final Wob variant;
  final Color color;
  final double width;
  final bool dashed;

  const WobblyBorder({
    this.variant = Wob.a,
    this.color = const Color(0xFF1A1A1A),
    this.width = 1.5,
    this.dashed = false,
  });

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(width);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(wobRRect(rect.deflate(width), variant));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path()..addRRect(wobRRect(rect, variant));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (width <= 0 || color.a == 0) return;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color
      ..isAntiAlias = true;
    final path = Path()..addRRect(wobRRect(rect.deflate(width / 2), variant));
    if (dashed) {
      final d = math.max(width * 3, 4.0);
      canvas.drawPath(dashPath(path, dash: d, gap: d), paint);
    } else {
      canvas.drawPath(path, paint);
    }
  }

  @override
  ShapeBorder scale(double t) =>
      WobblyBorder(variant: variant, color: color, width: width * t, dashed: dashed);

  @override
  bool operator ==(Object other) =>
      other is WobblyBorder &&
      other.variant == variant &&
      other.color == color &&
      other.width == width &&
      other.dashed == dashed;

  @override
  int get hashCode => Object.hash(variant, color, width, dashed);
}

/// A box with a wobbly outline: the building block of every card, chip and
/// button in the design. Optional tilt (degrees), ink offset shadow and tap.
class WobBox extends StatelessWidget {
  final Widget? child;
  final Wob variant;
  final Color? color;
  final Color borderColor;
  final double borderWidth;
  final bool dashed;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final BoxConstraints? constraints;
  final double rotate;
  final Offset? shadow;
  final Color shadowColor;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final bool? selected;
  final AlignmentGeometry? alignment;
  final Gradient? gradient;
  final DecorationImage? image;

  const WobBox({
    super.key,
    this.child,
    this.variant = Wob.a,
    this.color,
    this.borderColor = const Color(0xFF1A1A1A),
    this.borderWidth = 1.5,
    this.dashed = false,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.constraints,
    this.rotate = 0,
    this.shadow,
    this.shadowColor = const Color(0xFF1A1A1A),
    this.onTap,
    this.semanticLabel,
    this.selected,
    this.alignment,
    this.gradient,
    this.image,
  });

  @override
  Widget build(BuildContext context) {
    Widget box = Container(
      width: width,
      height: height,
      constraints: constraints,
      padding: padding,
      decoration: ShapeDecoration(
        color: gradient == null ? color : null,
        gradient: gradient,
        image: image,
        shape: WobblyBorder(variant: variant, color: borderColor, width: borderWidth, dashed: dashed),
        shadows: shadow == null
            ? null
            : [BoxShadow(color: shadowColor, offset: shadow!, blurRadius: 0, spreadRadius: 0)],
      ),
      child: alignment == null || child == null
          ? child
          : Align(
              alignment: alignment!,
              widthFactor: width == null ? 1.0 : null,
              heightFactor: height == null && constraints == null ? 1.0 : null,
              child: child,
            ),
    );
    if (rotate != 0) {
      box = Transform.rotate(angle: rotate * math.pi / 180, child: box);
    }
    if (onTap != null) {
      box = Semantics(
        button: true,
        label: semanticLabel,
        selected: selected,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: box),
        ),
      );
    } else if (semanticLabel != null) {
      box = Semantics(label: semanticLabel, child: box);
    }
    if (margin != null) box = Padding(padding: margin!, child: box);
    return box;
  }
}

/// A plain tappable area (no outline) that keeps 44pt targets and a click cursor.
class Tap extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final String? label;
  final bool? selected;
  const Tap({super.key, required this.child, this.onTap, this.label, this.selected});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      selected: selected,
      child: MouseRegion(
        cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: child),
      ),
    );
  }
}

/// Kraft "tape" strip used on pinned notes and dialogs.
class Tape extends StatelessWidget {
  final double width;
  final double height;
  final double rotate;
  final Color color;
  const Tape({super.key, this.width = 54, this.height = 16, this.rotate = -3, this.color = const Color(0xBFC4A77D)});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Transform.rotate(
        angle: rotate * math.pi / 180,
        child: Container(width: width, height: height, color: color),
      ),
    );
  }
}

/// Rotates a child by degrees.
class Tilt extends StatelessWidget {
  final double deg;
  final Widget child;
  const Tilt({super.key, required this.deg, required this.child});
  @override
  Widget build(BuildContext context) =>
      deg == 0 ? child : Transform.rotate(angle: deg * math.pi / 180, child: child);
}

/// Horizontal dashed line (card footers, list separators).
class DashedLine extends StatelessWidget {
  final Color color;
  final double width;
  const DashedLine({super.key, required this.color, this.width = 1.5});
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(double.infinity, width), painter: _DashLinePainter(color, width));
}

class _DashLinePainter extends CustomPainter {
  final Color color;
  final double w;
  _DashLinePainter(this.color, this.w);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = w;
    final d = math.max(w * 3, 4.0);
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, w / 2), Offset(math.min(x + d, size.width), w / 2), p);
      x += d * 2;
    }
  }

  @override
  bool shouldRepaint(_DashLinePainter old) => old.color != color || old.w != w;
}
