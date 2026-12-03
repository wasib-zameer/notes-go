import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/text.dart';
import '../core/widgets/common.dart';
import '../core/widgets/icons.dart';
import '../widgets/note_cards.dart';
import '../core/widgets/wobbly.dart';
import 'editor_screen.dart';
import '../app/shell/shell_view.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => SearchScreenState();
}

class SearchScreenState extends State<SearchScreen> {
  final q = TextEditingController();
  final focus = FocusNode();
  String filter = 'all';

  void setQuery(String text) {
    q.text = text;
    q.selection = TextSelection.collapsed(offset: text.length);
    setState(() {});
  }

  @override
  void dispose() {
    q.dispose();
    focus.dispose();
    super.dispose();
  }

  bool _passes(Note n) => switch (filter) {
        'private' => !n.isPublished,
        'public' => n.isPublished,
        'fav' => n.fav,
        _ => true,
      };

  /// Splits text around the first match for <mark> highlighting.
  (String, String, String) _split(String text, String needle) {
    if (needle.isEmpty) return (text, '', '');
    final i = text.toLowerCase().indexOf(needle);
    if (i < 0) return (text, '', '');
    return (text.substring(0, i), text.substring(i, i + needle.length), text.substring(i + needle.length));
  }

  String _snippetAround(String plain, String needle) {
    final flat = plain.replaceAll(RegExp(r'\s+'), ' ').trim();
    final i = flat.toLowerCase().indexOf(needle);
    if (i < 0) return flat.length > 140 ? '${flat.substring(0, 140)}…' : flat;
    final start = i > 50 ? i - 40 : 0;
    final end = i + needle.length + 100 > flat.length ? flat.length : i + needle.length + 100;
    return '${start > 0 ? '…' : ''}${flat.substring(start, end)}${end < flat.length ? '…' : ''}';
  }

