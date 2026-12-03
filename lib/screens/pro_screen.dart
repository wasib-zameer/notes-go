import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config/app_config.dart';
import '../data/app_state.dart';
import '../core/services/billing/billing_types.dart';
import '../services/pro_service.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/common.dart';
import '../core/widgets/grain.dart';
import '../core/widgets/icons.dart';
import '../core/widgets/wobbly.dart';
import '../app/shell/shell_view.dart';

/// Opens NotesGo Pro if needed. Returns true when the user is (now) Pro.
Future<bool> requirePro(BuildContext context, {String? feature}) async {
  if (AppState.I.pro) return true;
  await Navigator.of(context).push(instantRoute<void>(ProScreen(feature: feature)));
  return AppState.I.pro;
}

/// Small "PRO" tag shown next to locked options.
class ProTag extends StatelessWidget {
  final bool small;
  const ProTag({super.key, this.small = true});
  @override
  Widget build(BuildContext context) {
    return WobBox(
      variant: Wob.b,
      padding: EdgeInsets.symmetric(horizontal: small ? 5 : 8, vertical: small ? 1 : 2),
      color: Ng.rust,
      borderWidth: 0,
      child: Text('PRO',
          style: T.sans(size: small ? 9 : 11, weight: FontWeight.w700, color: Ng.note, letterSpacing: .8)),
    );
  }
}

class _Perk {
  final String icon;
  final String title;
  final String sub;
  final Color paper;
  const _Perk(this.icon, this.title, this.sub, this.paper);
}

class ProScreen extends StatefulWidget {
  final String? feature;
  const ProScreen({super.key, this.feature});
  @override
  State<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends State<ProScreen> {
  String? selected;
  bool _wasPro = AppState.I.pro;

  @override
  void initState() {
    super.initState();
    final s = ProService.I;
    if (!s.loading && s.products.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => s.loadProducts());
    }
    AppState.I.addListener(_onPro);
  }

  @override
  void dispose() {
    AppState.I.removeListener(_onPro);
    super.dispose();
  }

  void _onPro() {
    if (!_wasPro && AppState.I.pro && mounted) {
      _wasPro = true;
      final nav = Navigator.of(context);
      showToast(context, 'Welcome to NotesGo Pro — thank you!');
      nav.maybePop();
    }
  }

  List<_Perk> get perks => [
        _Perk(NgIcons.pen, 'Premium themes & papers',
            'Kraft, Sage & Blush themes, book serif titles, bold cards, graph & dotted paper, 8 extra colours',
            const Color(0xFFFFF3C4)),
        _Perk(NgIcons.folder, 'Templates', 'Journal, meeting notes, to-do and recipe', const Color(0xFFE4EEDA)),
        _Perk(NgIcons.check, 'Checklists', 'Tick boxes with a “3/5 done” counter', const Color(0xFFDFE9F3)),
        _Perk(NgIcons.globe, 'Your page, your look', 'Pick your public page colour and title font',
            const Color(0xFFFBE3D6)),
        _Perk(NgIcons.eye, 'See your readers', 'View counts on every public note', const Color(0xFFECE2F1)),
        _Perk(NgIcons.lockKey, 'Password notes', 'Lock shared notes with a password', const Color(0xFFF8DDE3)),
        _Perk(NgIcons.star, 'Your name only', 'Hide “written in NotesGo” on your public notes',
            const Color(0xFFDDF0EA)),
        _Perk(NgIcons.close, 'No ads', 'A quiet notebook, nothing else on the page', const Color(0xFFFFFEF0)),
      ];

  String _period(String id) => switch (id) {
        kProMonthly => 'per month',
        kProYearly => 'per year',
        _ => 'once, forever',
      };

