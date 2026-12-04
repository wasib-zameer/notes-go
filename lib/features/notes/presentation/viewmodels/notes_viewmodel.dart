import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/parse.dart';
import '../../../../core/utils/text.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../auth/data/models/profile.dart';
import '../../../auth/presentation/viewmodels/profile_viewmodel.dart';
import '../../../pro/pro_provider.dart';
import '../../../settings/presentation/viewmodels/settings_viewmodel.dart';
import '../../data/models/note.dart';
import '../../data/notes_repository.dart';

/// The signed-in user's notes as one immutable snapshot.
class NotesState {
  /// Every note, trashed ones included, most recently edited first.
  final List<Note> all;

  /// false until the first read from the database (or its cache) arrives.
  final bool loaded;

  const NotesState({this.all = const [], this.loaded = false});

  List<Note> get active => all.where((n) => !n.isTrashed).toList();

  List<Note> get trashed =>
      all.where((n) => n.isTrashed).toList()..sort((a, b) => b.trashedAt.compareTo(a.trashedAt));

  List<Note> get published =>
      active.where((n) => n.isPublished).toList()..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));

  Note? byId(String id) {
    for (final n in all) {
      if (n.id == id) return n;
    }
    return null;
  }

  /// Folder names in use (sorted).
  List<String> get folders => <String>{
        for (final n in active)
          if (n.folder.isNotEmpty) n.folder
      }.toList()
        ..sort();
}

/// Holds the signed-in user's notes and every change to them.
///
/// Writes are optimistic: the change shows on screen at once, then goes to
/// [NotesRepository] (phone cache first, server when online). Shared by Home,
/// Editor, Trash, Search, Published, Settings and the reminders.
class NotesViewModel extends Notifier<NotesState> {
  NotesRepository get _repo => ref.read(notesRepositoryProvider);
  String? _uid;
  bool _purged = false;

  @override
  NotesState build() {
    final uid = ref.watch(authStateProvider.select((a) => a.value?.uid));
    _uid = uid;
    _purged = false;
    if (uid == null) return const NotesState();
    final StreamSubscription<List<Note>> sub = ref.watch(notesRepositoryProvider).watch(uid).listen((notes) {
      state = NotesState(all: notes, loaded: true);
      if (!_purged) {
        _purged = true;
        _repo.purgeOldTrash(uid, notes);
      }
    }, onError: (Object _) {
      state = NotesState(all: state.all, loaded: true);
    });
    ref.onDispose(sub.cancel);
    return const NotesState();
  }

  /// Signed-in profile; null while loading or before a @username is picked.
  Profile? get _profile {
    final p = ref.read(profileViewModelProvider);
    return p.isLoading ? null : p.value;
  }

  void _put(Note n) {
    final list = [...state.all];
    final i = list.indexWhere((x) => x.id == n.id);
    if (i >= 0) {
      list[i] = n;
    } else {
      list.insert(0, n);
    }
    state = NotesState(all: list, loaded: state.loaded);
  }

  // ─────────────────────────── create & save ───────────────────────────

  /// A fresh, unsaved note with the default (or next) paper colour.
  Note draft({String title = ''}) {
    final uid = _uid ?? '';
    final id = uid.isEmpty ? DateTime.now().microsecondsSinceEpoch.toString() : _repo.newId(uid);
    final now = DateTime.now().millisecondsSinceEpoch;
    final settings = ref.read(settingsViewModelProvider);
    final pro = ref.read(proProvider);
    // Default paper from Themes & style (Pro papers only while Pro).
    var color = Ng.hex(Ng.paperColor(settings.nextColor));
    if (settings.defaultPaper.isNotEmpty) {
      final c = parseHex(settings.defaultPaper);
      if (!Ng.isProPaper(c) || pro) color = Ng.hex(c);
    }
    final pat = settings.defaultPattern;
    final pattern = (pat == 'graph' || pat == 'dotted') && !pro ? 'ruled' : (pat.isEmpty ? 'ruled' : pat);
    return Note(id: id, title: title, color: color, pattern: pattern, createdAt: now, updatedAt: now);
  }

  /// Saves [n] (and its public copy when published). Returns the saved note
  /// ([touch] stamps a new updatedAt).
  Note save(Note n, {bool touch = true, bool isNew = false}) {
    final uid = _uid;
    if (uid == null) return n;
    if (touch) n = n.copyWith(updatedAt: DateTime.now().millisecondsSinceEpoch);
    final nextColor = isNew ? ref.read(settingsViewModelProvider.notifier).advanceNextColor() : null;
    _put(n);
    _repo.save(uid, n, author: _profile, nextColor: nextColor);
    return n;
  }

  // ─────────────────────────── trash ───────────────────────────

  /// Moves [n] to Trash (unpublishing it first) for [NotesRepository.trashDays] days.
  void trash(Note n) {
    if (n.isPublished) n = unpublish(n);
    save(n.copyWith(trashedAt: DateTime.now().millisecondsSinceEpoch, pinned: false), touch: false);
  }

  void restore(Note n) => save(n.copyWith(trashedAt: 0), touch: false);

  void deleteForever(Note n) {
    final uid = _uid;
    if (uid == null) return;
    state = NotesState(all: state.all.where((x) => x.id != n.id).toList(), loaded: state.loaded);
    _repo.delete(uid, n.id);
  }

  void emptyTrash() {
    final uid = _uid;
    final ids = state.trashed.map((n) => n.id).toList();
    if (uid == null || ids.isEmpty) return;
    state = NotesState(all: state.all.where((x) => !x.isTrashed).toList(), loaded: state.loaded);
    _repo.deleteAll(uid, ids);
  }

  // ───────────── publishing (moves to the publishing feature in Phase 6) ─────────────

  String _uniqueSlug(Note n) {
    final base = slugify(n.displayTitle);
    final taken = state.all.where((x) => x.id != n.id && x.slug.isNotEmpty).map((x) => x.slug).toSet();
    var s = base;
    var i = 2;
    while (taken.contains(s)) {
      s = '$base-${i++}';
    }
    return s;
  }

  /// Publishes [n] as public or unlisted, optionally behind a password.
  Note publish(Note n, NoteVis vis, {String? password}) {
    if (_profile == null || vis == NoteVis.private) return n;
    if (n.slug.isEmpty) n = n.copyWith(slug: _uniqueSlug(n));
    if (!n.isPublished || n.publishedAt == 0) n = n.copyWith(publishedAt: DateTime.now().millisecondsSinceEpoch);
    final locked = password != null && password.isNotEmpty;
    n = n.copyWith(visibility: vis, locked: locked, lockKey: locked ? lockKeyFor(n.slug, password) : '');
    return save(n, touch: false);
  }

  /// Re-publishes a note exactly as it was (used by Undo).
  void restorePublished(Note snapshot) => save(snapshot, touch: false);

  void setVisibility(Note n, NoteVis vis) {
    if (!n.isPublished || vis == NoteVis.private) return;
    save(n.copyWith(visibility: vis), touch: false);
  }

  /// Makes [n] private again and turns its link off. Returns the private note.
  Note unpublish(Note n) {
    final slug = n.slug;
    n = n.copyWith(visibility: NoteVis.private, locked: false, lockKey: '', publishedAt: 0);
    final uid = _uid;
    if (uid == null) return n;
    _put(n);
    _repo.saveUnpublished(uid, n, username: _profile?.username ?? '', slug: slug);
    return n;
  }
}

final notesViewModelProvider = NotifierProvider<NotesViewModel, NotesState>(NotesViewModel.new);
