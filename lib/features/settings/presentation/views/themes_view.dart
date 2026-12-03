import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/grain.dart';
import '../../../../core/widgets/icons.dart';
import '../../../../core/widgets/wobbly.dart';
import '../../../../data/app_state.dart';
import '../../../../data/models.dart';
import '../../../../screens/pro_screen.dart';
import '../../../../widgets/note_cards.dart';
import '../../../pro/pro_provider.dart';
import '../viewmodels/settings_viewmodel.dart';

/// Themes & style: every look setting in one place, shown as a grid of
/// little previews. Picking a tile re-themes the app (and this screen) live.
class ThemesView extends ConsumerWidget {
  const ThemesView({super.key});

  static const _desks = [
    ('paper', 'Paper', false),
    ('dark', 'Night', false),
    ('kraft', 'Kraft', true),
    ('sage', 'Sage', true),
    ('blush', 'Blush', true),
  ];
  static const _fonts = [('hand', 'Handwritten', false), ('sans', 'Clean sans', false), ('serif', 'Book serif', true)];
  static const _cards = [('scrapbook', 'Scrapbook', false), ('tidy', 'Tidy', false), ('bold', 'Bold', true)];
  static const _patterns = [('ruled', 'Ruled', false), ('plain', 'Plain', false), ('graph', 'Graph', true), ('dotted', 'Dotted', true)];
  static const _pageDesks = [
    ('paper', 'Paper'),
    ('kraft', 'Kraft'),
    ('sage', 'Sage'),
    ('blush', 'Blush'),
    ('midnight', 'Midnight'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final set = ref.watch(settingsViewModelProvider);
    final theme = ref.watch(themeProvider);
    final pro = ref.watch(proProvider);
    final vm = ref.read(settingsViewModelProvider.notifier);
    // The public page look is still on AppState's profile (Phase 6).
    return ListenableBuilder(
      listenable: AppState.I,
      builder: (context, _) {
        final c = NgTheme.colors(context);
        final s = AppState.I;
        final look = s.profile?.look ?? PageLook();

        Future<void> pick(bool proOnly, String feature, void Function() apply) async {
          if (proOnly && !await requirePro(context, feature: feature)) return;
          apply();
        }

        Future<void> pickLook(String feature, void Function(PageLook l) f) async {
          if (!await requirePro(context, feature: feature)) return;
          final l = PageLook(desk: look.desk, font: look.font, badge: look.badge);
          f(l);
          s.updateLook(l);
        }

        final currentDesk = set.dark ? 'dark' : (pro ? set.desk : 'paper');
        final currentPaper = set.defaultPaper.isEmpty ? '' : set.defaultPaper.toUpperCase();
        final currentPattern = (set.defaultPattern == 'graph' || set.defaultPattern == 'dotted') && !pro
            ? 'ruled'
            : set.defaultPattern;

        return Scaffold(
          body: Desk(
            child: SafeArea(
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 16, 14, 4),
                  child: Row(children: [
                    IconBox(icon: NgIcons.back, label: 'Back', onTap: () => Navigator.maybePop(context)),
                    const SizedBox(width: 12),
                    Expanded(child: HandTitle('Themes & style', size: 30, height: 1)),
                    if (!pro)
                      NgButton(
                        label: 'Unlock all',
                        kind: BtnKind.rust,
                        height: 38,
                        fontSize: 13,
                        weight: FontWeight.w700,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        onTap: () => requirePro(context),
                      ),
                  ]),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                    children: [
                      _LivePreview(defaultPaper: set.defaultPaper),
                      const SizedBox(height: 26),

                      _Section(title: 'App theme', sub: 'The desk under your notes'),
                      _Grid(cols: 2, children: [
                        for (final d in _desks)
                          _Tile(
                            label: d.$2,
                            selected: currentDesk == d.$1,
                            locked: d.$3 && !pro,
                            previewHeight: 104,
                            preview: _DeskPreview(
                              palette: d.$1 == 'dark' ? NgPalette.dark : NgPalette.forDesk(d.$1),
                              font: theme.titleFont,
                            ),
                            onTap: () => pick(d.$3, '${d.$2} theme', () => vm.setAppTheme(d.$1)),
                          ),
                      ]),
                      const SizedBox(height: 26),

                      _Section(title: 'Title font', sub: 'Headings, note titles and the logo line'),
                      _Grid(cols: 3, children: [
                        for (final f in _fonts)
                          _Tile(
                            label: f.$2,
                            selected: theme.titleFont == f.$1,
                            locked: f.$3 && !pro,
                            previewHeight: 74,
                            preview: _FontPreview(font: f.$1),
                            onTap: () => pick(f.$3, '${f.$2} titles', () => vm.setTitleFont(f.$1)),
                          ),
                      ]),
                      const SizedBox(height: 26),

                      _Section(title: 'Note cards', sub: 'How notes sit on your home screen'),
                      _Grid(cols: 3, children: [
                        for (final k in _cards)
                          _Tile(
                            label: k.$2,
                            selected: theme.cardStyle == k.$1,
                            locked: k.$3 && !pro,
                            previewHeight: 74,
                            preview: _CardPreview(look: CardLook.byName(k.$1)),
                            onTap: () => pick(k.$3, '${k.$2} cards', () => vm.setCardStyle(k.$1)),
                          ),
                      ]),
                      const SizedBox(height: 26),

                      _Section(title: 'New note paper', sub: 'The colour every new note starts on'),
                      _Grid(cols: 4, gap: 10, children: [
                        _Tile(
                          label: 'Mix',
                          selected: currentPaper.isEmpty,
                          previewHeight: 54,
                          compact: true,
                          preview: const _MixPreview(),
                          onTap: () => pick(false, '', () => vm.setDefaultPaper('')),
                        ),
                        for (final p in [...Ng.papers, ...Ng.proPapers])
                          _Tile(
                            label: p.name,
                            selected: currentPaper == Ng.hex(p.color),
                            locked: Ng.isProPaper(p.color) && !pro,
                            previewHeight: 54,
                            compact: true,
                            preview: _PaperPreview(color: p.color),
                            onTap: () => pick(
                              Ng.isProPaper(p.color),
                              '${p.name} paper',
                              () => vm.setDefaultPaper(Ng.hex(p.color)),
                            ),
                          ),
                      ]),
                      const SizedBox(height: 26),

                      _Section(title: 'New note lines', sub: 'Ruled, plain, graph or dotted paper'),
                      _Grid(cols: 4, gap: 10, children: [
                        for (final p in _patterns)
                          _Tile(
                            label: p.$2,
                            selected: currentPattern == p.$1,
                            locked: p.$3 && !pro,
                            previewHeight: 64,
                            compact: true,
                            preview: _PatternPreview(pattern: p.$1),
                            onTap: () => pick(p.$3, '${p.$2} paper', () => vm.setDefaultPattern(p.$1)),
                          ),
                      ]),
                      const SizedBox(height: 26),

                      _Section(
                        title: 'Your public page',
                        sub: 'What readers see on your page and shared notes',
                        trailing: pro ? null : const ProTag(small: false),
                      ),
                      _Grid(cols: 3, gap: 10, children: [
                        for (final d in _pageDesks)
                          _Tile(
                            label: d.$2,
                            selected: look.desk == d.$1,
                            locked: !pro,
                            previewHeight: 74,
                            compact: true,
                            preview: _DeskPreview(palette: NgPalette.forDesk(d.$1), font: look.font, small: true),
                            onTap: () => pickLook('Public page colours', (l) => l.desk = d.$1),
                          ),
                      ]),
                      const SizedBox(height: 14),
                      Text('Page title font', style: T.sans(size: 13, weight: FontWeight.w700, color: c.ink)),
                      const SizedBox(height: 8),
                      _Grid(cols: 3, children: [
                        for (final f in _fonts)
                          _Tile(
                            label: f.$2,
                            selected: look.font == f.$1,
                            locked: !pro,
                            previewHeight: 60,
                            compact: true,
                            preview: _FontPreview(font: f.$1),
                            onTap: () => pickLook('Public page fonts', (l) => l.font = f.$1),
                          ),
                      ]),
                      const SizedBox(height: 14),
                      _SwitchRow(
                        title: 'Show “written in NotesGo”',
                        sub: 'The small line under your public notes',
                        value: look.badge || !pro,
                        onTap: () => pickLook('Hiding the NotesGo line', (l) => l.badge = !(look.badge || !pro)),
                      ),
                      const SizedBox(height: 26),

                      _Section(title: 'Extras'),
                      _SwitchRow(
                        title: 'Paper texture',
                        sub: 'Subtle grain behind your notes',
                        value: set.grain,
                        onTap: vm.toggleGrain,
                      ),
                      const SizedBox(height: 10),
                      _SwitchRow(
                        title: 'Bigger text & buttons',
                        sub: 'Use larger sizes across the app',
                        value: set.largeLayout,
                        onTap: vm.toggleLargeLayout,
                      ),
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
}

// ───────────────────────────── building blocks ─────────────────────────────

class _Section extends StatelessWidget {
  final String title;
  final String? sub;
  final Widget? trailing;
  const _Section({required this.title, this.sub, this.trailing});

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            HandTitle(title, size: 23),
            if (sub != null) Text(sub!, style: T.sans(size: 13, color: c.pencil)),
          ]),
        ),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

/// Fixed-column grid that works inside a ListView.
class _Grid extends StatelessWidget {
  final int cols;
  final double gap;
  final List<Widget> children;
  const _Grid({required this.cols, required this.children, this.gap = 12});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final c in children) SizedBox(width: w, child: c)],
      );
    });
  }
}