  String _name(String id) => switch (id) {
        kProMonthly => 'Monthly',
        kProYearly => 'Yearly',
        _ => 'Lifetime',
      };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([ProService.I, AppState.I]),
      builder: (context, _) {
        final c = NgTheme.colors(context);
        final s = ProService.I;
        final isPro = AppState.I.pro;
        final products = s.products;
        if (selected == null && products.isNotEmpty) selected = products.first.id;
        ProProduct? chosen;
        for (final p in products) {
          if (p.id == selected) chosen = p;
        }
        return Scaffold(
          body: Desk(
            child: SafeArea(
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 16, 14, 4),
                  child: Row(children: [
                    IconBox(icon: NgIcons.back, label: 'Back', onTap: () => Navigator.maybePop(context)),
                    const Spacer(),
                  ]),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(22, 6, 22, 30),
                    children: [
                      Row(children: [
                        Expanded(
                          child: Text.rich(
                            TextSpan(children: [
                              const TextSpan(text: 'Notes'),
                              TextSpan(text: 'Go', style: TextStyle(color: c.rust)),
                              const TextSpan(text: ' Pro'),
                            ]),
                            style: T.handAlways(size: 40, color: c.ink, height: 1),
                          ),
                        ),
                        Tilt(deg: 8, child: NgIcon(NgIcons.star, size: 40, color: Ng.ink, fill: Ng.kraft)),
                      ]),
                      const Align(alignment: Alignment.centerLeft, child: Squiggle(width: 180)),
                      const SizedBox(height: 10),
                      Text(
                        widget.feature == null
                            ? 'More paper, more polish, no ads — and you keep a small notebook app going.'
                            : '${widget.feature} is part of NotesGo Pro.',
                        style: T.sans(size: 15, height: 1.5, color: c.pencil),
                      ),
                      const SizedBox(height: 18),
                      for (var i = 0; i < perks.length; i++) ...[
                        if (i > 0) const SizedBox(height: 10),
                        _perkRow(context, perks[i], i),
                      ],
                      const SizedBox(height: 22),
                      if (isPro)
                        _proActive(context, c)
                      else ...[
                        if (!s.available)
                          _note(c, 'Purchases aren’t available here. Install the NotesGo app on your phone to upgrade.')
                        else if (s.loading)
                          _note(c, 'Loading prices…')
                        else if (products.isEmpty)
                          _note(c, 'Prices couldn’t load right now. Check your connection and try again.')
                        else
                          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            for (var i = 0; i < products.length; i++) ...[
                              if (i > 0) const SizedBox(width: 8),
                              Expanded(child: _plan(context, c, products[i], i)),
                            ],
                          ]),
                        if (s.message != null) ...[
                          const SizedBox(height: 12),
                          Text(s.message!, textAlign: TextAlign.center, style: T.sans(size: 13, color: c.danger)),
                        ],
                        const SizedBox(height: 18),
                        PrimaryButton(
                          label: chosen == null ? 'Get NotesGo Pro' : 'Get Pro · ${chosen.price}',
                          variant: Wob.b,
                          height: 56,
                          fontSize: 23,
                          expand: true,
                          busy: s.busy,
                          onTap: chosen == null ? null : () => s.buy(chosen!),
                        ),
                        const SizedBox(height: 6),
                        Center(
                          child: Tap(
                            onTap: s.busy || !s.available ? null : s.restore,
                            label: 'Restore purchase',
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                              child: Text('Restore purchase',
                                  style: T.sans(
                                      size: 14,
                                      weight: FontWeight.w700,
                                      color: c.rust,
                                      decoration: TextDecoration.underline,
                                      decorationColor: c.rust)),
                            ),
                          ),
                        ),
                        Text(
                          'Subscriptions renew automatically until you cancel in '
                          '${_isIos ? 'Settings → Apple ID → Subscriptions' : 'Google Play → Payments & subscriptions'}. '
                          'Lifetime is a single payment.',
                          textAlign: TextAlign.center,
                          style: T.sans(size: 12, height: 1.5, color: c.pencil),
                        ),
                        const SizedBox(height: 4),
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          _legal(c, 'Terms of Use', kTermsUrl),
                          Text('·', style: T.sans(size: 12, color: c.pencil)),
                          _legal(c, 'Privacy Policy', kPrivacyUrl),
                        ]),
                      ],
                    ],
                  ),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }

  static bool get _isIos => defaultTargetPlatform == TargetPlatform.iOS;

  Widget _legal(NgPalette c, String label, String url) => Tap(
        onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
        label: label,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
          child: Text(label,
              style: T.sans(size: 12, color: c.pencil, decoration: TextDecoration.underline, decorationColor: c.pencil)),
        ),
      );

  Widget _note(NgPalette c, String text) => WobBox(
        variant: Wob.b,
        padding: const EdgeInsets.all(14),
        color: c.note,
        borderColor: c.kraft,
        dashed: true,
        child: Text(text, textAlign: TextAlign.center, style: T.sans(size: 14, height: 1.45, color: c.pencil)),
      );

  Widget _perkRow(BuildContext context, _Perk p, int i) {
    final c = NgTheme.colors(context);
    return Row(children: [
      WobBox(
        variant: i.isEven ? Wob.a : Wob.b,
        width: 44,
        height: 44,
        color: p.paper,
        rotate: i.isEven ? -3 : 3,
        alignment: Alignment.center,
        child: NgIcon(p.icon, size: 22, color: Ng.ink),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p.title, style: T.sans(size: 15, weight: FontWeight.w700, color: c.ink)),
          Text(p.sub, style: T.sans(size: 13, height: 1.35, color: c.pencil)),
        ]),
      ),
    ]);
  }

  Widget _plan(BuildContext context, NgPalette c, ProProduct p, int i) {
    final on = p.id == selected;
    final best = p.id == kProYearly;
    return Stack(clipBehavior: Clip.none, children: [
      WobBox(
        variant: i.isEven ? Wob.a : Wob.b,
        rotate: on ? (i.isEven ? -1.5 : 1.5) : 0,
        constraints: const BoxConstraints(minHeight: 96),
        padding: const EdgeInsets.fromLTRB(10, 16, 10, 12),
        color: on ? const Color(0xFFFFF3C4) : c.note,
        borderColor: on ? Ng.ink : c.ink,
        borderWidth: on ? 2 : 1.5,
        shadow: on ? const Offset(3, 3) : null,
        onTap: () => setState(() => selected = p.id),
        selected: on,
        semanticLabel: '${_name(p.id)}, ${p.price} ${_period(p.id)}',
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_name(p.id), style: T.hand(context, size: 20, color: on ? Ng.ink : c.ink, height: 1.1)),
          const SizedBox(height: 6),
          Text(p.price,
              textAlign: TextAlign.center,
              style: T.sans(size: 16, weight: FontWeight.w700, color: on ? Ng.ink : c.ink)),
          Text(_period(p.id),
              textAlign: TextAlign.center, style: T.sans(size: 11, color: on ? Ng.pencil : c.pencil)),
        ]),
      ),
      if (best)
        const Positioned(top: -9, left: 0, right: 0, child: Center(child: _BestTag())),
    ]);
  }

  Widget _proActive(BuildContext context, NgPalette c) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      WobBox(
        variant: Wob.b,
        rotate: -.6,
        padding: const EdgeInsets.all(16),
        color: Ng.kraft,
        child: Row(children: [
          NgIcon(NgIcons.star, size: 28, color: Ng.ink, fill: Ng.note),
          const SizedBox(width: 12),
          Expanded(
            child: Text('You’re on NotesGo Pro. Thank you for supporting a small notebook!',
                style: T.sans(size: 14, weight: FontWeight.w500, color: Ng.ink, height: 1.4)),
          ),
        ]),
      ),
      if (AppState.I.proStore && AppState.I.proProduct != kProLifetime) ...[
        const SizedBox(height: 14),
        NgButton(
          label: 'Manage subscription',
          variant: Wob.b,
          onTap: () => launchUrl(
            Uri.parse(_isIos
                ? 'https://apps.apple.com/account/subscriptions'
                : 'https://play.google.com/store/account/subscriptions?package=com.notesgo.app'),
            mode: LaunchMode.externalApplication,
          ),
        ),
      ],
    ]);
  }
}

class _BestTag extends StatelessWidget {
  const _BestTag();
  @override
  Widget build(BuildContext context) => WobBox(
        variant: Wob.b,
        rotate: -3,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        color: Ng.rust,
        borderWidth: 0,
        child: Text('Best value', style: T.sans(size: 11, weight: FontWeight.w700, color: Ng.note)),
      );
}
