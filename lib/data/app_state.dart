import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/app_config.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/text.dart';
import 'models.dart';

/// Single source of truth for the signed-in user's data.
///
/// Realtime Database layout:
///   users/{uid}/profile            {name, username, bio, since}
///   users/{uid}/settings           {dark, grain, handTitles, keepOffline, gridView, largeLayout, nextColor}
///   users/{uid}/notes/{noteId}     Note
///   users/{uid}/recent             [search, …]
///   usernames/{username}           uid
///   profiles/{username}            {name, bio, since, uid, notes/{slug}: summary}   (public)
///   publicNotes/{username}/{slug}  published copy (readable one-by-one, not listable)
///   lockedNotes/{username}/{slug}/{sha256(password)}  {content}  (password notes)
class AppState extends ChangeNotifier {
  AppState._();
  static final AppState I = AppState._();

  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseDatabase get _db => FirebaseDatabase.instance;
  DatabaseReference get _root => _db.ref();

  User? user;
  bool authReady = false;
  Profile? profile;
  bool profileLoaded = false;
  AppSettings settings = AppSettings();
  List<Note> notes = [];
  bool notesLoaded = false;
  bool connected = true;
  int pending = 0;
  List<String> recentSearches = [];
  String? lastError;

  /// Has this device seen the onboarding pages?
  bool onboarded = true;

  /// NotesGo Pro, as confirmed by Google Play on this phone.
  bool proStore = false;
  String proProduct = '';

  /// Debug builds only: pretend to be Pro to test the features.
  bool proDebug = false;

  bool get pro => proStore || proGranted || (kDebugMode && proDebug);

  /// Pro given for free to the accounts listed in [kProGrantEmails].
  bool get proGranted => kProGrantEmails.contains((user?.email ?? '').trim().toLowerCase());

  /// Light and dark are free; the kraft, sage and blush desks are Pro.
  bool get darkOn => settings.dark;

  /// The desk palette actually in use (Pro themes fall back to Paper).
  NgPalette get palette {
    if (settings.dark) return NgPalette.dark;
    final d = settings.desk;
    if (d == 'paper' || !pro) return NgPalette.light;
    return NgPalette.forDesk(d);
  }

  /// Title font in use (Serif is Pro).
  String get titleFont {
    final f = settings.titleFont;
    if (f == 'serif' && !pro) return 'hand';
    return f == 'sans' || f == 'serif' ? f : 'hand';
  }

  /// Note card style in use (Bold is Pro).
  String get cardStyle {
    final c = settings.cardStyle;
    if (c == 'bold' && !pro) return 'scrapbook';
    return c == 'tidy' || c == 'bold' ? c : 'scrapbook';
  }

  SharedPreferences? _prefs;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<DatabaseEvent>? _connSub;
  final List<StreamSubscription<DatabaseEvent>> _userSubs = [];
  bool _purged = false;

  String get uid => user?.uid ?? '';
  String get username => profile?.username ?? '';

