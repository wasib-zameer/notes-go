import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/firebase/sync_status_provider.dart';
import '../../data/models/note.dart';
import 'notes_viewmodel.dart';

/// Home screen: the chosen filter and the notes it shows.
///
/// Filter: `all` / `private` / `public` / `fav` / `reminders` / `folder:<name>` / `tag:<name>`.
class NotesListState {
  final String filter;

  /// Notes not in Trash, most recently edited first.
  final List<Note> all;

  /// [all] after the filter (reminders: soonest first).
  final List<Note> list;
  final List<Note> pinned;
  final bool loaded;
  final int trashCount;

  const NotesListState({
    required this.filter,
    required this.all,
    required this.list,
    required this.pinned,
    required this.loaded,
    required this.trashCount,
  });

  String get title {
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

  /// Folder name → number of notes.
  Map<String, int> get folderCounts {
    final m = <String, int>{};
    for (final n in all) {
      if (n.folder.isNotEmpty) m[n.folder] = (m[n.folder] ?? 0) + 1;
    }
    return m;
  }

  /// Every tag in use (sorted).
  List<String> get tags => ({for (final n in all) ...n.tags}.toList()..sort());

  /// Library rows in the drawer: (filter, mark, label, count).
  List<(String, String, String, int)> get library => [
        ('all', '✎', 'All notes', all.length),
        ('private', '◔', 'Private', all.where((n) => !n.isPublished).length),
        ('public', '◎', 'Published', all.where((n) => n.isPublished).length),
        ('fav', '★', 'Favorites', all.where((n) => n.fav).length),
        ('reminders', '◷', 'Reminders', all.where((n) => n.nextReminder() != null).length),
      ];
}

class NotesListViewModel extends Notifier<NotesListState> {
  String _filter = 'all';

  @override
  NotesListState build() {
    final notes = ref.watch(notesViewModelProvider);
    // Reminder order and "already rang" depend on the clock: re-check on
    // every sync tick too (saving, connection changes), as before.
    ref.watch(syncStatusProvider);
    final all = notes.active;
    return NotesListState(
      filter: _filter,
      all: all,
      list: _apply(_filter, all),
      pinned: all.where((n) => n.pinned).toList(),
      loaded: notes.loaded,
      trashCount: notes.trashed.length,
    );
  }

  void setFilter(String f) {
    _filter = f;
    ref.invalidateSelf();
  }

  /// A fresh draft for the editor (not saved until something is written).
  Note newDraft({String title = ''}) => ref.read(notesViewModelProvider.notifier).draft(title: title);

  static List<Note> _apply(String filter, List<Note> all) {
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
}

/// Lives as long as the Home screen, so the filter starts at "All" each time.
final notesListViewModelProvider =
    NotifierProvider.autoDispose<NotesListViewModel, NotesListState>(NotesListViewModel.new);
