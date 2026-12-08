import 'package:flutter_test/flutter_test.dart';
import 'package:notes_go/core/theme/app_colors.dart';
import 'package:notes_go/core/theme/theme_provider.dart';
import 'package:notes_go/features/auth/data/auth_repository.dart';
import 'package:notes_go/features/pro/pro_provider.dart';
import 'package:notes_go/features/settings/presentation/viewmodels/settings_viewmodel.dart';

import 'support/fakes.dart';

void main() {
  final ana = FakeUser('u1', email: 'ana@example.com', displayName: 'Ana');

  test('already signed in at start: account settings load and changes are saved', () async {
    final app = await TestApp.create(
      user: ana,
      prefs: {'ng.dark': false},
      data: {
        'users/u1/settings': {'dark': true, 'desk': 'paper', 'titleFont': 'sans', 'keepOffline': true},
      },
    );
    addTearDown(app.dispose);

    // Like main.dart: services read the auth state before the first frame.
    app.watch(authStateProvider);
    await settle();
    expect(app.read(authStateProvider).value?.uid, 'u1');

    // First frame: the theme reads the settings.
    app.watch(themeProvider);
    await settle();

    expect(app.read(settingsViewModelProvider).dark, isTrue, reason: 'settings from users/u1/settings');
    expect(app.read(settingsViewModelProvider).titleFont, 'sans');
    expect(app.db.keptSynced['users/u1/notes'], isTrue);

    app.read(settingsViewModelProvider.notifier).toggleGrain();
    await settle();
    expect(app.mem.read('users/u1/settings/grain'), isFalse, reason: 'change saved to the account');
    expect(app.prefs.getBool('ng.grain'), isFalse, reason: 'change cached on the phone');
  });

  test('signing in later loads that account; signing out keeps the look', () async {
    final app = await TestApp.create(data: {
      'users/u1/settings': {'dark': true},
    });
    addTearDown(app.dispose);
    app.watch(themeProvider);
    await settle();
    expect(app.read(settingsViewModelProvider).dark, isFalse);

    app.auth.setUser(ana);
    await settle();
    expect(app.read(settingsViewModelProvider).dark, isTrue);
    expect(app.prefs.getBool('ng.dark'), isTrue);

    app.auth.setUser(null);
    await settle();
    expect(app.read(settingsViewModelProvider).dark, isTrue);
    // Changes while signed out stay on the phone only.
    app.mem.writes.clear();
    app.read(settingsViewModelProvider.notifier).toggleDark();
    await settle();
    expect(app.mem.writes, isEmpty);
    expect(app.prefs.getBool('ng.dark'), isFalse);
  });

  test('title font keeps handTitles in step for older app versions', () async {
    final app = await TestApp.create(user: ana);
    addTearDown(app.dispose);
    app.watch(authStateProvider);
    await settle();
    app.watch(settingsViewModelProvider);
    await settle();

    app.read(settingsViewModelProvider.notifier).setTitleFont('sans');
    await settle();
    expect(app.mem.read('users/u1/settings/handTitles'), isFalse);
    expect(app.mem.read('users/u1/settings/titleFont'), 'sans');
    app.read(settingsViewModelProvider.notifier).setTitleFont('hand');
    await settle();
    expect(app.mem.read('users/u1/settings/handTitles'), isTrue);
  });

  test('Pro looks fall back to the free ones without Pro, and come back with it', () async {
    final app = await TestApp.create(
      user: ana,
      prefs: {'ng.desk': 'kraft', 'ng.font': 'serif', 'ng.card': 'bold'},
    );
    addTearDown(app.dispose);
    final t = app.watch(themeProvider);
    expect(t.palette, NgPalette.light);
    expect(t.titleFont, 'hand');
    expect(t.cardStyle, 'scrapbook');
    // The stored choice is kept.
    expect(app.read(settingsViewModelProvider).desk, 'kraft');

    app.read(entitlementProvider.notifier).setDebug(true); // debug pretend-Pro
    final pro = app.read(themeProvider);
    expect(pro.palette, NgPalette.forDesk('kraft'));
    expect(pro.titleFont, 'serif');
    expect(pro.cardStyle, 'bold');

    app.read(settingsViewModelProvider.notifier).setAppTheme('dark');
    expect(app.read(themeProvider).palette, NgPalette.dark);
  });
}
