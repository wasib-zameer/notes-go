// In-memory stand-ins for Firebase, the store and local notifications, so
// the real repositories and view-models can be tested end to end (same
// database paths as the app writes on a phone).

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:notes_go/core/services/billing/billing_service.dart';
import 'package:notes_go/core/services/firebase/auth_service.dart';
import 'package:notes_go/core/services/firebase/database_service.dart';
import 'package:notes_go/core/services/notifications/notification_service.dart';
import 'package:notes_go/core/services/storage/preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─────────────────────────── Realtime Database ───────────────────────────

List<String> _split(String path) => path.split('/').where((s) => s.isNotEmpty).toList();

/// Deep copy without nulls / empty maps (the database never stores those).
Object? _clean(Object? v) {
  if (v is Map) {
    final m = <String, Object?>{};
    v.forEach((k, val) {
      final c = _clean(val);
      if (c != null) m['$k'] = c;
    });
    return m.isEmpty ? null : m;
  }
  if (v is List) return v.map(_clean).toList();
  return v;
}

class _Watcher {
  final List<String> path;
  final StreamController<DatabaseEvent> ctrl;
  _Watcher(this.path, this.ctrl);
}

/// A tiny Realtime Database: a JSON tree with value listeners.
class MemoryDb {
  Map<String, Object?> tree = {
    '.info': {'connected': true},
  };
  final List<_Watcher> _watchers = [];

  /// Every multi-path update / set, in order (path → value as written).
  final List<Map<String, Object?>> writes = [];

  /// How long a one-off read (get) takes, like a slow connection.
  Duration readDelay = Duration.zero;

  /// When set, writes are refused like the server would (used by tests
  /// that check failure handling).
  Object? failWritesWith;

  Object? read(String path) {
    Object? cur = tree;
    for (final s in _split(path)) {
      if (cur is Map) {
        cur = cur[s];
      } else if (cur is List) {
        final i = int.tryParse(s);
        cur = i != null && i >= 0 && i < cur.length ? cur[i] : null;
      } else {
        return null;
      }
    }
    return _clean(cur);
  }

  void _setRaw(List<String> segs, Object? value) {
    if (segs.isEmpty) {
      tree = (value as Map<String, Object?>?) ?? {};
      return;
    }
    // Server increments.
    if (value is Map && value['.sv'] is Map && (value['.sv'] as Map).containsKey('increment')) {
      final cur = read(segs.join('/'));
      value = (cur is num ? cur : 0) + ((value['.sv'] as Map)['increment'] as num);
    }
    final parents = <Map<String, Object?>>[];
    var node = tree;
    for (final s in segs.take(segs.length - 1)) {
      parents.add(node);
      final next = node[s];
      if (next is Map<String, Object?>) {
        node = next;
      } else if (next is Map) {
        final m = next.map((k, v) => MapEntry('$k', v));
        node[s] = m;
        node = m;
      } else if (next is List) {
        final m = <String, Object?>{for (var i = 0; i < next.length; i++) '$i': next[i]};
        node[s] = m;
        node = m;
      } else {
        if (value == null) return; // nothing to remove
        final m = <String, Object?>{};
        node[s] = m;
        node = m;
      }
    }
    final c = _clean(value);
    if (c == null) {
      node.remove(segs.last);
      // Prune empty parents.
      for (var i = parents.length - 1; i >= 0; i--) {
        final key = segs[i];
        final child = parents[i][key];
        if (child is Map && child.isEmpty) parents[i].remove(key);
      }
    } else {
      node[segs.last] = c;
    }
  }

