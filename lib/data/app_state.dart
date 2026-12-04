import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/app_config.dart';
import '../core/services/firebase/database_service.dart';
import '../core/utils/text.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/data/models/profile.dart';
import '../features/auth/presentation/viewmodels/profile_viewmodel.dart';
import 'app_container.dart';
import 'models.dart';

/// What is left of the old app-wide state while the refactor runs:
/// Pro (Phase 7) and public reading, view counts and links (Phase 6).
///
/// Realtime Database layout:
///   users/{uid}/profile            {name, username, bio, since}
///   users/{uid}/settings           {dark, grain, handTitles, keepOffline, gridView, largeLayout, nextColor}
///   users/{uid}/notes/{noteId}     Note                       (NotesRepository)
///   users/{uid}/recent             [search, …]                (SearchRepository)
///   usernames/{username}           uid
///   profiles/{username}            {name, bio, since, uid, notes/{slug}: summary}   (public)
///   publicNotes/{username}/{slug}  published copy (readable one-by-one, not listable)
///   lockedNotes/{username}/{slug}/{sha256(password)}  {content}  (password notes)
class AppState extends ChangeNotifier {
  AppState._();
  static final AppState I = AppState._();

  DatabaseService get _db => DatabaseService.I;
  DatabaseReference get _root => _db.root;

  /// Sign-in and profile now live in Riverpod (authStateProvider,
  /// profileViewModelProvider); read through the bridge until publishing
  /// and Pro move over (Phases 6–7).
  User? get user => appContainer.read(authStateProvider).value;

  /// null while signed out, while loading, or before a @username is picked.
  Profile? get profile {
    final p = appContainer.read(profileViewModelProvider);
    return p.isLoading ? null : p.value;
  }

  /// Connected to the database (Pro checks never revoke while offline).
  bool connected = true;

  /// NotesGo Pro, as confirmed by Google Play on this phone.
  bool proStore = false;
  String proProduct = '';

  /// Debug builds only: pretend to be Pro to test the features.
  bool proDebug = false;

  bool get pro => proStore || proGranted || (kDebugMode && proDebug);

  /// Pro given for free to the accounts listed in [kProGrantEmails].
  bool get proGranted => kProGrantEmails.contains((user?.email ?? '').trim().toLowerCase());

  SharedPreferences? _prefs;
  ProviderSubscription<AsyncValue<User?>>? _authSub;
  ProviderSubscription<AsyncValue<Profile?>>? _profileSub;
  StreamSubscription<bool>? _connSub;

  String get uid => user?.uid ?? '';
  String get username => profile?.username ?? '';

  // ─────────────────────────── lifecycle ───────────────────────────

  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final p = _prefs!;
      proStore = p.getBool('ng.pro') ?? false;
      proProduct = p.getString('ng.proProduct') ?? '';
      proDebug = p.getBool('ng.proDebug') ?? false;
    } catch (_) {}
    _connSub = _db.connected().listen((c) {
      connected = c;
      notifyListeners();
    });
    _authSub = appContainer.listen<AsyncValue<User?>>(authStateProvider, (_, next) {
      if (next.hasValue) _onUser(next.value);
    }, fireImmediately: true);
    // Old screens still read the profile through AppState.
    _profileSub = appContainer.listen<AsyncValue<Profile?>>(profileViewModelProvider, (_, _) => notifyListeners());
  }

  void setPro(bool active, {String product = ''}) {
    if (proStore == active && (!active || product == proProduct)) return;
    proStore = active;
    proProduct = active ? product : '';
    _prefs?.setBool('ng.pro', active);
    _prefs?.setString('ng.proProduct', proProduct);
    notifyListeners();
    _writePro();
    // Pro ended: public pages go back to the free look.
    final p = profile;
    if (!active && p != null && !p.look.isDefault) {
      appContainer.read(profileViewModelProvider.notifier).updateLook(PageLook());
    }
  }

  void _writePro() {
    if (user == null) return;
    _track(_root.child('users/$uid/pro').set({
      'active': proStore,
      'product': proProduct,
      'checkedAt': DateTime.now().millisecondsSinceEpoch,
    }));
  }

  void setProDebug(bool on) {
    proDebug = on;
    _prefs?.setBool('ng.proDebug', on);
    notifyListeners();
  }

  // ─────────────────────────── views (Pro) ───────────────────────────

  /// Live view counts for your public notes: slug → views.
  Stream<Map<String, int>> viewCounts() {
    final u = username;
    if (u.isEmpty) return const Stream.empty();
    return _root.child('views/$u').onValue.map((e) {
      final m = asMap(e.snapshot.value);
      return m.map((k, v) => MapEntry(k, asInt(v)));
    });
  }

  /// Counts one read of a public note — once per phone/browser, never the author's own.
  Future<void> recordView(String author, String slug) async {
    if (author == username) return;
    try {
      final p = _prefs ?? await SharedPreferences.getInstance();
      final key = 'ng.viewed.$author/$slug';
      if (p.getBool(key) ?? false) return;
      await _root.child('views/$author/$slug').set(ServerValue.increment(1));
      await p.setBool(key, true);
    } catch (e) {
      debugPrint('NotesGo: view not counted: $e');
    }
  }

  void _onUser(User? u) {
    notifyListeners();
    if (u == null) return;
    if (proStore) _writePro();
  }

  @override
  void dispose() {
    _authSub?.close();
    _profileSub?.close();
    _connSub?.cancel();
    super.dispose();
  }

  void _track(Future<void> f) => _db.track(f);

  // ─────────────────────────── public reading ───────────────────────────

  Future<PublicNote?> fetchPublicNote(String username, String slug) async {
    final s = await _root.child('publicNotes/$username/$slug').get();
    if (!s.exists) return null;
    return PublicNote.fromMap(username, slug, asMap(s.value));
  }

  /// Returns the content when the password is right, otherwise null.
  Future<String?> unlockNote(String username, String slug, String password) async {
    final key = lockKeyFor(slug, password);
    final s = await _root.child('lockedNotes/$username/$slug/$key').get();
    if (!s.exists) return null;
    return asStr(asMap(s.value)['content']);
  }

  Future<PublicProfile?> fetchProfile(String username) async {
    final s = await _root.child('profiles/$username').get();
    if (!s.exists) return null;
    final m = asMap(s.value);
    final list = asMap(m['notes'])
        .entries
        .map((e) => NoteSummary.fromMap(e.key, asMap(e.value)))
        .toList()
      ..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    return PublicProfile(
      username: username,
      name: asStr(m['name']),
      bio: asStr(m['bio']),
      since: asInt(m['since']),
      notes: list,
      look: PageLook.fromMap(asMap(m['look'])),
    );
  }

  // ─────────────────────────── links ───────────────────────────

  static String get publicHost {
    if (kPublicDomain.isNotEmpty) return kPublicDomain;
    try {
      return '${Firebase.app().options.projectId}.web.app';
    } catch (_) {
      return 'notesgo.web.app';
    }
  }

  static String profileLink(String username) => '$publicHost/@$username';
  static String noteLink(String username, String slug) => '$publicHost/@$username/$slug';
  static String https(String link) => 'https://$link';
}
