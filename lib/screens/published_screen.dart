import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../features/notes/presentation/viewmodels/notes_viewmodel.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/text.dart';
import '../core/widgets/common.dart';
import '../core/widgets/icons.dart';
import '../features/notes/presentation/widgets/note_cards.dart';
import '../core/widgets/wobbly.dart';
import 'author_screen.dart';
import 'pro_screen.dart';
import 'public_note_screen.dart';
import '../app/shell/shell_view.dart';

class PublishedScreen extends ConsumerStatefulWidget {
  const PublishedScreen({super.key});
  @override
  ConsumerState<PublishedScreen> createState() => _PublishedScreenState();
}

class _PublishedScreenState extends ConsumerState<PublishedScreen> {
  String filter = 'all';
  Map<String, int> views = {};
  StreamSubscription<Map<String, int>>? _views;

  @override
  void initState() {
    super.initState();
    _views = AppState.I.viewCounts().listen((v) {
      if (mounted) setState(() => views = v);
    });
  }

  @override
  void dispose() {
    _views?.cancel();
    super.dispose();
  }

  void _toast(String m, {VoidCallback? undo}) =>
      showToast(context, m, actionLabel: undo == null ? null : 'Undo', onAction: undo);

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    final inset = MediaQuery.of(context).padding.bottom;
    // Notes from NotesViewModel; profile, connection and Pro still from
    // AppState until Phase 6/7.
    final published = ref.watch(notesViewModelProvider).published;
    return ListenableBuilder(
      listenable: AppState.I,
      builder: (context, _) {
        final s = AppState.I;
        final user = s.username;
        final all = published;
        final items = all.where((n) {
          switch (filter) {
            case 'public':
              return n.visibility == NoteVis.public;
            case 'unlisted':
              return n.visibility == NoteVis.unlisted;
            case 'locked':
              return n.locked;
          }
          return true;
        }).toList();
        final chips = [('all', 'All'), ('public', 'Public'), ('unlisted', 'Unlisted'), ('locked', 'Locked')];
        return TabPage(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                HandTitle('Published', size: 32, height: 1),
                const SizedBox(height: 12),
                WobBox(
                  variant: Wob.b,
                  rotate: -.6,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  color: Ng.kraft,
                  onTap: () => Navigator.of(context).push(instantRoute(AuthorScreen(username: user))),
                  semanticLabel: 'Your public page',
                  child: Row(children: [
                    Avatar(name: s.profile?.name ?? '', size: 44, fontSize: 24, bg: Ng.note),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Your public page', style: T.sans(size: 15, weight: FontWeight.w700, color: Ng.ink)),
                        const SizedBox(height: 1),
                        Text(AppState.profileLink(user),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: T.sans(size: 13, color: Ng.ink)),
                      ]),
                    ),
                    NgIcon(NgIcons.chevron, size: 20, color: Ng.ink),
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
                        hPad: 12,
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
                children: [
                  if (!s.connected && all.isEmpty)
                    EmptyState(
                      a: const Color(0xFFFBE3D6),
                      b: const Color(0xFFECE2F1),
                      icon: NgIcons.cloudOff,
                      title: 'Can’t load shared notes right now',
                      body: 'You can keep writing — private notes work offline and sync when you’re back.',
                      action: PrimaryButton(
                        label: 'Keep writing',
                        variant: Wob.b,
                        height: 52,
                        fontSize: 22,
                        onTap: () => Shell.of(context)?.go(0),
                      ),
                    )
                  else if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 40),
                      child: Column(children: [
                        HandTitle('Nothing here yet', size: 24, align: TextAlign.center),
                        const SizedBox(height: 8),
                        Text.rich(
                          TextSpan(children: [
                            const TextSpan(text: 'Open any note and flip it to '),
                            TextSpan(text: 'Public', style: T.sans(size: 14, weight: FontWeight.w700, color: c.pencil)),
                            const TextSpan(text: ' to share it.'),
                          ]),
                          textAlign: TextAlign.center,
                          style: T.sans(size: 14, color: c.pencil),
                        ),
                      ]),
                    )
                  else
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const SizedBox(height: 16),
                      _card(context, items[i], i, user),
                    ],
                ],
              ),
            ),
          ]),
        );
      },
    );
  }

  /// "128 views" for Pro; a locked teaser otherwise.
  Widget _viewsLine(BuildContext context, Note n) {
    final pro = AppState.I.pro;
    final count = views[n.slug] ?? 0;
    return Tap(
      onTap: pro ? null : () => requirePro(context, feature: 'View counts'),
      label: pro ? '$count ${count == 1 ? 'view' : 'views'}' : 'View counts, NotesGo Pro',
      child: Row(children: [
        NgIcon(NgIcons.eye, size: 15, color: Ng.ink),
        const SizedBox(width: 5),
        if (pro)
          Text('$count ${count == 1 ? 'view' : 'views'}',
              style: T.sans(size: 12, weight: FontWeight.w700, color: Ng.ink))
        else ...[
          Text('See how many people read this', style: T.sans(size: 12, color: Ng.pencil)),
          const SizedBox(width: 6),
          const ProTag(),
        ],
      ]),
    );
  }

  Widget _card(BuildContext context, Note n, int i, String user) {
    final link = AppState.noteLink(user, n.slug);
    Widget action(String label, VoidCallback onTap, {Color color = Ng.ink, String? icon, String? aria}) => Expanded(
          child: Tap(
            onTap: onTap,
            label: aria ?? label,
            child: SizedBox(
              height: 44,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (icon != null) ...[NgIcon(icon, size: 16, color: color), const SizedBox(width: 5)],
                Flexible(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.sans(size: 13, weight: FontWeight.w700, color: color)),
                ),
              ]),
            ),
          ),
        );
    return Tilt(
      deg: n.tilt * .6 * CardLook.of(context).tilt,
      child: WobBox(
        variant: wobFor(i),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        color: n.paper,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            WobBox(
              variant: Wob.b,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              color: Ng.ink,
              borderWidth: 0,
              child: Text(n.privacyLabel, style: T.sans(size: 12, weight: FontWeight.w700, color: Ng.note)),
            ),
            if (n.locked) ...[
              const SizedBox(width: 6),
              WobBox(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  NgIcon(NgIcons.lock.replaceAll('stroke-width="1.8"', 'stroke-width="2.2"'), size: 12, color: Ng.ink),
                  const SizedBox(width: 4),
                  Text('Password', style: T.sans(size: 12, weight: FontWeight.w700, color: Ng.ink)),
                ]),
              ),
            ],
            const Spacer(),
            Text('Published ${shortDate(n.publishedAt)}', style: T.sans(size: 12, color: Ng.pencil)),
          ]),
          const SizedBox(height: 6),
          Tap(
            onTap: () => Navigator.of(context)
                .push(instantRoute(PublicNoteScreen(username: user, slug: n.slug, ownerNote: n))),
            label: 'Open ${n.displayTitle}',
            child: Text(n.displayTitle, style: T.hand(context, size: 22, color: Ng.ink, height: 1.1)),
          ),
          const SizedBox(height: 6),
          Text(link, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.sans(size: 12, color: Ng.pencil)),
          const SizedBox(height: 6),
          _viewsLine(context, n),
          const SizedBox(height: 8),
          const DashedLine(color: Color(0x471A1A1A)),
          const SizedBox(height: 6),
          Row(children: [
            action('Copy link', () {
              Clipboard.setData(ClipboardData(text: AppState.https(link)));
              _toast('Link copied');
            }, icon: NgIcons.link),
            action(
              n.visibility == NoteVis.public ? 'Make unlisted' : 'Make public',
              () {
                final toPublic = n.visibility != NoteVis.public;
                ref.read(notesViewModelProvider.notifier).setVisibility(n, toPublic ? NoteVis.public : NoteVis.unlisted);
                _toast(toPublic ? 'Now listed on your profile' : 'Hidden from your profile');
              },
              aria: n.visibility == NoteVis.public
                  ? 'Make ${n.displayTitle} unlisted'
                  : 'Show ${n.displayTitle} on your profile',
            ),
            action('Unpublish', () async {
              final ok = await confirmDialog(
                context,
                title: 'Unpublish this note?',
                body: 'The link ${AppState.noteLink(user, n.slug)} will stop working. '
                    'The note stays in your notebook as private.',
                cancelLabel: 'Keep public',
                okLabel: 'Unpublish',
                danger: false,
              );
              if (!ok || !mounted) return;
              final before = n;
              final notes = ref.read(notesViewModelProvider.notifier);
              notes.unpublish(n);
              _toast('Unpublished — the note is private again', undo: () => notes.restorePublished(before));
            }, color: Ng.danger),
          ]),
        ]),
      ),
    );
  }
}
