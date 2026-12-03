import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../core/services/ads/ads_service.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/text.dart';
import '../core/widgets/common.dart';
import '../core/widgets/grain.dart';
import '../core/widgets/icons.dart';
import '../widgets/note_cards.dart';
import '../core/widgets/wobbly.dart';
import '../features/settings/presentation/viewmodels/settings_viewmodel.dart';
import 'editor_screen.dart';
import '../app/shell/shell_view.dart';
import 'trash_screen.dart';

/// Home filter: all / private / public / fav / folder:<name> / tag:<name>.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String filter = 'all';

  static void openNote(BuildContext context, Note n) =>
      Navigator.of(context).push(instantRoute(EditorScreen(noteId: n.id)));

  static void newNote(BuildContext context, {String title = ''}) =>
      Navigator.of(context).push(instantRoute(EditorScreen(draft: AppState.I.draftNote(title: title))));

  List<Note> _apply(List<Note> all) {
    if (filter == 'private') return all.where((n) => !n.isPublished).toList();
    if (filter == 'public') return all.where((n) => n.isPublished).toList();
    if (filter == 'fav') return all.where((n) => n.fav).toList();
    if (filter == 'reminders') {
      // Upcoming first (soonest on top), then the ones that already rang.
      final now = DateTime.now();
      final list = all.where((n) => n.hasReminder).toList();
      int key(Note n) => n.nextReminder(now)?.millisecondsSinceEpoch ?? (1 << 52) - n.reminderTime!.millisecondsSinceEpoch;
      list.sort((a, b) => key(a).compareTo(key(b)));
      return list;
    }
    if (filter.startsWith('folder:')) {
      final f = filter.substring(7);
      return all.where((n) => n.folder == f).toList();
    }
    if (filter.startsWith('tag:')) {
      final t = filter.substring(4);
      return all.where((n) => n.tags.contains(t)).toList();
    }
    return all;
  }

  String get _title {
    if (filter.startsWith('folder:')) return filter.substring(7);
    if (filter.startsWith('tag:')) return '#${filter.substring(4)}';
    return const {
          'all': 'All notes',
          'private': 'Private notes',
          'public': 'Published notes',
          'fav': 'Favorites',
          'reminders': 'Reminders',
        }[filter] ??
        'All notes';
  }

  void _openDrawer() {
    final c = NgTheme.colors(context);
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close library menu',
      barrierColor: c.scrim,
      transitionDuration: Duration.zero,
      pageBuilder: (ctx, a, b) => Align(
        alignment: Alignment.centerLeft,
        child: LibraryDrawer(
          current: filter,
          onPick: (f) {
            Navigator.pop(ctx);
            setState(() => filter = f);
          },
          onTrash: () {
            Navigator.pop(ctx);
            Navigator.of(context).push(instantRoute(const TrashScreen()));
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    final baseInset = MediaQuery.of(context).padding.bottom;
    final grid = ref.watch(settingsViewModelProvider.select((s) => s.gridView));
    return ListenableBuilder(
      // Rebuild when notes change, and when the banner ad appears/hides.
      listenable: Listenable.merge([AppState.I, AdsService.I.visibleHeight]),
      builder: (context, _) {
        final s = AppState.I;
        // The banner ad sits right above the tab bar; lift the FAB over it.
        final inset = baseInset + AdsService.I.liftFor(context);
        final all = s.activeNotes;
        final list = _apply(all);
        final pinned = all.where((n) => n.pinned).toList();
        return Stack(children: [
          TabPage(
            child: Column(children: [
              _Header(onMenu: _openDrawer),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(20, 18, 20, 150 + inset),
                  children: [
                    Text('Hi ${s.profile?.firstName ?? ''} · ${longToday()}',
                        style: T.sans(size: 13, color: c.pencil)),
                    const SizedBox(height: 4),
                    HandTitle('Your thoughts, your little corner of the internet.', size: 28),
                    const SizedBox(height: 4),
                    const Align(alignment: Alignment.centerLeft, child: Squiggle(width: 150)),
                    const SizedBox(height: 18),
                    WobBox(
                      variant: Wob.b,
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      color: c.note,
                      borderColor: c.ink,
                      onTap: () => Shell.of(context)?.go(1),
                      semanticLabel: 'Search notes',
                      child: Row(children: [
                        NgIcon(NgIcons.search, size: 20, color: c.pencil),
                        const SizedBox(width: 10),
                        Text('Search notes, tags, folders…', style: T.sans(size: 15, color: c.pencil)),
                      ]),
                    ),
                    const SizedBox(height: 18),
                    _filterRow(c, grid),
                    if (filter == 'all' && pinned.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Row(children: [
                        NgIcon(NgIcons.pin, size: 20, color: Ng.rust),
                        const SizedBox(width: 6),
                        const HandTitle('Pinned', size: 22),
                      ]),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        padding: const EdgeInsets.fromLTRB(0, 6, 0, 10),
                        child: Row(children: [
                          for (var i = 0; i < pinned.length; i++) ...[
                            if (i > 0) const SizedBox(width: 14),
                            PinnedCard(note: pinned[i], onTap: () => openNote(context, pinned[i])),
                          ]
                        ]),
                      ),
                    ],
                    const SizedBox(height: 18),
                    if (s.notesLoaded && all.isEmpty)
                      _firstRun(context)
                    else ...[
                      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Expanded(
                          child: Text.rich(TextSpan(children: [
                            TextSpan(text: _title, style: T.hand(context, size: 22, color: c.ink)),
                            TextSpan(
                                text: ' · ${list.length} ${list.length == 1 ? 'note' : 'notes'}',
                                style: T.sans(size: 13, color: c.pencil)),
                          ])),
                        ),
                        Text(filter == 'reminders' ? 'Soonest first' : 'Recently edited',
                            style: T.sans(size: 13, color: c.pencil)),
                      ]),
                      const SizedBox(height: 12),
                      if (!s.notesLoaded)
                        const SizedBox(height: 120)
                      else if (list.isEmpty)
                        _emptyFilter(context)
                      else if (grid)
                        NoteGrid(notes: list, onOpen: (n) => openNote(context, n))
                      else
                        Column(children: [
                          for (var i = 0; i < list.length; i++) ...[
                            if (i > 0) const SizedBox(height: 10),
                            ListNoteRow(note: list[i], index: i, onTap: () => openNote(context, list[i])),
                          ]
                        ]),
                    ],
                  ],
                ),
              ),
            ]),
          ),
          // The empty states have their own button, so the FAB steps aside.
          if (!(s.notesLoaded && (all.isEmpty || (list.isEmpty && filter == 'fav'))))
            Positioned(
            right: 18,
            bottom: 106 + inset,
            child: PrimaryButton(
              label: 'New note',
              height: 54,
              padding: const EdgeInsets.only(left: 16, right: 20),
              rotate: -1.5,
              leading: NgIcon(NgIcons.pen, size: 22, color: Ng.note),
              onTap: () => newNote(context),
            ),
          ),
        ]);
      },
    );
  }

  Widget _filterRow(NgPalette c, bool grid) {
    final tabs = [('all', 'All'), ('private', 'Private'), ('public', 'Public')];
    return Row(children: [
      Expanded(
        child: Semantics(
          label: 'Filter notes by visibility',
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            for (final t in tabs) Pill(label: t.$2, selected: filter == t.$1, onTap: () => setState(() => filter = t.$1)),
          ]),
        ),
      ),
      _layoutBtn(c, NgIcons.grid, 'Grid view', grid, () => ref.read(settingsViewModelProvider.notifier).setGridView(true)),
      const SizedBox(width: 4),
      _layoutBtn(c, NgIcons.list, 'List view', !grid, () => ref.read(settingsViewModelProvider.notifier).setGridView(false)),
    ]);
  }

  Widget _layoutBtn(NgPalette c, String icon, String label, bool on, VoidCallback tap) => WobBox(
        variant: Wob.b,
        width: 40,
        height: 36,
        color: on ? c.ink : Colors.transparent,
        borderColor: c.ink,
        onTap: tap,
        selected: on,
        semanticLabel: label,
        alignment: Alignment.center,
        child: NgIcon(icon, size: 18, color: on ? c.paper : c.ink),
      );

  Widget _firstRun(BuildContext context) => EmptyState(
        a: const Color(0xFFFFF3C4),
        b: const Color(0xFFFFFEF0),
        icon: NgIcons.pen,
        title: 'A fresh, empty notebook',
        body: 'Write your first note — it stays private until you decide to share it.',
        action: PrimaryButton(
          label: 'Write first note',
          variant: Wob.b,
          height: 52,
          fontSize: 22,
          padding: const EdgeInsets.symmetric(horizontal: 22),
          onTap: () => newNote(context),
        ),
      );

  Widget _emptyFilter(BuildContext context) {
    if (filter == 'reminders') {
      return EmptyState(
        a: const Color(0xFFFBE3D6),
        b: const Color(0xFFFFF3C4),
        icon: NgIcons.bell,
        title: 'No reminders yet',
        body: 'Open a note and tap “Remind me” — NotesGo will nudge you at the right time.',
      );
    }
    if (filter == 'fav') {
      return EmptyState(
        a: const Color(0xFFE4EEDA),
        b: const Color(0xFFFFF3C4),
        icon: NgIcons.star,
        title: 'No favorites yet',
        body: 'Tap the star on any note to keep it close at hand.',
        action: PrimaryButton(
          label: 'Browse notes',
          variant: Wob.b,
          height: 52,
          fontSize: 22,
          onTap: () => setState(() => filter = 'all'),
        ),
      );
    }
    final c = NgTheme.colors(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 30),
      child: Column(children: [
        HandTitle('Nothing here yet', size: 24, align: TextAlign.center),
        const SizedBox(height: 8),
        Text(
          filter == 'public'
              ? 'Open any note and flip it to Public to share it.'
              : 'Notes you add will show up here.',
          textAlign: TextAlign.center,
          style: T.sans(size: 14, color: c.pencil),
        ),
      ]),
    );
  }
}