/// One choice: preview on top, name underneath, PRO lock or ✓.
class _Tile extends StatelessWidget {
  final String label;
  final Widget preview;
  final double previewHeight;
  final bool selected;
  final bool locked;
  final bool compact;
  final VoidCallback onTap;
  const _Tile({
    required this.label,
    required this.preview,
    required this.onTap,
    this.previewHeight = 90,
    this.selected = false,
    this.locked = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    final v = label.length.isEven ? Wob.a : Wob.b;
    return WobBox(
      variant: v,
      padding: EdgeInsets.all(compact ? 5 : 7),
      color: c.note,
      borderColor: selected ? c.rust : c.ink,
      borderWidth: selected ? 2.6 : 1.5,
      shadow: selected ? const Offset(3, 3) : null,
      shadowColor: c.ink,
      onTap: onTap,
      selected: selected,
      semanticLabel: '$label${locked ? ', Pro' : ''}${selected ? ', selected' : ''}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        ClipPath(
          clipper: ShapeBorderClipper(shape: WobblyBorder(variant: v == Wob.a ? Wob.b : Wob.a)),
          child: SizedBox(
            height: previewHeight,
            child: Stack(fit: StackFit.expand, children: [
              preview,
              if (locked)
                Positioned(
                  right: 5,
                  top: 5,
                  child: WobBox(
                    variant: Wob.b,
                    width: 22,
                    height: 22,
                    color: Ng.note,
                    borderColor: Ng.ink,
                    borderWidth: 1.2,
                    alignment: Alignment.center,
                    child: NgIcon(NgIcons.lock, size: 12, color: Ng.ink),
                  ),
                ),
            ]),
          ),
        ),
        SizedBox(height: compact ? 4 : 7),
        Row(children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: compact ? TextAlign.center : TextAlign.start,
              style: T.sans(size: compact ? 11 : 13, weight: FontWeight.w700, color: c.ink),
            ),
          ),
          if (selected && !compact) NgIcon(NgIcons.check, size: 15, color: c.rust),
          if (locked && !compact) ...[const SizedBox(width: 4), const ProTag()],
        ]),
      ]),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final String title;
  final String sub;
  final bool value;
  final VoidCallback onTap;
  const _SwitchRow({required this.title, required this.sub, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    return WobBox(
      variant: Wob.b,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      color: c.note,
      borderColor: c.ink,
      onTap: onTap,
      selected: value,
      semanticLabel: title,
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: T.sans(size: 15, weight: FontWeight.w500, color: c.ink)),
            Text(sub, style: T.sans(size: 13, color: c.pencil)),
          ]),
        ),
        NgSwitch(value: value),
      ]),
    );
  }
}

