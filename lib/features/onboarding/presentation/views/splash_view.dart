import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/grain.dart';
import '../../../../core/widgets/icons.dart';
import '../../../../core/widgets/wobbly.dart';

/// Opening moment: two papers settle onto the desk, the logo lands and the
/// rust squiggle is drawn underneath. Shown instantly when Reduce Motion is on.
class SplashView extends StatefulWidget {
  const SplashView({super.key});

  /// How long the animation runs; the app waits at least this long.
  static const duration = Duration(milliseconds: 1500);

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: SplashView.duration);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.of(context).disableAnimations) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// 0…1 progress of [t] inside [a]…[b], eased.
  double _seg(double t, double a, double b, [Curve curve = Curves.easeOutCubic]) {
    if (t <= a) return 0;
    if (t >= b) return 1;
    return curve.transform((t - a) / (b - a));
  }

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    return Scaffold(
      body: Desk(
        child: SafeArea(
          child: Center(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                final t = _c.value;
                final pA = _seg(t, 0, .4);
                final pB = _seg(t, .12, .52, Curves.easeOutBack);
                final logo = _seg(t, .38, .7, Curves.easeOutBack);
                final line = _seg(t, .58, .9, Curves.easeInOut);
                final tag = _seg(t, .72, 1);
                return Column(mainAxisSize: MainAxisSize.min, children: [
                  ExcludeSemantics(
                    child: SizedBox(
                      width: 200,
                      height: 170,
                      child: Stack(clipBehavior: Clip.none, children: [
                        Positioned(
                          left: 30,
                          top: 14,
                          child: Opacity(
                            opacity: pA,
                            child: Transform.translate(
                              offset: Offset(0, 18 * (1 - pA)),
                              child: WobBox(width: 140, height: 140, color: const Color(0xFFE4EEDA), rotate: -7 * pA),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 30,
                          top: 14,
                          child: Opacity(
                            opacity: pB.clamp(0.0, 1.0).toDouble(),
                            child: Transform.translate(
                              offset: Offset(0, -24 * (1 - pB)),
                              child: Transform.rotate(
                                angle: (4 * pB + 8 * (1 - pB)) * math.pi / 180,
                                child: Stack(clipBehavior: Clip.none, children: [
                                  WobBox(
                                    variant: Wob.b,
                                    width: 140,
                                    height: 140,
                                    color: const Color(0xFFFFF3C4),
                                    alignment: Alignment.center,
                                    child: NgIcon(NgIcons.pen.replaceAll('stroke-width="1.8"', 'stroke-width="1.2"'),
                                        size: 74, color: Ng.ink),
                                  ),
                                  const Positioned(top: -9, left: 42, child: Tape(width: 56, height: 18, rotate: -4)),
                                ]),
                              ),
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 26),
                  Opacity(
                    opacity: logo.clamp(0.0, 1.0).toDouble(),
                    child: Transform.scale(scale: .9 + .1 * logo, child: const Logo(size: 54)),
                  ),
                  const SizedBox(height: 4),
                  Squiggle(width: 170, progress: line, color: c.rust, strokeWidth: 2.4),
                  const SizedBox(height: 14),
                  Opacity(
                    opacity: tag,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 40),
                      child: Text(
                        'Your thoughts, your little corner of the internet.',
                        textAlign: TextAlign.center,
                        style: T.sans(size: 15, height: 1.5, color: c.pencil),
                      ),
                    ),
                  ),
                ]);
              },
            ),
          ),
        ),
      ),
    );
  }
}
