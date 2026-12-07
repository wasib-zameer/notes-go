import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/firebase/database_service.dart';
import '../../../core/utils/parse.dart';
import 'models/note.dart';

/// The signed-in user's notes in the Realtime Database:
///   users/{uid}/notes/{noteId}     Note
///
/// Every write goes through [DatabaseService.track]: it lands in the phone's
/// offline cache right away, is counted as pending, and syncs when online.
///
/// [save] takes [extra] paths written in the same multi-path update — e.g.
/// the public copy of a published note (PublishingRepository), so the note
/// and its public copy always change together.
class NotesRepository {
  NotesRepository(this._db);

  final DatabaseService _db;

  /// Trashed notes are deleted for good after this many days.
  static const trashDays = 30;

  static String _notes(String uid) => 'users/$uid/notes';
  static String _note(String uid, String id) => 'users/$uid/notes/$id';

  /// Live notes for [uid], most recently edited first.
  Stream<List<Note>> watch(String uid) => _db.ref(_notes(uid)).onValue.map((e) {
        final m = asMap(e.snapshot.value);
        return m.entries.map((x) => Note.fromMap(x.key, asMap(x.value))).toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      });

  /// A new note id, made on the phone (works offline).
  String newId(String uid) => _db.newKey(_notes(uid)) ?? DateTime.now().microsecondsSinceEpoch.toString();

  /// Saves [n], plus [extra] paths in the same update.
  /// [nextColor] also stores the next paper colour for a brand-new note.
  void save(String uid, Note n, {Map<String, Object?> extra = const {}, int? nextColor}) {
    final up = <String, Object?>{...extra, _note(uid, n.id): n.toMap()};
    if (nextColor != null) up['users/$uid/settings/nextColor'] = nextColor;
    _db.track(_db.update(up));
  }

  void delete(String uid, String id) => _db.track(_db.ref(_note(uid, id)).remove());

  /// Deletes several notes in one update.
  void deleteAll(String uid, Iterable<String> ids) {
    final up = <String, Object?>{for (final id in ids) _note(uid, id): null};
    if (up.isEmpty) return;
    _db.track(_db.update(up));
  }

  /// Deletes notes that have been in Trash for more than [trashDays] days.
  void purgeOldTrash(String uid, List<Note> notes) {
    final cutoff = DateTime.now().subtract(const Duration(days: trashDays)).millisecondsSinceEpoch;
    deleteAll(uid, notes.where((n) => n.isTrashed && n.trashedAt < cutoff).map((n) => n.id));
  }
}

final notesRepositoryProvider = Provider<NotesRepository>((ref) => NotesRepository(ref.watch(databaseServiceProvider)));
