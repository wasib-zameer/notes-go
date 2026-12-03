import 'package:flutter/material.dart';

/// Shrinks (or grows) the whole UI by [scale] — text, icons, paddings and
/// touch areas together — so the design keeps its proportions but sits at
/// normal phone-app sizes. Taps, keyboard insets and safe areas are scaled
/// to match, so everything still lines up.
class UiScale extends StatelessWidget {
  final double scale;
  final Widget child;
  const UiScale({super.key, required this.scale, required this.child});

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    if (scale == 1) return child;
    final size = mq.size / scale;
    return MediaQuery(
      data: mq.copyWith(
        size: size,
        devicePixelRatio: mq.devicePixelRatio * scale,
        padding: mq.padding / scale,
        viewPadding: mq.viewPadding / scale,
        viewInsets: mq.viewInsets / scale,
        systemGestureInsets: mq.systemGestureInsets / scale,
      ),
      // OverflowBox keeps the full screen as the hit-test area; the child is
      // laid out at the larger logical size and drawn scaled down.
      child: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: size.width,
        maxWidth: size.width,
        minHeight: size.height,
        maxHeight: size.height,
        child: Transform.scale(
          scale: scale,
          alignment: Alignment.topLeft,
          child: child,
        ),
      ),
    );
  }
}
