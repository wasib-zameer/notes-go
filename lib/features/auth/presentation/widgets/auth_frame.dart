import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/grain.dart';
import '../../../../core/widgets/icons.dart';
import '../../../../core/widgets/wobbly.dart';

/// Three tilted notes from the design's log-in collage.
class AuthCollage extends StatelessWidget {
  const AuthCollage({super.key});

  Widget _note(BuildContext context, String text, String icon, Color color, Wob v, double w, double h, double deg) {
    return WobBox(
      variant: v,
      width: w,
      // Min height (not fixed) so bigger system fonts never overflow.
      constraints: BoxConstraints(minHeight: h),
      rotate: deg,
      padding: const EdgeInsets.all(14),
      color: color,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(text, style: T.handAlways(size: 19, color: Ng.ink, height: 1.1)),
        const SizedBox(height: 10),
        NgIcon(icon, size: 26, color: Ng.ink),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: 178,
        child: LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth;
          final double s = w / 342 < .8 ? .8 : (w / 342 > 1.2 ? 1.2 : w / 342);
          return Stack(clipBehavior: Clip.none, children: [
            Positioned(
              left: 6 * s,
              top: 26,
              child: _note(context, 'private by default', NgIcons.lock, const Color(0xFFE4EEDA), Wob.a, 150, 112, -6),
            ),
            Positioned(
              left: 118 * s,
              top: 0,
              child: Stack(clipBehavior: Clip.none, children: [
                _note(context, 'publish in one tap', NgIcons.globe, const Color(0xFFFFF3C4), Wob.b, 150, 118, 3),
                const Positioned(top: -9, left: 48, child: Tape(width: 56, height: 18, rotate: -4)),
              ]),
            ),
            Positioned(
              right: 2,
              top: 56,
              child: _note(context, 'works offline too', NgIcons.cloud, const Color(0xFFFBE3D6), Wob.a, 128, 108, -2),
            ),
          ]);
        }),
      ),
    );
  }
}

/// Centred, scrollable page on the desk used by log in and username setup.
class AuthFrame extends StatelessWidget {
  final List<Widget> children;
  const AuthFrame({super.key, required this.children});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Desk(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              // Vertically centred; still scrolls on small screens / with the keyboard up.
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: (box.maxHeight - 56).clamp(0.0, double.infinity)),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: children,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