TextStyle _fontStyle(String font, double size, Color color) => switch (font) {
      'serif' => GoogleFonts.lora(fontSize: size * .84, fontWeight: FontWeight.w600, color: color, height: 1.05),
      'sans' => T.sans(size: size * .86, weight: FontWeight.w700, color: color, height: 1.05),
      _ => T.handAlways(size: size, color: color, height: 1.05),
    };

// ───────────────────────────── previews ─────────────────────────────

/// A tiny desk: logo line, two tilted notes and a rust "New note" pill.
class _DeskPreview extends StatelessWidget {
  final NgPalette palette;
  final String font;
  final bool small;
  const _DeskPreview({required this.palette, required this.font, this.small = false});

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final k = small ? .72 : 1.0;
    return Desk(
      color: p.paper,
      child: Stack(children: [
        Positioned(
          left: 10 * k,
          top: 8 * k,
          child: Text.rich(
            TextSpan(children: [
              const TextSpan(text: 'Notes'),
              TextSpan(text: 'Go', style: TextStyle(color: p.rust)),
            ]),
            style: _fontStyle(font, 19 * k, p.ink),
          ),
        ),
        Positioned(
          left: 12 * k,
          top: 38 * k,
          child: WobBox(width: 48 * k, height: 44 * k, color: const Color(0xFFFFF3C4), rotate: -5, borderWidth: 1.2),
        ),
        Positioned(
          left: 66 * k,
          top: 44 * k,
          child: WobBox(
            variant: Wob.b,
            width: 48 * k,
            height: 44 * k,
            color: const Color(0xFFE4EEDA),
            rotate: 4,
            borderWidth: 1.2,
          ),
        ),
        Positioned(
          right: 8 * k,
          bottom: 8 * k,
          child: WobBox(
            width: 34 * k,
            height: 14 * k,
            color: Ng.rust,
            borderWidth: 1.2,
            shadow: const Offset(1.5, 1.5),
          ),
        ),
      ]),
    );
  }
}

