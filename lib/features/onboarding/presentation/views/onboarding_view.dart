import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/grain.dart';
import '../../../../core/widgets/icons.dart';
import '../../../../core/widgets/wobbly.dart';
import '../../../notes/presentation/widgets/note_cards.dart';
import '../viewmodels/onboarding_viewmodel.dart';

class _Page {
  final String title;
  final String body;
  final WidgetBuilder art;
  const _Page(this.title, this.body, this.art);
}

/// First-launch walkthrough: four tilted papers, swipe or tap Next.
class OnboardingView extends ConsumerStatefulWidget {
  const OnboardingView({super.key});
  @override
  ConsumerState<OnboardingView> createState() => _OnboardingViewState();
}

class _OnboardingViewState extends ConsumerState<OnboardingView> {
  final _pager = PageController();
  int page = 0;

  late final List<_Page> pages = [
    _Page(
      'Your little corner of the internet',
      'Every note starts private. Only you can read it — until you decide otherwise.',
      (ctx) => EmptyPapers(a: const Color(0xFFE4EEDA), b: const Color(0xFFFFFEF0), icon: NgIcons.lockKey),
    ),
    _Page(
      'Write the way you think',
      'Headings, lists, links and code — in Write mode or plain Markdown. Each note gets its own paper colour.',
      (ctx) => const _WriteArt(),
    ),
    _Page(
      'Publish in one tap',
      'Share a note as Public or Unlisted, lock it with a password, and unpublish anytime.',
      (ctx) => const _PublishArt(),
    ),
    _Page(
      'Works offline too',
      'Notes save on your phone first and sync to the cloud when you’re back online.',
      (ctx) => const _OfflineArt(),
    ),
  ];

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  void _next() {
    if (page == pages.length - 1) {
      ref.read(onboardingViewModelProvider.notifier).finish();
      return;
    }
    if (MediaQuery.of(context).disableAnimations) {
      _pager.jumpToPage(page + 1);
    } else {
      _pager.nextPage(duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    final last = page == pages.length - 1;
    return Scaffold(
      body: Desk(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 12, 0),
                  child: Row(children: [
                    const Expanded(child: Align(alignment: Alignment.centerLeft, child: Logo(size: 28))),
                    if (!last)
                      Tap(
                        onTap: () => ref.read(onboardingViewModelProvider.notifier).finish(),
                        label: 'Skip the introduction',
                        child: SizedBox(
                          height: 44,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Center(
                              child: Text('Skip', style: T.sans(size: 14, weight: FontWeight.w700, color: c.pencil)),
                            ),
                          ),
                        ),
                      ),
                  ]),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pager,
                    itemCount: pages.length,
                    onPageChanged: (i) => setState(() => page = i),
                    itemBuilder: (context, i) {
                      final p = pages[i];
                      return LayoutBuilder(builder: (context, box) {
                        return SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(horizontal: 28),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minHeight: box.maxHeight),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              SizedBox(height: 230, child: Center(child: p.art(context))),
                              const SizedBox(height: 26),
                              HandTitle(p.title, size: 32, height: 1.05, align: TextAlign.center),
                              const SizedBox(height: 8),
                              const Squiggle(width: 120),
                              const SizedBox(height: 14),
                              Text(p.body,
                                  textAlign: TextAlign.center,
                                  style: T.sans(size: 15, height: 1.55, color: c.pencil)),
                            ]),
                          ),
                        );
                      });
                    },
                  ),
                ),
                Semantics(
                  label: 'Page ${page + 1} of ${pages.length}',
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var i = 0; i < pages.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: WobBox(
                          variant: i.isEven ? Wob.a : Wob.b,
                          width: i == page ? 26 : 10,
                          height: 10,
                          color: i == page ? c.rust : Colors.transparent,
                          borderColor: c.ink,
                        ),
                      ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
                  child: PrimaryButton(
                    label: last ? 'Start writing' : 'Next',
                    variant: Wob.b,
                    height: 54,
                    fontSize: 23,
                    expand: true,
                    leading: last ? NgIcon(NgIcons.pen, size: 22, color: Ng.note) : null,
                    onTap: _next,
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── illustrations ─────────────────────────────

/// A little ruled note being written in.
class _WriteArt extends StatelessWidget {
  const _WriteArt();

  @override
  Widget build(BuildContext context) {
    final body = T.sans(size: 13, color: Ng.ink, height: 22 / 13);
    final rust = body.copyWith(color: Ng.rust, fontWeight: FontWeight.w700);
    return ExcludeSemantics(
      child: SizedBox(
        width: 250,
        height: 210,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: 14,
            top: 12,
            child: WobBox(variant: Wob.b, width: 220, height: 186, color: const Color(0xFFDFE9F3), rotate: 5),
          ),
          Positioned(
            left: 8,
            top: 4,
            child: Tilt(
              deg: -3,
              child: Container(
                width: 226,
                height: 190,
                decoration: const ShapeDecoration(color: Color(0xFFECE2F1), shape: WobblyBorder(width: 0)),
                foregroundDecoration: const ShapeDecoration(shape: WobblyBorder()),
                child: ClipPath(
                  clipper: const ShapeBorderClipper(shape: WobblyBorder()),
                  child: CustomPaint(
                    painter: const RuledPainter(marginX: 22, lineGap: 22, firstLine: 21),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(32, 12, 12, 10),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Half-baked ideas', style: T.handAlways(size: 22, color: Ng.ink, height: 1.1)),
                        const SizedBox(height: 6),
                        Wrap(spacing: 4, children: [
                          WobBox(
                            variant: Wob.b,
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            borderColor: Ng.tagBorder,
                            dashed: true,
                            child: Text('#ideas', style: T.sans(size: 11, color: Ng.ink)),
                          ),
                          WobBox(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            borderColor: Ng.rust,
                            dashed: true,
                            child: Text('+ tag', style: T.sans(size: 11, color: Ng.rust)),
                          ),
                        ]),
                        const SizedBox(height: 4),
                        Text.rich(TextSpan(style: body, children: [
                          TextSpan(text: '• ', style: rust),
                          const TextSpan(text: 'Gentle '),
                          TextSpan(text: 'plant', style: body.copyWith(fontWeight: FontWeight.w700)),
                          const TextSpan(text: ' reminder'),
                        ])),
                        Text.rich(TextSpan(style: body, children: [
                          TextSpan(text: '1. ', style: rust),
                          TextSpan(
                            text: 'calm software',
                            style: body.copyWith(
                                color: Ng.rust, decoration: TextDecoration.underline, decorationColor: Ng.rust),
                          ),
                        ])),
                        Text('plant { thirst }', style: T.mono(size: 12, color: Ng.ink, height: 22 / 12)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// A published card with its dashed link bar.
class _PublishArt extends StatelessWidget {
  const _PublishArt();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: 260,
        height: 210,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: 0,
            right: 0,
            top: 8,
            child: WobBox(
              rotate: -2,
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
              color: const Color(0xFFFBE3D6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  WobBox(
                    variant: Wob.b,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    color: Ng.ink,
                    borderWidth: 0,
                    child: Text('Public', style: T.sans(size: 11, weight: FontWeight.w700, color: Ng.note)),
                  ),
                  const SizedBox(width: 6),
                  WobBox(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      NgIcon(NgIcons.lock, size: 11, color: Ng.ink),
                      const SizedBox(width: 3),
                      Text('Password', style: T.sans(size: 11, weight: FontWeight.w700, color: Ng.ink)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 8),
                Text('Why I stopped using to-do apps', style: T.handAlways(size: 22, color: Ng.ink, height: 1.05)),
                const SizedBox(height: 6),
                Text('Anyone with the link can read it.', style: T.sans(size: 12, color: Ng.pencil)),
              ]),
            ),
          ),
          Positioned(
            left: 18,
            right: -6,
            bottom: 14,
            child: WobBox(
              variant: Wob.b,
              rotate: 1.5,
              padding: const EdgeInsets.fromLTRB(10, 5, 5, 5),
              color: Ng.note,
              borderColor: Ng.rust,
              dashed: true,
              child: Row(children: [
                NgIcon(NgIcons.globe, size: 14, color: Ng.ink),
                const SizedBox(width: 6),
                Expanded(
                  child: Text('…/@you/to-do-apps',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: T.sans(size: 12, color: Ng.ink)),
                ),
                WobBox(
                  height: 28,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  color: Ng.ink,
                  borderWidth: 0,
                  alignment: Alignment.center,
                  child: Text('Copy link', style: T.sans(size: 11, weight: FontWeight.w500, color: Ng.note)),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The three sync chips on a cloud paper.
class _OfflineArt extends StatelessWidget {
  const _OfflineArt();

  Widget _chip(String icon, String label, Color color, double deg, Wob v) => WobBox(
        variant: v,
        rotate: deg,
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        color: Ng.chip,
        borderColor: Ng.kraft,
        dashed: true,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          NgIcon(icon, size: 20, color: color),
          const SizedBox(width: 7),
          Text(label, style: T.sans(size: 14, weight: FontWeight.w500, color: color)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: 250,
        height: 210,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          WobBox(
            width: 200,
            height: 190,
            color: const Color(0xFFDDF0EA),
            rotate: 3,
            alignment: Alignment.topRight,
            padding: const EdgeInsets.all(14),
            child: NgIcon(NgIcons.cloud.replaceAll('stroke-width="1.8"', 'stroke-width="1.4"'), size: 46, color: Ng.ink),
          ),
          Positioned(left: 10, top: 40, child: _chip(NgIcons.cloudOk, 'Synced', Ng.ink, -3, Wob.b)),
          Positioned(left: 60, top: 92, child: _chip(NgIcons.cloud, 'Saving…', Ng.pencil, 2, Wob.a)),
          Positioned(left: 24, top: 144, child: _chip(NgIcons.cloudOff, 'Offline · 2', Ng.rust, -1.5, Wob.b)),
        ]),
      ),
    );
  }
}
