import 'package:firebase_database/firebase_database.dart' show ServerValue;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/firebase/database_service.dart';
import '../../../core/services/storage/preferences.dart';
import '../../../core/utils/parse.dart';
import '../../../core/utils/text.dart';
import '../../auth/data/models/profile.dart';
import '../../notes/data/models/note.dart';
import 'models/public_note.dart';
import 'models/public_profile.dart';

/// Published notes in the Realtime Database:
///   publicNotes/{username}/{slug}                      published copy (readable one-by-one, not listable)
///   profiles/{username}/notes/{slug}                   summary on the author page (Public only)
///   lockedNotes/{username}/{slug}/{sha256(password)}   {content}  (password notes)
///   views/{username}/{slug}                            read count (shown to Pro)
///
/// The writer's own note (users/{uid}/notes/{id}) carries visibility, slug,
/// lock key and publish date; its public copy is written in the same
/// multi-path update as the note itself (see NotesViewModel.save), so the
/// two never drift apart — offline too.
class PublishingRepository {
  PublishingRepository(this._db, this._prefs);

  final DatabaseService _db;
  final SharedPreferences? _prefs;

  // ─────────────────────────── writing (owner) ───────────────────────────

  /// Paths that refresh the public copy of published note [n] by [author].
  Map<String, Object?> publicCopy(String uid, Note n, Profile author) {
    final u = author.username;
    return {
      'publicNotes/$u/${n.slug}': {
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

  /// Paths that take [username]/[slug] offline (its link stops working).
  Map<String, Object?> removePublicCopy(String username, String slug) {
    if (slug.isEmpty || username.isEmpty) return const {};
    return {
      'publicNotes/$username/$slug': null,
      'profiles/$username/notes/$slug': null,
      'lockedNotes/$username/$slug': null,
    };
  }

  /// [n] published as [vis] under [slug], behind [password] when one is given.
  /// Keeps the first publish date when it is already published.
  static Note published(Note n, NoteVis vis, {required String slug, String? password}) {
    if (n.slug.isEmpty) n = n.copyWith(slug: slug);
    if (!n.isPublished || n.publishedAt == 0) n = n.copyWith(publishedAt: DateTime.now().millisecondsSinceEpoch);
    final locked = password != null && password.isNotEmpty;
    return n.copyWith(visibility: vis, locked: locked, lockKey: locked ? lockKeyFor(n.slug, password) : '');
  }

  /// [n] made private again (no link, no password, no publish date).
  static Note unpublished(Note n) =>
      n.copyWith(visibility: NoteVis.private, locked: false, lockKey: '', publishedAt: 0);

  /// A slug from [n]'s title that none of [taken] uses ("title", "title-2", …).
  static String uniqueSlug(Note n, Set<String> taken) {
    final base = slugify(n.displayTitle);
    var s = base;
    var i = 2;
    while (taken.contains(s)) {
      s = '$base-${i++}';
    }
    return s;
  }

  // ─────────────────────────── reading (anyone) ───────────────────────────

  Future<PublicNote?> fetchNote(String username, String slug) async {
    final s = await _db.ref('publicNotes/$username/$slug').get();
    if (!s.exists) return null;
    return PublicNote.fromMap(username, slug, asMap(s.value));
  }

  /// Returns the content when the password is right, otherwise null.
  Future<String?> unlock(String username, String slug, String password) async {
    final key = lockKeyFor(slug, password);
    final s = await _db.ref('lockedNotes/$username/$slug/$key').get();
    if (!s.exists) return null;
    return asStr(asMap(s.value)['content']);
  }

  Future<PublicProfile?> fetchProfile(String username) async {
    final s = await _db.ref('profiles/$username').get();
    if (!s.exists) return null;
    return PublicProfile.fromMap(username, asMap(s.value));
  }

  // ─────────────────────────── views (Pro) ───────────────────────────

  /// Live view counts for [username]'s public notes: slug → views.
  Stream<Map<String, int>> watchViewCounts(String username) {
    if (username.isEmpty) return const Stream.empty();
    return _db.ref('views/$username').onValue.map((e) {
      final m = asMap(e.snapshot.value);
      return m.map((k, v) => MapEntry(k, asInt(v)));
    });
  }

  /// Counts one read of a public note — once per phone/browser, never the
  /// author's own ([me] is the reader's username, empty when signed out).
  Future<void> recordView(String author, String slug, {required String me}) async {
    if (author == me) return;
    try {
      final p = _prefs ?? await SharedPreferences.getInstance();
      final key = 'ng.viewed.$author/$slug';
      if (p.getBool(key) ?? false) return;
      await _db.ref('views/$author/$slug').set(ServerValue.increment(1));
      await p.setBool(key, true);
    } catch (e) {
      debugPrint('NotesGo: view not counted: $e');
    }
  }
}

final publishingRepositoryProvider = Provider<PublishingRepository>(
  (ref) => PublishingRepository(ref.watch(databaseServiceProvider), ref.watch(sharedPreferencesProvider)),
);
