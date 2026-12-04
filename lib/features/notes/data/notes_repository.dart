import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/firebase/database_service.dart';
import '../../../core/utils/parse.dart';
import '../../../core/utils/text.dart';
import '../../auth/data/models/profile.dart';
import 'models/note.dart';

/// The signed-in user's notes in the Realtime Database:
///   users/{uid}/notes/{noteId}     Note
///
/// Every write goes through [DatabaseService.track]: it lands in the phone's
/// offline cache right away, is counted as pending, and syncs when online.
///
/// Saving a published note also refreshes its public copy (publicNotes/,
/// profiles/{username}/notes/, lockedNotes/) in the same multi-path update.
/// Those paths move to PublishingRepository in Phase 6.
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

  /// Saves [n] (plus its public copy when published and [author] is known).
  /// [nextColor] also stores the next paper colour for a brand-new note.
  void save(String uid, Note n, {Profile? author, int? nextColor}) {
    final up = <String, Object?>{_note(uid, n.id): n.toMap()};
    if (n.isPublished && n.slug.isNotEmpty && author != null) up.addAll(_publicPaths(uid, n, author));
    if (nextColor != null) up['users/$uid/settings/nextColor'] = nextColor;
    _db.track(_db.update(up));
  }

  /// Writes [n] (already made private) and removes its public copy under
  /// [username] / [slug].
  void saveUnpublished(String uid, Note n, {required String username, required String slug}) {
    final up = <String, Object?>{};
    if (slug.isNotEmpty && username.isNotEmpty) {
      up['publicNotes/$username/$slug'] = null;
      up['profiles/$username/notes/$slug'] = null;
      up['lockedNotes/$username/$slug'] = null;
    }
    up[_note(uid, n.id)] = n.toMap();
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

  Map<String, Object?> _publicPaths(String uid, Note n, Profile author) {
    final u = author.username;
    final base = 'publicNotes/$u/${n.slug}';
    return {
      base: {
        'uid': uid,
        'noteId': n.id,
        'title': n.displayTitle,
        'content': n.locked ? '' : n.content,
        'authorName': author.name,
        'folder': n.folder,
        'tags': n.tags,
        'color': n.color,
        'locked': n.locked,
        'visibility': n.visibility.name,
        'publishedAt': n.publishedAt,
        'updatedAt': n.updatedAt,
      },
      'profiles/$u/notes/${n.slug}': n.visibility == NoteVis.public
          ? {
              'title': n.displayTitle,
              'excerpt': n.locked ? '' : plainSnippet(n.content, 180),
              'folder': n.folder,
              'color': n.color,
              'publishedAt': n.publishedAt,
              'readMins': readMinutes(n.content),
              'locked': n.locked,
            }
          : null,
      'lockedNotes/$u/${n.slug}': n.locked && n.lockKey.isNotEmpty
          ? {
              n.lockKey: {'content': n.content},
            }
          : null,
    };
  }
}

final notesRepositoryProvider = Provider<NotesRepository>((ref) => NotesRepository(ref.watch(databaseServiceProvider)));