class _Header extends StatelessWidget {
  final VoidCallback onMenu;
  const _Header({required this.onMenu});

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    final s = AppState.I;
    final String label;
    final String aria;
    final Color color;
    final String icon;
    if (!s.connected) {
      label = s.pending > 0 ? 'Offline · ${s.pending}' : 'Offline';
      aria = s.pending > 0
          ? 'Offline. ${s.pending} changes saved on this phone, waiting to sync'
          : 'Offline. Your notes are saved on this phone';
      color = c.rust;
      icon = NgIcons.cloudOff;
    } else if (s.pending > 0) {
      label = 'Saving…';
      aria = 'Saving changes';
      color = c.pencil;
      icon = NgIcons.cloud;
    } else {
      label = 'Synced';
      aria = 'All notes synced';
      color = c.ink;
      icon = NgIcons.cloudOk;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: Row(children: [
        IconBox(icon: NgIcons.menu, label: 'Open library menu', iconSize: 22, onTap: onMenu),
        const SizedBox(width: 10),
        const Expanded(child: Logo(size: 30)),
        WobBox(
          variant: Wob.b,
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          color: c.chip,
          borderColor: c.kraft,
          dashed: true,
          semanticLabel: aria,
          onTap: () => showToast(context, aria, top: 74, bottom: null),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            NgIcon(icon, size: 18, color: color),
            const SizedBox(width: 6),
            Text(label, style: T.sans(size: 12, weight: FontWeight.w500, color: color)),
          ]),
        ),
        const SizedBox(width: 10),
        Avatar(
          name: s.profile?.name ?? '',
          label: 'Your profile and settings',
          onTap: () => Shell.of(context)?.go(3),
        ),
      ]),
    );
  }
}

