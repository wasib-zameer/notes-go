import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/shell/shell_view.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/parse.dart';
import '../../../../core/utils/text.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/grain.dart';
import '../../../../core/widgets/icons.dart';
import '../../../../core/widgets/wobbly.dart';
import '../../data/models/public_profile.dart';
import '../../data/public_links.dart';
import '../viewmodels/author_viewmodel.dart';
import '../widgets/page_look.dart';
import 'public_note_view.dart';

/// Public author page: notesgo/@username.
class AuthorView extends ConsumerWidget {
  final String username;
  final bool standalone;
  const AuthorView({super.key, required this.username, this.standalone = false});

  void _copy(BuildContext context) {
    Clipboard.setData(ClipboardData(text: PublicLinks.https(PublicLinks.profileLink(username))));
    showToast(context, 'Profile link copied', bottom: 28);
  }

  void _open(BuildContext context, NoteSummary s) => Navigator.of(context).push(instantRoute(
        PublicNoteView(username: username, slug: s.slug, standalone: standalone),
      ));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(authorViewModelProvider(username));
    return PageLookTheme(look: page.value?.look, child: Builder(builder: (context) => _page(context, page)));
  }

  Widget _page(BuildContext context, AsyncValue<PublicProfile?> page) {
    final c = NgTheme.colors(context);
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      body: Desk(
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 4),
              child: Row(children: [
                if (canPop) IconBox(icon: NgIcons.back, label: 'Back', onTap: () => Navigator.pop(context)),
                const Spacer(),
                NgButton(
                  label: 'Copy profile link',
                  variant: Wob.b,
                  height: 44,
                  fontSize: 14,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  leading: NgIcon(NgIcons.link.replaceAll('stroke-width="1.8"', 'stroke-width="1.9"'),
                      size: 18, color: c.ink),
                  onTap: () => _copy(context),
                ),
              ]),
            ),
            Expanded(child: _body(context, c, page)),
          ]),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, NgPalette c, AsyncValue<PublicProfile?> page) {
    if (page.isLoading) return const Center(child: Logo(size: 34));
    final error = page.hasError ? 'Couldn’t load this page. Check your connection.' : null;
    final p = page.value;
    if (p == null) {
      return Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          HandTitle(error == null ? 'No one here by that name' : 'Hmm, no connection', size: 28, align: TextAlign.center),
          const SizedBox(height: 10),
          Text(error ?? '@$username doesn’t have a public page.',
              textAlign: TextAlign.center, style: T.sans(size: 14, color: c.pencil)),
        ]),
      );
    }
    // Group notes by month.
    final groups = <String, List<NoteSummary>>{};
    for (final n in p.notes) {
      groups.putIfAbsent(monthYear(n.publishedAt), () => []).add(n);
    }
    final count = p.notes.length;
    var cardIndex = 0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 40),
      children: [
        Column(children: [
          Stack(clipBehavior: Clip.none, children: [
            Avatar(name: p.name, size: 92, fontSize: 48, borderWidth: 2, rotate: -3),
            const Positioned(top: -6, right: -14, child: Tape(width: 46, height: 14, rotate: 28)),
          ]),
          const SizedBox(height: 14),
          HandTitle(p.name, size: 34, height: 1, align: TextAlign.center),
          const SizedBox(height: 6),
          Text(PublicLinks.profileLink(p.username), style: T.sans(size: 14, color: c.pencil)),
          if (p.bio.isNotEmpty) ...[
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: Text(p.bio, textAlign: TextAlign.center, style: T.sans(size: 15, height: 1.55, color: c.ink)),
            ),
          ],
          const SizedBox(height: 12),
          WobBox(
            variant: Wob.b,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            borderColor: c.kraft,
            dashed: true,
            child: Text(
              '$count public ${count == 1 ? 'note' : 'notes'} · writing since ${shortMonthYear(p.since)}',
              style: T.sans(size: 13, color: c.pencil),
            ),
          ),
        ]),
        const SizedBox(height: 22),
        if (p.notes.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: HandTitle('No public notes yet', size: 22, align: TextAlign.center),
          ),
        for (final g in groups.entries) ...[
          Row(children: [
            HandTitle(g.key, size: 22),
            const SizedBox(width: 10),
            const Expanded(child: WavyRule()),
          ]),
          const SizedBox(height: 16),
          for (var i = 0; i < g.value.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            _noteCard(context, g.value[i], cardIndex++),
          ],
          const SizedBox(height: 22),
        ],
        if (p.notes.isNotEmpty)
          Text('that’s everything so far ✎',
              textAlign: TextAlign.center, style: T.handAlways(size: 17, color: c.pencil)),
      ],
    );
  }

  Widget _noteCard(BuildContext context, NoteSummary n, int i) {
    final featured = i == 0;
    final paper = parseHex(n.color, const Color(0xFFE4EEDA));
    final meta = [
      if (n.folder.isNotEmpty) n.folder,
      shortDate(n.publishedAt),
      '${n.readMins} min',
    ].join(' · ').toUpperCase();
    final card = WobBox(
      variant: i.isEven ? Wob.a : Wob.b,
      rotate: i.isEven ? -.8 : .7,
      padding: featured ? const EdgeInsets.fromLTRB(18, 18, 18, 16) : const EdgeInsets.all(16),
      color: paper,
      onTap: () => _open(context, n),
      semanticLabel: n.title,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(meta, style: T.label())),
          if (n.locked) NgIcon(NgIcons.lock, size: 14, color: Ng.pencil),
        ]),
        const SizedBox(height: 8),
        Text(n.title, style: T.hand(context, size: featured ? 28 : 23, color: Ng.ink, height: featured ? 1.05 : 1.08)),
        if (n.excerpt.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(n.excerpt, style: T.sans(size: 14, height: 1.55, color: const Color(0xFF333333))),
        ],
        if (featured) ...[
          const SizedBox(height: 8),
          Text('Read note →', style: T.sans(size: 13, weight: FontWeight.w700, color: Ng.rust)),
        ],
      ]),
    );
    if (!featured) return card;
    return Stack(clipBehavior: Clip.none, children: [
      card,
      const Positioned(top: -9, left: 0, right: 0, child: Center(child: Tape(width: 60, height: 18))),
    ]);
  }
}
