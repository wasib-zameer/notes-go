import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/firebase/auth_service.dart';
import '../../../core/services/firebase/database_service.dart';
import '../../../core/utils/parse.dart';
import '../../publishing/data/models/page_look.dart';
import 'models/profile.dart';

/// The writer's profile and @username:
///   users/{uid}/profile     {name, username, bio, since, look}
///   usernames/{username}    uid
///   profiles/{username}     {name, bio, since, uid, look, notes/…}   (public)
class ProfileRepository {
  ProfileRepository(this._db, this._auth);

  final DatabaseService _db;
  final AuthService _auth;

  /// Live profile for [uid]; null while the user has not picked a username.
  Stream<Profile?> watch(String uid) => _db
      .ref('users/$uid/profile')
      .onValue
      .map((e) => e.snapshot.exists ? Profile.fromMap(uid, asMap(e.snapshot.value)) : null);

  /// null = couldn't check (offline), true = free (or already mine), false = taken.
  Future<bool?> isUsernameFree(String uid, String username) async {
    try {
      final s = await _db.ref('usernames/$username').get();
      return !s.exists || s.value == uid;
    } catch (_) {
      return null;
    }
  }

  /// Claims usernames/{username} for [uid] in a transaction.
  /// false = someone else has it.
  Future<bool> claimUsername(String uid, String username) async {
    final tx = await _db.ref('usernames/$username').runTransaction((Object? cur) {
      if (cur == null || cur == uid) return Transaction.success(uid);
      return Transaction.abort();
    });
    return tx.committed;
  }

  /// Writes the public profile, the private profile and the first settings.
  Future<void> create(Profile p, {required Map<String, Object?> settings}) async {
    await _db.ref('profiles/${p.username}').update({'name': p.name, 'bio': '', 'since': p.since, 'uid': p.uid});
    await _db.ref('users/${p.uid}/profile').set(p.toMap());
    await _db.ref('users/${p.uid}/settings').update(settings);
  }

  /// Saves name + bio, also on the public profile and on every published
  /// note ([publishedSlugs]) so the author name stays in step.
  void saveNameAndBio(Profile p, {required Iterable<String> publishedSlugs}) {
    final up = <String, Object?>{
      'users/${p.uid}/profile/name': p.name,
      'users/${p.uid}/profile/bio': p.bio,
      'profiles/${p.username}/name': p.name,
      'profiles/${p.username}/bio': p.bio,
    };
    for (final slug in publishedSlugs) {
      up['publicNotes/${p.username}/$slug/authorName'] = p.name;
    }
    _db.track(_db.update(up));
  }

  /// Public page look (Pro), on both the private and the public profile.
  void saveLook(Profile p, PageLook look) {
    _db.track(_db.update({
      'users/${p.uid}/profile/look': look.toMap(),
      'profiles/${p.username}/look': look.toMap(),
    }));
  }

  /// Deletes all data in one multi-path update, then the Firebase account
  /// (re-authenticating if needed), then signs out.
  /// Returns an error message, or null when done.
  Future<String?> deleteAccount({required String username, required Iterable<String> noteSlugs}) async {
    final u = _auth.currentUser;
    if (u == null) return 'Not signed in';
    try {
      final up = <String, Object?>{};
      final un = username;
      if (un.isNotEmpty) {
        for (final slug in noteSlugs) {
          up['publicNotes/$un/$slug'] = null;
          up['lockedNotes/$un/$slug'] = null;
        }
        up['profiles/$un'] = null;
        up['views/$un'] = null;
        up['usernames/$un'] = null;
      }
      up['users/${u.uid}'] = null;
      await _db.update(up);
      await _auth.deleteUser(u);
      await _auth.signOut();
      return null;
    } catch (e) {
      return 'Could not delete the account: $e';
    }
  }
}

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.watch(databaseServiceProvider), ref.watch(authServiceProvider)),
);