class _FontPreview extends StatelessWidget {
  final String font;
  const _FontPreview({required this.font});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFFFFFEF0),
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Aa', style: _fontStyle(font, 30, Ng.ink)),
          Text('Sunday list', maxLines: 1, style: _fontStyle(font, 13, Ng.pencil)),
        ]),
      ),
    );
  }
}

class _CardPreview extends StatelessWidget {
  final CardLook look;
  const _CardPreview({required this.look});

  @override
  Widget build(BuildContext context) {
    Widget card(Color color, double deg, Wob v) => WobBox(
          variant: v,
          width: 34,
          height: 42,
          color: color,
          rotate: deg * look.tilt,
          borderWidth: look.border,
          shadow: look.shadow == null ? null : const Offset(2, 2),
          padding: const EdgeInsets.fromLTRB(5, 7, 5, 5),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(height: 3, width: 18, color: const Color(0x991A1A1A)),
            const SizedBox(height: 4),
            Container(height: 2, width: 22, color: const Color(0x401A1A1A)),
            const SizedBox(height: 3),
            Container(height: 2, width: 16, color: const Color(0x401A1A1A)),
          ]),
        );
    return ColoredBox(
      color: NgTheme.colors(context).paper,
      child: Center(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          card(const Color(0xFFFBE3D6), -6, Wob.a),
          const SizedBox(width: 6),
          card(const Color(0xFFDFE9F3), 5, Wob.b),
        ]),
      ),
    );
  }
}

class _PaperPreview extends StatelessWidget {
  final Color color;
  const _PaperPreview({required this.color});
  @override
  Widget build(BuildContext context) => ColoredBox(
        color: color,
        child: const CustomPaint(painter: PaperPainter(pattern: 'ruled')),
      );
}

class _MixPreview extends StatelessWidget {
  const _MixPreview();
  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: NgTheme.colors(context).paper,
      child: Center(
        child: SizedBox(
          width: 44,
          height: 36,
          child: Stack(children: [
            Positioned(left: 0, top: 4, child: WobBox(width: 22, height: 26, color: Ng.papers[1].color, rotate: -10, borderWidth: 1.2)),
            Positioned(left: 11, top: 2, child: WobBox(width: 22, height: 26, color: Ng.papers[2].color, rotate: 2, borderWidth: 1.2)),
            Positioned(left: 22, top: 5, child: WobBox(width: 22, height: 26, color: Ng.papers[3].color, rotate: 11, borderWidth: 1.2)),
          ]),
        ),
      ),
    );
  }
}

class _PatternPreview extends StatelessWidget {
  final String pattern;
  const _PatternPreview({required this.pattern});
  @override
  Widget build(BuildContext context) => ColoredBox(
        color: const Color(0xFFFFFEF0),
        child: CustomPaint(painter: PaperPainter(pattern: pattern)),
      );
}

/// The current look, live: logo line, a heading in the chosen font and two
/// sample notes drawn with the chosen card style and new-note paper.
class _LivePreview extends StatelessWidget {
  final String defaultPaper;
  const _LivePreview({required this.defaultPaper});

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    final paper = defaultPaper.isEmpty ? '#FFF3C4' : defaultPaper;
    final samples = [
      Note(
        id: 'preview-a',
        title: 'Sunday market list',
        content: 'Tomatoes, fresh mint, two kinds of bread, flowers for the desk.',
        folder: 'Personal',
        color: paper,
        fav: true,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
      Note(
        id: 'preview-bb',
        title: 'Half-baked ideas',
        content: '- [x] Plant reminder\n- [ ] Flatmate grocery list\n- [ ] Postcard app',
        folder: 'Ideas',
        color: defaultPaper.isEmpty ? '#E4EEDA' : paper,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    ];
    return WobBox(
      variant: Wob.b,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
      color: c.paper,
      borderColor: c.ink,
      borderWidth: 2,
      shadow: const Offset(3, 4),
      shadowColor: c.ink,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text('PREVIEW', style: T.label(color: c.pencil)),
          const Spacer(),
          const Logo(size: 20),
        ]),
        const SizedBox(height: 8),
        HandTitle('Your little corner of the internet.', size: 22),
        const Align(alignment: Alignment.centerLeft, child: Squiggle(width: 110)),
        const SizedBox(height: 12),
        IgnorePointer(child: NoteGrid(notes: samples, onOpen: (_) {})),
      ]),
    );
  }
}