/// Library drawer: views, folders, tags, dark mode, trash.
class LibraryDrawer extends ConsumerWidget {
  final String current;
  final ValueChanged<String> onPick;
  final VoidCallback onTrash;
  const LibraryDrawer({super.key, required this.current, required this.onPick, required this.onTrash});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = ref.watch(settingsViewModelProvider.select((s) => s.dark));
    return ListenableBuilder(
      listenable: AppState.I,
      builder: (context, _) {
        final c = NgTheme.colors(context);
        final s = AppState.I;
        final notes = s.activeNotes;
        final folders = <String, int>{};
        final tags = <String>{};
        for (final n in notes) {
          if (n.folder.isNotEmpty) folders[n.folder] = (folders[n.folder] ?? 0) + 1;
          tags.addAll(n.tags);
        }
        final lib = [
          ('all', '✎', 'All notes', notes.length),
          ('private', '◔', 'Private', notes.where((n) => !n.isPublished).length),
          ('public', '◎', 'Published', notes.where((n) => n.isPublished).length),
          ('fav', '★', 'Favorites', notes.where((n) => n.fav).length),
          ('reminders', '◷', 'Reminders', notes.where((n) => n.nextReminder() != null).length),
        ];
        final w = MediaQuery.of(context).size.width;
        return Material(
          type: MaterialType.transparency,
          child: Container(
            width: w < 340 ? w - 36 : 304,
            height: double.infinity,
            foregroundDecoration: BoxDecoration(border: Border(right: BorderSide(color: c.ink, width: 2))),
            child: Desk(
              child: SafeArea(
                right: false,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
                  children: [
                    Row(children: [
                      const Expanded(child: Logo(size: 30)),
                      IconBox(
                        icon: NgIcons.close,
                        label: 'Close library menu',
                        iconSize: 18,
                        onTap: () => Navigator.pop(context),
                      ),
                    ]),
                    const SizedBox(height: 14),
                    for (final l in lib) ...[
                      WobBox(
                        variant: Wob.b,
                        constraints: const BoxConstraints(minHeight: 44),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        color: current == l.$1 ? c.chip : Colors.transparent,
                        borderColor: current == l.$1 ? c.ink : Colors.transparent,
                        onTap: () => onPick(l.$1),
                        selected: current == l.$1,
                        semanticLabel: '${l.$3}, ${l.$4}',
                        child: Row(children: [
                          SizedBox(
                            width: 20,
                            child: Text(l.$2, style: T.handAlways(size: 18, color: c.rust)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text(l.$3, style: T.sans(size: 15, weight: FontWeight.w500, color: c.ink))),
                          Text('${l.$4}', style: T.sans(size: 13, color: c.pencil)),
                        ]),
                      ),
                      const SizedBox(height: 6),
                    ],
                    if (folders.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      HandTitle('Folders', size: 20),
                      const SizedBox(height: 2),
                      for (final f in (folders.keys.toList()..sort()))
                        Tap(
                          onTap: () => onPick('folder:$f'),
                          label: 'Folder $f',
                          child: SizedBox(
                            height: 40,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              child: Row(children: [
                                NgIcon(NgIcons.folder, size: 18, color: c.ink),
                                const SizedBox(width: 10),
                                Expanded(child: Text(f, style: T.sans(size: 15, color: c.ink))),
                                Text('${folders[f]}', style: T.sans(size: 13, color: c.pencil)),
                              ]),
                            ),
                          ),
                        ),
                    ],
                    if (tags.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      HandTitle('Tags', size: 20),
                      const SizedBox(height: 4),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final t in (tags.toList()..sort()))
                          TagChip('#$t', onTap: () => onPick('tag:$t')),
                      ]),
                    ],
                    const SizedBox(height: 24),
                    Tap(
                      onTap: ref.read(settingsViewModelProvider.notifier).toggleDark,
                      label: 'Dark mode',
                      selected: dark,
                      child: SizedBox(
                        height: 44,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(children: [
                            Text('Dark mode', style: T.sans(size: 15, weight: FontWeight.w500, color: c.ink)),
                            const Spacer(),
                            NgSwitch(value: dark),
                          ]),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Tap(
                      onTap: onTrash,
                      label: 'Trash, ${s.trashedNotes.length} notes',
                      child: SizedBox(
                        height: 44,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(children: [
                            NgIcon(NgIcons.trash, size: 20, color: c.ink),
                            const SizedBox(width: 10),
                            Expanded(
                                child: Text('Trash', style: T.sans(size: 15, weight: FontWeight.w500, color: c.ink))),
                            Text('${s.trashedNotes.length}', style: T.sans(size: 13, color: c.pencil)),
                          ]),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