  bool _overlaps(List<String> a, List<String> b) {
    final n = a.length < b.length ? a.length : b.length;
    for (var i = 0; i < n; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _notify(Iterable<List<String>> changed) {
    for (final w in [..._watchers]) {
      if (changed.any((c) => _overlaps(c, w.path))) {
        w.ctrl.add(FakeEvent(FakeSnapshot(w.path.isEmpty ? null : w.path.last, read(w.path.join('/')))));
      }
    }
  }

  /// Multi-path update (null removes a path).
  Future<void> update(Map<String, Object?> paths) async {
    if (failWritesWith != null) throw failWritesWith!;
    writes.add(Map.of(paths));
    for (final e in paths.entries) {
      _setRaw(_split(e.key), e.value);
    }
    _notify(paths.keys.map(_split));
  }

  Stream<DatabaseEvent> onValue(String path) {
    late StreamController<DatabaseEvent> ctrl;
    late _Watcher w;
    ctrl = StreamController<DatabaseEvent>(
      onListen: () {
        w = _Watcher(_split(path), ctrl);
        _watchers.add(w);
        // Firebase sends the current value first.
        scheduleMicrotask(() {
          if (!ctrl.isClosed) ctrl.add(FakeEvent(FakeSnapshot(_split(path).lastOrNull, read(path))));
        });
      },
      onCancel: () {
        _watchers.remove(w);
        ctrl.close();
      },
    );
    return ctrl.stream;
  }

  /// Values written so far under [prefix], flattened (path → value).
  Map<String, Object?> writtenUnder(String prefix) => {
        for (final w in writes)
          for (final e in w.entries)
            if (e.key == prefix || e.key.startsWith('$prefix/')) e.key: e.value,
      };
}

class FakeSnapshot implements DataSnapshot {
  FakeSnapshot(this.key, this.value);
  @override
  final String? key;
  @override
  final Object? value;
  @override
  bool get exists => value != null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeEvent implements DatabaseEvent {
  FakeEvent(this.snapshot);
  @override
  final DataSnapshot snapshot;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTxResult implements TransactionResult {
  _FakeTxResult(this.committed, this.snapshot);
  @override
  final bool committed;
  @override
  final DataSnapshot snapshot;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeRef implements DatabaseReference {
  FakeRef(this._db, this.path, this._service);
  final MemoryDb _db;
  final FakeDatabaseService _service;
  @override
  final String path;

  @override
  String? get key => _split(path).lastOrNull;

  @override
  DatabaseReference child(String p) => FakeRef(_db, '$path/$p', _service);

  @override
  DatabaseReference push() => FakeRef(_db, '$path/${_service.nextKey()}', _service);

  @override
  Stream<DatabaseEvent> get onValue => _db.onValue(path);

  @override
  Future<DataSnapshot> get() async {
    if (_db.readDelay > Duration.zero) await Future<void>.delayed(_db.readDelay);
    return FakeSnapshot(key, _db.read(path));
  }

  @override
  Future<void> set(Object? value) => _db.update({path: value});

  @override
  Future<void> update(Map<String, Object?> value) =>
      _db.update({for (final e in value.entries) '$path/${e.key}': e.value});

  @override
  Future<void> remove() => set(null);

  @override
  Future<void> keepSynced(bool value) async => _service.keptSynced[path] = value;

  @override
  Future<TransactionResult> runTransaction(TransactionHandler transactionHandler, {bool applyLocally = true}) async {
    final t = transactionHandler(_db.read(path));
    if (t.aborted) return _FakeTxResult(false, FakeSnapshot(key, _db.read(path)));
    await set(t.value);
    return _FakeTxResult(true, FakeSnapshot(key, _db.read(path)));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// [DatabaseService] on top of [MemoryDb].
class FakeDatabaseService implements DatabaseService {
  FakeDatabaseService([MemoryDb? db]) : mem = db ?? MemoryDb();

  final MemoryDb mem;
  final Map<String, bool> keptSynced = {};
  int _key = 0;
  int syncNowCalls = 0;

  String nextKey() => '-k${(_key++).toString().padLeft(4, '0')}';

  @override
  final ValueNotifier<int> pending = ValueNotifier<int>(0);

  @override
  FirebaseDatabase get db => throw UnimplementedError('FakeDatabaseService.db');

  @override
  DatabaseReference get root => FakeRef(mem, '', this);

  @override
  DatabaseReference ref(String path) => FakeRef(mem, path, this);

  @override
  void enablePersistence() {}

  @override
  void keepSynced(String path, bool on) => keptSynced[path] = on;

  @override
  Stream<bool> connected() => ref('.info/connected').onValue.map((e) => e.snapshot.value == true);

  /// Flips `.info/connected` like going offline / online.
  Future<void> setConnected(bool on) => mem.update({'.info/connected': on});

  @override
  Future<void> update(Map<String, Object?> paths) => mem.update(paths);

  @override
  void track(Future<void> write, {void Function(Object e)? onError}) {
    pending.value++;
    write.then((_) {}, onError: (Object e) => onError?.call(e)).whenComplete(() {
      pending.value = pending.value > 0 ? pending.value - 1 : 0;
    });
  }

  @override
  String? newKey(String path) => nextKey();

  @override
  void syncNow() => syncNowCalls++;
}

// ─────────────────────────── Auth ───────────────────────────

class FakeUser implements User {
  FakeUser(this.uid, {this.email, this.displayName});
  @override
  final String uid;
  @override
  final String? email;
  @override
  final String? displayName;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Behaves like FirebaseAuth.authStateChanges(): the current user first,
/// then every sign-in / sign-out.
class FakeAuthService implements AuthService {
  FakeAuthService([this._user]);

  User? _user;
  final _changes = StreamController<User?>.broadcast();
  int signOuts = 0;
  int deletes = 0;

  @override
  User? get currentUser => _user;

  @override
  Stream<User?> authStateChanges() async* {
    yield _user;
    yield* _changes.stream;
  }

  void setUser(User? u) {
    _user = u;
    _changes.add(u);
  }

  @override
  Future<void> signInWithGoogle() async {}

  @override
  Future<void> reauthenticate() async {}

  @override
  Future<void> signOut() async {
    signOuts++;
    setUser(null);
  }

  @override
  Future<void> deleteUser(User u) async => deletes++;
}

// ─────────────────────────── Store (Pro) ───────────────────────────

class FakeBilling implements BillingService {
  bool available = true;
  List<ProProduct> products = const [
    ProProduct(id: 'notesgo_pro_monthly', title: 'Monthly', price: '\$1'),
    ProProduct(id: 'notesgo_pro_yearly', title: 'Yearly', price: '\$9'),
    ProProduct(id: 'notesgo_pro_lifetime', title: 'Lifetime', price: '\$19'),
  ];

  /// What restore() replays (empty = nothing owned).
  List<String> owned = [];
  final _events = StreamController<ProEvent>.broadcast();
  int restores = 0;
  final List<String> bought = [];

  void emit(ProEvent e) => _events.add(e);

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<ProProduct>> loadProducts(Set<String> ids) async => products.where((p) => ids.contains(p.id)).toList();

  @override
  Future<bool> buy(ProProduct product) async {
    bought.add(product.id);
    return true;
  }

  @override
  Future<void> restore() async {
    restores++;
    for (final id in owned) {
      _events.add(ProEvent(ProEventKind.active, id));
    }
  }

  @override
  Stream<ProEvent> get events => _events.stream;
}

// ─────────────────────────── Notifications ───────────────────────────

class FakeNotificationService implements NotificationService {
  int cancelAlls = 0;
  List<PlannedNotification> scheduled = [];
  void Function(String? payload)? onTap;
  String? launchedWith;

  @override
  Future<String?> init({required void Function(String? payload) onTap}) async {
    this.onTap = onTap;
    return launchedWith;
  }

  @override
  Future<void> cancelAll() async {
    cancelAlls++;
    scheduled = [];
  }

  @override
  Future<void> schedule(List<PlannedNotification> items) async {
    final sorted = [...items]..sort((a, b) => a.at.compareTo(b.at));
    scheduled = sorted.take(NotificationService.maxPending).toList();
  }

  @override
  Future<bool> canUseExactTimes() async => true;

  @override
  Future<void> requestExactAlarms() async {}

  @override
  Future<bool?> notificationsAllowed() async => true;

  @override
  Future<bool> askPermission() async => true;
}

// ─────────────────────────── Test app ───────────────────────────

/// One app's worth of fakes and a ProviderContainer wired to them.
class TestApp {
  TestApp._(this.container, this.db, this.auth, this.billing, this.notifications, this.prefs);

  final ProviderContainer container;
  final FakeDatabaseService db;
  final FakeAuthService auth;
  final FakeBilling billing;
  final FakeNotificationService notifications;
  final SharedPreferences prefs;

  MemoryDb get mem => db.mem;

  static Future<TestApp> create({
    User? user,
    Map<String, Object> prefs = const {},
    Map<String, Object?> data = const {},
    MemoryDb? mem,
  }) async {
    SharedPreferences.setMockInitialValues(prefs);
    final p = await SharedPreferences.getInstance();
    final db = FakeDatabaseService(mem);
    if (data.isNotEmpty) await db.mem.update(data);
    db.mem.writes.clear();
    final auth = FakeAuthService(user);
    final billing = FakeBilling();
    final notifications = FakeNotificationService();
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(p),
      databaseServiceProvider.overrideWithValue(db),
      authServiceProvider.overrideWithValue(auth),
      billingServiceProvider.overrideWithValue(billing),
      notificationServiceProvider.overrideWithValue(notifications),
    ]);
    return TestApp._(container, db, auth, billing, notifications, p);
  }

  T read<T>(ProviderListenable<T> p) => container.read(p);

  /// Keeps [p] alive (like a widget watching it) and returns its value.
  T watch<T>(ProviderListenable<T> p) => container.listen<T>(p, (_, _) {}).read();

  void dispose() => container.dispose();
}

/// Lets streams, microtasks and zero-delay timers run.
Future<void> settle([int rounds = 5]) async {
  for (var i = 0; i < rounds; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}
