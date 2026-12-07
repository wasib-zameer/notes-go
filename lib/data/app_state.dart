import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/app_config.dart';
import '../core/services/firebase/database_service.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/data/models/profile.dart';
import '../features/auth/presentation/viewmodels/profile_viewmodel.dart';
import '../features/publishing/data/models/page_look.dart';
import 'app_container.dart';

/// What is left of the old app-wide state while the refactor runs:
/// Pro (Phase 7).
///
/// Realtime Database layout:
///   users/{uid}/profile            {name, username, bio, since}       (ProfileRepository)
///   users/{uid}/settings           {dark, grain, handTitles, …}       (SettingsRepository)
///   users/{uid}/notes/{noteId}     Note                               (NotesRepository)
///   users/{uid}/recent             [search, …]                        (SearchRepository)
///   users/{uid}/pro                {active, product, checkedAt}       (here, until Phase 7)
///   usernames/{username}           uid                                (ProfileRepository)
///   profiles/{username}            {name, bio, since, uid, look, notes/{slug}: summary}   (public)
///   publicNotes/{username}/{slug}  published copy                     (PublishingRepository)
///   lockedNotes/{username}/{slug}/{sha256(password)}  {content}       (PublishingRepository)
///   views/{username}/{slug}        read count                         (PublishingRepository)
class AppState extends ChangeNotifier {
  AppState._();
  static final AppState I = AppState._();

  DatabaseService get _db => DatabaseService.I;
  DatabaseReference get _root => _db.root;

  /// Sign-in and profile now live in Riverpod (authStateProvider,
  /// profileViewModelProvider); read through the bridge until Pro moves
  /// over (Phase 7).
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
    // AppState listeners (ads, Pro screen) still hear about profile changes.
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
      appContainer.read(profileViewModelProvider.notifier).updateLook(const PageLook());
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
}
