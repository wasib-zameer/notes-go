import 'package:flutter_test/flutter_test.dart';
import 'package:notes_go/core/services/billing/billing_types.dart';
import 'package:notes_go/core/services/firebase/sync_status_provider.dart';
import 'package:notes_go/features/auth/data/auth_repository.dart';
import 'package:notes_go/features/auth/presentation/viewmodels/profile_viewmodel.dart';
import 'package:notes_go/features/pro/presentation/viewmodels/pro_viewmodel.dart';
import 'package:notes_go/features/pro/pro_provider.dart';

import 'support/fakes.dart';

void main() {
  final ana = FakeUser('u1', email: 'ana@example.com');
  final profileData = {
    'users/u1/profile': {
      'name': 'Ana',
      'username': 'ana',
      'since': 1,
      'look': {'desk': 'kraft', 'font': 'serif', 'badge': false},
    },
  };

  test('Pro = store purchase, granted email, or debug pretend-Pro', () async {
    final app = await TestApp.create(user: FakeUser('rv', email: 'PlayReview.OnTheGo@gmail.com '));
    addTearDown(app.dispose);
    app.watch(authStateProvider);
    await settle();
    expect(app.watch(proProvider), isTrue, reason: 'granted email (case/space-insensitive)');

    final free = await TestApp.create(user: ana);
    addTearDown(free.dispose);
    free.watch(authStateProvider);
    await settle();
    expect(free.watch(proProvider), isFalse);
    free.read(entitlementProvider.notifier).setDebug(true);
    expect(free.read(proProvider), isTrue);
    expect(free.prefs.getBool('ng.proDebug'), isTrue);
    free.read(entitlementProvider.notifier).setDebug(false);
    free.read(entitlementProvider.notifier).setStore(true, product: 'notesgo_pro_yearly');
    expect(free.read(proProvider), isTrue);
    expect(free.prefs.getBool('ng.pro'), isTrue);
    await settle();
    expect(free.mem.read('users/u1/pro/active'), isTrue);
    expect(free.mem.read('users/u1/pro/product'), 'notesgo_pro_yearly');
  });

  test('store Pro cached on the phone is put on the account at start (already signed in)', () async {
    final app = await TestApp.create(user: ana, prefs: {'ng.pro': true, 'ng.proProduct': 'notesgo_pro_lifetime'});
    addTearDown(app.dispose);
    // Like main.dart: the sync status and the auth state are up before Pro is read.
    app.watch(syncStatusProvider);
    app.watch(authStateProvider);
    await settle();

    expect(app.watch(proProvider), isTrue);
    await settle();
    expect(app.mem.read('users/u1/pro/active'), isTrue);
    expect(app.mem.read('users/u1/pro/product'), 'notesgo_pro_lifetime');
  });

  test('store Pro is put on the account when signing in later', () async {
    final app = await TestApp.create(prefs: {'ng.pro': true, 'ng.proProduct': 'notesgo_pro_monthly'});
    addTearDown(app.dispose);
    app.watch(proProvider);
    await settle();
    expect(app.mem.read('users/u1/pro'), isNull);
    app.auth.setUser(ana);
    await settle();
    expect(app.mem.read('users/u1/pro/active'), isTrue);
  });

  test('when Pro ends, the public page look goes back to the free one', () async {
    final app = await TestApp.create(user: ana, prefs: {'ng.pro': true}, data: profileData);
    addTearDown(app.dispose);
    app.watch(authStateProvider);
    app.watch(profileViewModelProvider);
    await settle();
    expect(app.read(profileViewModelProvider).value?.look.isDefault, isFalse);

    app.read(entitlementProvider.notifier).setStore(false);
    await settle();
    expect(app.read(profileViewModelProvider).value?.look.isDefault, isTrue);
    expect(app.mem.read('profiles/ana/look'), {'desk': 'paper', 'font': 'hand', 'badge': true});
    expect(app.mem.read('users/u1/profile/look/desk'), 'paper');
    expect(app.prefs.getBool('ng.pro'), isFalse);
  });

  testWidgets('Pro screen: prices load in order, purchase turns Pro on', (tester) async {
    final app = await tester.runAsync(() => TestApp.create(user: ana));
    addTearDown(app!.dispose);
    app.watch(proViewModelProvider);
    await app.read(proViewModelProvider.notifier).init();
    await tester.pump();
    final s = app.read(proViewModelProvider);
    expect(s.available, isTrue);
    expect(s.products.map((p) => p.id), ['notesgo_pro_yearly', 'notesgo_pro_monthly', 'notesgo_pro_lifetime']);

    await app.read(proViewModelProvider.notifier).buy(s.products.first);
    expect(app.read(proViewModelProvider).busy, isTrue);
    app.billing.emit(const ProEvent(ProEventKind.active, 'notesgo_pro_yearly'));
    await tester.pump();
    expect(app.read(proViewModelProvider).busy, isFalse);
    expect(app.read(proProvider), isTrue);
    await tester.pump(const Duration(seconds: 7)); // start-up check finishes
  });

  testWidgets('start-up check: ended subscription turns Pro off, but never while offline', (tester) async {
    // Online, store owns nothing → Pro off.
    final app = await tester.runAsync(() => TestApp.create(user: ana, prefs: {'ng.pro': true}));
    addTearDown(app!.dispose);
    app.watch(proViewModelProvider);
    app.watch(proProvider);
    await app.read(proViewModelProvider.notifier).init();
    await tester.pump(const Duration(seconds: 7));
    expect(app.read(proProvider), isFalse);

    // Offline → keep Pro.
    final off = await tester.runAsync(() => TestApp.create(user: ana, prefs: {'ng.pro': true}));
    addTearDown(off!.dispose);
    off.watch(proViewModelProvider);
    off.watch(proProvider);
    await tester.runAsync(() async {
      await off.db.setConnected(false);
      await settle();
    });
    await off.read(proViewModelProvider.notifier).init();
    await tester.pump(const Duration(seconds: 7));
    expect(off.read(proProvider), isTrue);

    // Store still owns it → keep Pro.
    final owned = await tester.runAsync(() => TestApp.create(user: ana, prefs: {'ng.pro': true}));
    addTearDown(owned!.dispose);
    owned.billing.owned = ['notesgo_pro_lifetime'];
    owned.watch(proViewModelProvider);
    owned.watch(proProvider);
    await owned.read(proViewModelProvider.notifier).init();
    await tester.pump(const Duration(seconds: 7));
    expect(owned.read(proProvider), isTrue);
  });

  testWidgets('restore with nothing owned says so', (tester) async {
    final app = await tester.runAsync(() => TestApp.create(user: ana));
    addTearDown(app!.dispose);
    app.watch(proViewModelProvider);
    final f = app.read(proViewModelProvider.notifier).restore();
    expect(app.read(proViewModelProvider).busy, isTrue);
    await tester.pump(const Duration(seconds: 5));
    await f;
    expect(app.read(proViewModelProvider).busy, isFalse);
    expect(app.read(proViewModelProvider).message, 'No NotesGo Pro purchase found on this Google account.');
  });
}
