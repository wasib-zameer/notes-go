import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The Realtime Database: offline persistence, keepSynced, references and
/// multi-path updates. Each feature repository owns its paths.
///
/// Layout:
///   users/{uid}/profile            {name, username, bio, since}       (ProfileRepository)
///   users/{uid}/settings           {dark, grain, handTitles, …}       (SettingsRepository)
///   users/{uid}/notes/{noteId}     Note                               (NotesRepository)
///   users/{uid}/recent             [search, …]                        (SearchRepository)
///   users/{uid}/pro                {active, product, checkedAt}       (EntitlementRepository)
///   usernames/{username}           uid                                (ProfileRepository)
///   profiles/{username}            {name, bio, since, uid, look, notes/{slug}: summary}   (public)
///   publicNotes/{username}/{slug}  published copy                     (PublishingRepository)
///   lockedNotes/{username}/{slug}/{sha256(password)}  {content}       (PublishingRepository)
///   views/{username}/{slug}        read count                         (PublishingRepository)
class DatabaseService {
  DatabaseService._();
  static final DatabaseService I = DatabaseService._();

  FirebaseDatabase get db => FirebaseDatabase.instance;

  DatabaseReference get root => db.ref();

  DatabaseReference ref(String path) => db.ref(path);

  /// Phones only: notes are written to the phone first and synced when
  /// online. Call once, right after Firebase.initializeApp.
  void enablePersistence() {
    if (kIsWeb) return;
    db.setPersistenceEnabled(true);
    db.setPersistenceCacheSizeBytes(50 * 1024 * 1024);
  }

  /// Keeps [path] cached on the phone even when nothing listens to it.
  void keepSynced(String path, bool on) {
    if (kIsWeb) return;
    try {
      ref(path).keepSynced(on).catchError((Object _) {});
    } catch (_) {}
  }

  /// true while the phone is connected to the database.
  Stream<bool> connected() => ref('.info/connected').onValue.map((e) => e.snapshot.value == true);

  /// Writes several paths at once (null removes a path).
  Future<void> update(Map<String, Object?> paths) => root.update(paths);

  /// Writes still on their way to the server — the header's
  /// "Saving…" / "Offline · 2" count.
  final ValueNotifier<int> pending = ValueNotifier<int>(0);

  /// Counts [write] in [pending] until it completes. [onError] is told when
  /// it fails (the write stays queued offline, so nothing is thrown).
  void track(Future<void> write, {void Function(Object e)? onError}) {
    pending.value++;
    write.then((_) {}, onError: (Object e) {
      onError?.call(e);
      debugPrint('NotesGo write failed: $e');
    }).whenComplete(() {
      pending.value = pending.value > 0 ? pending.value - 1 : 0;
    });
  }

  /// A new push key under [path], made locally (works offline).
  String? newKey(String path) => ref(path).push().key;

  /// Drops and re-opens the connection so queued writes go out now.
  void syncNow() {
    try {
      db.goOffline().then((_) => db.goOnline()).catchError((Object _) {});
    } catch (_) {}
  }
}

final databaseServiceProvider = Provider<DatabaseService>((ref) => DatabaseService.I);