  // ─────────────────────────── lifecycle ───────────────────────────

  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final p = _prefs!;
      settings = AppSettings(
        dark: p.getBool('ng.dark') ?? false,
        grain: p.getBool('ng.grain') ?? true,
        handTitles: p.getBool('ng.hand') ?? true,
        keepOffline: p.getBool('ng.offline') ?? true,
        gridView: p.getBool('ng.grid') ?? true,
        largeLayout: p.getBool('ng.large') ?? false,
        desk: p.getString('ng.desk') ?? 'paper',
        titleFont: p.getString('ng.font') ?? ((p.getBool('ng.hand') ?? true) ? 'hand' : 'sans'),
        cardStyle: p.getString('ng.card') ?? 'scrapbook',
      );
      onboarded = p.getBool('ng.onboarded') ?? false;
      proStore = p.getBool('ng.pro') ?? false;
      proProduct = p.getString('ng.proProduct') ?? '';
      proDebug = p.getBool('ng.proDebug') ?? false;
    } catch (_) {}
    _connSub = _db.ref('.info/connected').onValue.listen((e) {
      connected = e.snapshot.value == true;
      notifyListeners();
    });
    _authSub = _auth.authStateChanges().listen(_onUser);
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
    if (!active && p != null && !p.look.isDefault) updateLook(PageLook());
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

  // ─────────────────────────── public page look (Pro) ───────────────────────────

  void updateLook(PageLook look) {
    final p = profile;
    if (p == null) return;
    p.look = look;
    notifyListeners();
    _track(_root.update({
      'users/$uid/profile/look': look.toMap(),
      'profiles/${p.username}/look': look.toMap(),
    }));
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

  void finishOnboarding() {
    onboarded = true;
    _prefs?.setBool('ng.onboarded', true);
    notifyListeners();
  }

  void _onUser(User? u) {
    for (final s in _userSubs) {
      s.cancel();
    }
    _userSubs.clear();
    user = u;
    authReady = true;
    profile = null;
    profileLoaded = false;
    notes = [];
    notesLoaded = false;
    recentSearches = [];
    _purged = false;
    notifyListeners();
    if (u == null) return;

    final me = _root.child('users/${u.uid}');
    _userSubs.add(me.child('profile').onValue.listen((e) {
      profile = e.snapshot.exists ? Profile.fromMap(u.uid, asMap(e.snapshot.value)) : null;
      profileLoaded = true;
      notifyListeners();
    }, onError: (Object e) {
      profileLoaded = true;
      lastError = '$e';
      notifyListeners();
    }));
    _userSubs.add(me.child('settings').onValue.listen((e) {
      if (e.snapshot.exists) {
        settings = AppSettings.fromMap(asMap(e.snapshot.value));
        _cacheSettings();
        _applyKeepSynced();
        notifyListeners();
      }
    }));
    _userSubs.add(me.child('notes').onValue.listen((e) {
      final m = asMap(e.snapshot.value);
      notes = m.entries.map((x) => Note.fromMap(x.key, asMap(x.value))).toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      notesLoaded = true;
      notifyListeners();
      if (!_purged) {
        _purged = true;
        _purgeOldTrash();
      }
    }, onError: (Object e) {
      notesLoaded = true;
      lastError = '$e';
      notifyListeners();
    }));
    _userSubs.add(me.child('recent').onValue.listen((e) {
      recentSearches = asStringList(e.snapshot.value);
      notifyListeners();
    }));
    _applyKeepSynced();
    if (proStore) _writePro();
  }

  void _applyKeepSynced() {
    if (kIsWeb || user == null) return;
    try {
      _root.child('users/$uid/notes').keepSynced(settings.keepOffline).catchError((Object _) {});
    } catch (_) {}
  }

  void _cacheSettings() {
    final p = _prefs;
    if (p == null) return;
    p.setBool('ng.dark', settings.dark);
    p.setBool('ng.grain', settings.grain);
    p.setBool('ng.hand', settings.handTitles);
    p.setBool('ng.offline', settings.keepOffline);
    p.setBool('ng.grid', settings.gridView);
    p.setBool('ng.large', settings.largeLayout);
    p.setString('ng.desk', settings.desk);
    p.setString('ng.font', settings.titleFont);
    p.setString('ng.card', settings.cardStyle);
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _connSub?.cancel();
    for (final s in _userSubs) {
      s.cancel();
    }
    super.dispose();
  }

  // ─────────────────────────── sync status ───────────────────────────

  /// Tracks a write so the header can show "Saving…" / "Offline · 2".
  void _track(Future<void> f) {
    pending++;
    notifyListeners();
    f.then((_) {}, onError: (Object e) {
      lastError = '$e';
      debugPrint('NotesGo write failed: $e');
    }).whenComplete(() {
      pending = pending > 0 ? pending - 1 : 0;
      notifyListeners();
    });
  }

  void syncNow() {
    try {
      _db.goOffline().then((_) => _db.goOnline()).catchError((Object _) {});
    } catch (_) {}
  }

  // ─────────────────────────── auth ───────────────────────────

  Future<void> signInWithGoogle() async {
    if (kIsWeb) {
      await _auth.signInWithPopup(GoogleAuthProvider());
      return;
    }
    final account = await GoogleSignIn().signIn();
    if (account == null) return; // cancelled
    final ga = await account.authentication;
    final cred = GoogleAuthProvider.credential(idToken: ga.idToken, accessToken: ga.accessToken);
    await _auth.signInWithCredential(cred);
  }

  Future<void> _reauth() async {
    final u = _auth.currentUser;
    if (u == null) return;
    if (kIsWeb) {
      await u.reauthenticateWithPopup(GoogleAuthProvider());
      return;
    }
    final account = await GoogleSignIn().signIn();
    if (account == null) throw Exception('Cancelled');
    final ga = await account.authentication;
    await u.reauthenticateWithCredential(
        GoogleAuthProvider.credential(idToken: ga.idToken, accessToken: ga.accessToken));
  }

  Future<void> signOut() async {
    if (!kIsWeb) {
      try {
        await GoogleSignIn().signOut();
      } catch (_) {}
    }
    await _auth.signOut();
  }

  // ─────────────────────────── profile ───────────────────────────

  /// null = couldn't check (offline), true = free (or already mine), false = taken.
  Future<bool?> isUsernameFree(String name) async {
    try {
      final s = await _root.child('usernames/$name').get();
      return !s.exists || s.value == uid;
    } catch (_) {
      return null;
    }
  }

  /// Claims @username and creates the profile. Returns an error message or null.
  Future<String?> createProfile({required String name, required String username}) async {
    if (user == null) return 'Please sign in again.';
    final un = username.trim().toLowerCase();
    if (!usernameRe.hasMatch(un)) return 'Use 3–20 letters, numbers or _';
    if (name.trim().isEmpty) return 'Tell us your name';
    try {
      final tx = await _root.child('usernames/$un').runTransaction((Object? cur) {
        if (cur == null || cur == uid) return Transaction.success(uid);
        return Transaction.abort();
      });
      if (!tx.committed) return '@$un is taken — try another';
      final now = DateTime.now().millisecondsSinceEpoch;
      final p = Profile(uid: uid, name: name.trim(), username: un, since: now);
      await _root.child('profiles/$un').update({'name': p.name, 'bio': '', 'since': now, 'uid': uid});
      await _root.child('users/$uid/profile').set(p.toMap());
      await _root.child('users/$uid/settings').update(settings.toMap());
      return null;
    } catch (e) {
      return 'Could not create your notebook. Check your connection and try again.';
    }
  }

  void updateProfile({required String name, required String bio}) {
    final p = profile;
    if (p == null) return;
    p.name = name.trim().isEmpty ? p.name : name.trim();
    p.bio = bio.trim();
    final up = <String, Object?>{
      'users/$uid/profile/name': p.name,
      'users/$uid/profile/bio': p.bio,
      'profiles/${p.username}/name': p.name,
      'profiles/${p.username}/bio': p.bio,
    };
    for (final n in notes.where((n) => n.isPublished && n.slug.isNotEmpty && !n.isTrashed)) {
      up['publicNotes/${p.username}/${n.slug}/authorName'] = p.name;
    }
    notifyListeners();
    _track(_root.update(up));
  }

  // ─────────────────────────── settings ───────────────────────────

  void updateSettings(void Function(AppSettings s) change) {
    change(settings);
    settings.handTitles = settings.titleFont == 'hand'; // older app versions read this
    _cacheSettings();
    _applyKeepSynced();
    notifyListeners();
    if (user != null) _track(_root.child('users/$uid/settings').update(settings.toMap()));
  }

  void addRecentSearch(String q) {
    final t = q.trim();
    if (t.isEmpty || user == null) return;
    final list = [t, ...recentSearches.where((x) => x.toLowerCase() != t.toLowerCase())].take(6).toList();
    recentSearches = list;
    notifyListeners();
    _track(_root.child('users/$uid/recent').set(list));
  }

  // ─────────────────────────── notes ───────────────────────────

  Note? noteById(String id) {
    for (final n in notes) {
      if (n.id == id) return n;
    }
    return null;
  }

  List<Note> get activeNotes => notes.where((n) => !n.isTrashed).toList();
  List<Note> get trashedNotes =>
      notes.where((n) => n.isTrashed).toList()..sort((a, b) => b.trashedAt.compareTo(a.trashedAt));
  List<Note> get publishedNotes =>
      activeNotes.where((n) => n.isPublished).toList()..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));

  /// A fresh, unsaved note with the next paper colour.
  Note draftNote({String title = ''}) {
    final id = _root.child('users/$uid/notes').push().key ??
        DateTime.now().microsecondsSinceEpoch.toString();
    final now = DateTime.now().millisecondsSinceEpoch;
    // Default paper from Themes & style (Pro papers only while Pro).
    var color = Ng.hex(Ng.paperColor(settings.nextColor));
    if (settings.defaultPaper.isNotEmpty) {
      final c = parseHex(settings.defaultPaper);
      if (!Ng.isProPaper(c) || pro) color = Ng.hex(c);
    }
    final pat = settings.defaultPattern;
    final pattern = (pat == 'graph' || pat == 'dotted') && !pro ? 'ruled' : (pat.isEmpty ? 'ruled' : pat);
    return Note(
      id: id,
      title: title,
      color: color,
      pattern: pattern,
      createdAt: now,
      updatedAt: now,
    );
  }

  /// Saves a note (and its public copy when it's published).
  void saveNote(Note n, {bool touch = true, bool isNew = false}) {
    if (user == null) return;
    if (touch) n.updatedAt = DateTime.now().millisecondsSinceEpoch;
    final up = <String, Object?>{'users/$uid/notes/${n.id}': n.toMap()};
    if (n.isPublished && n.slug.isNotEmpty && profile != null) up.addAll(_publicPaths(n));
    if (isNew) {
      settings.nextColor = (settings.nextColor + 1) % Ng.papers.length;
      up['users/$uid/settings/nextColor'] = settings.nextColor;
    }
    final i = notes.indexWhere((x) => x.id == n.id);
    if (i >= 0) {
      notes[i] = n;
    } else {
      notes.insert(0, n);
    }
    notifyListeners();
    _track(_root.update(up));
  }

  Map<String, Object?> _publicPaths(Note n) {
    final u = username;
    final base = 'publicNotes/$u/${n.slug}';
    return {
      base: {
        'uid': uid,
        'noteId': n.id,
        'title': n.displayTitle,
        'content': n.locked ? '' : n.content,
        'authorName': profile?.name ?? '',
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

  String _uniqueSlug(Note n) {
    final base = slugify(n.displayTitle);
    final taken = notes.where((x) => x.id != n.id && x.slug.isNotEmpty).map((x) => x.slug).toSet();
    var s = base;
    var i = 2;
    while (taken.contains(s)) {
      s = '$base-${i++}';
    }
    return s;
  }

  /// Publishes [n] as public or unlisted, optionally behind a password.
  void publish(Note n, NoteVis vis, {String? password}) {
    if (profile == null || vis == NoteVis.private) return;
    if (n.slug.isEmpty) n.slug = _uniqueSlug(n);
    if (!n.isPublished || n.publishedAt == 0) n.publishedAt = DateTime.now().millisecondsSinceEpoch;
    n.visibility = vis;
    if (password != null && password.isNotEmpty) {
      n.locked = true;
      n.lockKey = lockKeyFor(n.slug, password);
    } else {
      n.locked = false;
      n.lockKey = '';
    }
    saveNote(n, touch: false);
  }

  /// Re-publishes a note exactly as it was (used by Undo).
  void restorePublished(Note snapshot) => saveNote(snapshot, touch: false);

  void setVisibility(Note n, NoteVis vis) {
    if (!n.isPublished || vis == NoteVis.private) return;
    n.visibility = vis;
    saveNote(n, touch: false);
  }

  void unpublish(Note n) {
    final up = <String, Object?>{};
    if (n.slug.isNotEmpty && username.isNotEmpty) {
      up['publicNotes/$username/${n.slug}'] = null;
      up['profiles/$username/notes/${n.slug}'] = null;
      up['lockedNotes/$username/${n.slug}'] = null;
    }
    n.visibility = NoteVis.private;
    n.locked = false;
    n.lockKey = '';
    n.publishedAt = 0;
    up['users/$uid/notes/${n.id}'] = n.toMap();
    notifyListeners();
    _track(_root.update(up));
  }

  void trash(Note n) {
    if (n.isPublished) unpublish(n);
    n.trashedAt = DateTime.now().millisecondsSinceEpoch;
    n.pinned = false;
    saveNote(n, touch: false);
  }

  void restore(Note n) {
    n.trashedAt = 0;
    saveNote(n, touch: false);
  }

  void deleteForever(Note n) {
    notes.removeWhere((x) => x.id == n.id);
    notifyListeners();
    _track(_root.child('users/$uid/notes/${n.id}').remove());
  }

  void emptyTrash() {
    final up = <String, Object?>{};
    for (final n in trashedNotes) {
      up['users/$uid/notes/${n.id}'] = null;
    }
    if (up.isEmpty) return;
    notes.removeWhere((x) => x.isTrashed);
    notifyListeners();
    _track(_root.update(up));
  }

  void _purgeOldTrash() {
    final cutoff = DateTime.now().subtract(const Duration(days: 30)).millisecondsSinceEpoch;
    final up = <String, Object?>{};
    for (final n in notes.where((n) => n.isTrashed && n.trashedAt < cutoff)) {
      up['users/$uid/notes/${n.id}'] = null;
    }
    if (up.isNotEmpty) _track(_root.update(up));
  }

  /// Deletes all data, then the Firebase account.
  Future<String?> deleteAccount() async {
    final u = _auth.currentUser;
    if (u == null) return 'Not signed in';
    try {
      final up = <String, Object?>{};
      final un = username;
      if (un.isNotEmpty) {
        for (final n in notes.where((n) => n.slug.isNotEmpty)) {
          up['publicNotes/$un/${n.slug}'] = null;
          up['lockedNotes/$un/${n.slug}'] = null;
        }
        up['profiles/$un'] = null;
        up['views/$un'] = null;
        up['usernames/$un'] = null;
      }
      up['users/${u.uid}'] = null;
      await _root.update(up);
      try {
        await u.delete();
      } on FirebaseAuthException catch (e) {
        if (e.code == 'requires-recent-login') {
          await _reauth();
          await _auth.currentUser?.delete();
        } else {
          rethrow;
        }
      }
      await signOut();
      return null;
    } catch (e) {
      return 'Could not delete the account: $e';
    }
  }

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