  void _open(Note n) {
    AppState.I.addRecentSearch(q.text);
    Navigator.of(context).push(instantRoute(EditorScreen(noteId: n.id)));
  }

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    final inset = MediaQuery.of(context).padding.bottom;
    return ListenableBuilder(
      listenable: AppState.I,
      builder: (context, _) {
        final s = AppState.I;
        final needle = q.text.trim().toLowerCase();
        final tagNeedle = needle.startsWith('#') ? needle.substring(1) : null;
        final results = needle.isEmpty
            ? <Note>[]
            : s.activeNotes.where((n) {
                if (!_passes(n)) return false;
                if (tagNeedle != null) return n.tags.any((t) => t.startsWith(tagNeedle));
                final hay = '${n.title} ${mdToPlain(n.content)} ${n.tags.join(' ')} ${n.folder}'.toLowerCase();
                return hay.contains(needle);
              }).toList();
        final chips = [('all', 'All'), ('private', 'Private'), ('public', 'Public'), ('fav', 'Favorites')];
        return TabPage(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                HandTitle('Find a note', size: 32, height: 1),
                const SizedBox(height: 12),
                WobBox(
                  variant: Wob.b,
                  height: 50,
                  padding: const EdgeInsets.only(left: 14, right: 6),
                  color: c.note,
                  borderColor: c.ink,
                  child: Row(children: [
                    NgIcon(NgIcons.search, size: 20, color: c.ink),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: q,
                        focusNode: focus,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (v) => AppState.I.addRecentSearch(v),
                        textInputAction: TextInputAction.search,
                        cursorColor: c.rust,
                        style: T.sans(size: 16, color: c.ink),
                        decoration: InputDecoration.collapsed(
                          hintText: 'Search notes, tags, folders…',
                          hintStyle: T.sans(size: 16, color: c.pencil),
                        ),
                      ),
                    ),
                    if (q.text.isNotEmpty)
                      Tap(
                        onTap: () => setQuery(''),
                        label: 'Clear search',
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: Center(
                            child: NgIcon(NgIcons.close.replaceAll('stroke-width="2"', 'stroke-width="2.2"'),
                                size: 16, color: c.ink),
                          ),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (var i = 0; i < chips.length; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Pill(
                        label: chips[i].$2,
                        selected: filter == chips[i].$1,
                        hPad: 13,
                        fixedInk: true,
                        onTap: () => setState(() => filter = chips[i].$1),
                      ),
                    ],
                  ]),
                ),
              ]),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 100 + inset),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  if (needle.isEmpty) ..._recent(context, c, s.recentSearches),
                  if (needle.isNotEmpty && results.isNotEmpty) ...[
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        '${results.length} ${results.length == 1 ? 'note' : 'notes'} mention “${q.text.trim()}”',
                        style: T.sans(size: 13, color: c.pencil),
                      ),
                    ),
                    for (var i = 0; i < results.length; i++) ...[
                      const SizedBox(height: 12),
                      _result(context, results[i], i, needle),
                    ],
                  ],
                  if (needle.isNotEmpty && results.isEmpty) _empty(context, c),
                ],
              ),
            ),
          ]),
        );
      },
    );
  }

  List<Widget> _recent(BuildContext context, NgPalette c, List<String> recent) {
    if (recent.isEmpty) {
      return [
        const SizedBox(height: 4),
        Text('Search titles, words inside notes, #tags and folders.', style: T.sans(size: 14, color: c.pencil)),
      ];
    }
    return [
      HandTitle('Recent searches', size: 21),
      const SizedBox(height: 8),
      for (final r in recent)
        Tap(
          onTap: () => setQuery(r),
          label: 'Search for $r',
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.sand, width: 1.5))),
            child: Row(children: [
              NgIcon(NgIcons.history, size: 18, color: c.ink),
              const SizedBox(width: 10),
              Expanded(child: Text(r, style: T.sans(size: 15, color: c.ink))),
            ]),
          ),
        ),
    ];
  }

  Widget _result(BuildContext context, Note n, int i, String needle) {
    const mark = Color(0xBFC4A77D);
    final (t1, t2, t3) = _split(n.displayTitle, needle);
    final (s1, s2, s3) = _split(_snippetAround(mdToPlain(n.content), needle), needle);
    final hand = T.hand(context, size: 21, color: Ng.ink, height: 1.1);
    final body = T.sans(size: 13, color: Ng.body, height: 1.45);
    return Tilt(
      deg: n.tilt * .5 * CardLook.of(context).tilt,
      child: WobBox(
        variant: i.isEven ? Wob.a : Wob.b,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        color: n.paper,
        onTap: () => _open(n),
        semanticLabel: n.displayTitle,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Text('${n.category} · ${relTime(n.updatedAt)}'.toUpperCase(),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: T.label()),
            ),
            Text(n.privacyLabel.toUpperCase(), style: T.label()),
          ]),
          const SizedBox(height: 6),
          Text.rich(TextSpan(style: hand, children: [
            TextSpan(text: t1),
            TextSpan(text: t2, style: const TextStyle(backgroundColor: mark)),
            TextSpan(text: t3),
          ])),
          if (s1.isNotEmpty || s2.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text.rich(TextSpan(style: body, children: [
              TextSpan(text: s1),
              TextSpan(text: s2, style: const TextStyle(backgroundColor: mark)),
              TextSpan(text: s3),
            ])),
          ],
          if (n.tags.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(n.tags.map((t) => '#$t').join('  '), style: T.sans(size: 12, color: Ng.pencil)),
          ],
        ]),
      ),
    );
  }

  Widget _empty(BuildContext context, NgPalette c) {
    final term = q.text.trim();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 30),
      child: Column(children: [
        SvgPicture.string(NgIcons.searchEmpty, width: 96, height: 80, excludeFromSemantics: true),
        const SizedBox(height: 10),
        HandTitle('Nothing scribbled about “$term” yet', size: 24, align: TextAlign.center),
        const SizedBox(height: 10),
        Text('Try another word, or start a note about it.',
            textAlign: TextAlign.center, style: T.sans(size: 14, color: c.pencil)),
        const SizedBox(height: 16),
        NgButton(
          label: 'New note “$term”',
          kind: BtnKind.rust,
          variant: Wob.b,
          height: 46,
          onTap: () => Navigator.of(context)
              .push(instantRoute(EditorScreen(draft: AppState.I.draftNote(title: term)))),
        ),
      ]),
    );
  }
}
