import 'package:flutter_test/flutter_test.dart';
import 'package:notes_go/features/auth/data/auth_repository.dart';
import 'package:notes_go/features/auth/presentation/viewmodels/profile_viewmodel.dart';
import 'package:notes_go/features/auth/presentation/viewmodels/setup_profile_viewmodel.dart';
import 'package:notes_go/features/notes/data/models/note.dart';
import 'package:notes_go/features/notes/data/reminders_controller.dart';
import 'package:notes_go/features/notes/presentation/viewmodels/notes_viewmodel.dart';
import 'package:notes_go/features/onboarding/presentation/viewmodels/onboarding_viewmodel.dart';
import 'package:notes_go/features/search/presentation/viewmodels/search_viewmodel.dart';
import 'package:notes_go/features/settings/presentation/viewmodels/settings_viewmodel.dart';

import 'support/fakes.dart';

final ana = FakeUser('u1', email: 'ana.k@example.com', displayName: 'Ana Khan');
const profile = {'name': 'Ana', 'username': 'ana', 'since': 1};

String at(DateTime t) => Note(id: 'x').withReminder(t).reminderAt;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('reminders', () {
    test('schedules upcoming rings of active notes; re-plans on change; clears on sign-out', () async {
      final soon = DateTime.now().add(const Duration(hours: 3));
      final past = DateTime.now().subtract(const Duration(hours: 3));
      final app = await TestApp.create(user: ana, data: {
        'users/u1/profile': profile,
        'users/u1/notes/once': {'title': 'Dentist', 'content': 'Call **them**', 'reminderAt': at(soon), 'updatedAt': 3},
        'users/u1/notes/daily': {'title': 'Water', 'reminderAt': at(past), 'reminderRepeat': 'daily', 'updatedAt': 2},
        'users/u1/notes/rang': {'title': 'Done', 'reminderAt': at(past), 'updatedAt': 1},
        'users/u1/notes/trash': {'title': 'Gone', 'reminderAt': at(soon), 'trashedAt': 5},
      });
      addTearDown(app.dispose);
      final reminders = app.watch(remindersControllerProvider);
      await reminders.init();
      await settle(10);

      final s = app.notifications.scheduled;
      expect(s.where((p) => p.payload == 'once'), hasLength(1));
      expect(s.where((p) => p.payload == 'daily'), hasLength(21));
      expect(s.where((p) => p.payload == 'rang' || p.payload == 'trash'), isEmpty);
      final dentist = s.firstWhere((p) => p.payload == 'once');
      expect(dentist.title, 'Dentist');
      expect(dentist.body, 'Call them');
      expect(dentist.at, DateTime(soon.year, soon.month, soon.day, soon.hour, soon.minute));
      expect([...s.map((p) => p.at)], [...s.map((p) => p.at)]..sort());

      // Clearing the reminder re-plans.
      final notes = app.read(notesViewModelProvider.notifier);
      notes.save(app.read(notesViewModelProvider).byId('once')!.withReminder(null));
      await settle(10);
      expect(app.notifications.scheduled.where((p) => p.payload == 'once'), isEmpty);
      expect(app.notifications.scheduled, hasLength(21));

      app.auth.setUser(null);
      await settle(10);
      expect(app.notifications.scheduled, isEmpty);
    });

    testWidgets('a tapped reminder opens its note once the notes are loaded', (tester) async {
      final app = (await tester.runAsync(() => TestApp.create(user: ana, data: {
            'users/u1/profile': profile,
            'users/u1/notes/n1': {'title': 'Ring', 'updatedAt': 1},
          })))!;
      addTearDown(app.dispose);
      app.notifications.launchedWith = 'n1';
      final opened = <String>[];
      final reminders = app.watch(remindersControllerProvider)..openNote = opened.add;
      await reminders.init();
      for (var i = 0; i < 5; i++) {
        await tester.pump(Duration.zero);
      }
      expect(opened, ['n1']);

      app.notifications.onTap!('missing');
      await tester.pump(Duration.zero);
      await tester.pump(Duration.zero);
      expect(opened, ['n1'], reason: 'a deleted note is not opened');

      app.notifications.onTap!('n1');
      await tester.pump(Duration.zero);
      await tester.pump(Duration.zero);
      expect(opened, ['n1', 'n1']);
    });
  });

  group('search', () {
    test('matches title, text, tags and folder; #tag; chips; recent searches', () async {
      final app = await TestApp.create(user: ana, data: {
        'users/u1/profile': profile,
        'users/u1/notes/a': {'title': 'Chai', 'content': 'Boil **milk**', 'tags': ['food'], 'updatedAt': 3},
        'users/u1/notes/b': {'title': 'Work plan', 'folder': 'Milkshake ideas', 'fav': true, 'updatedAt': 2},
        'users/u1/notes/c': {'title': 'Public milk', 'visibility': 'public', 'slug': 'c', 'updatedAt': 1},
        'users/u1/notes/t': {'title': 'Milk trash', 'trashedAt': 1},
        'users/u1/recent': ['old'],
      });
      addTearDown(app.dispose);
      app.watch(authStateProvider);
      await settle();
      app.watch(notesViewModelProvider);
      app.watch(searchResultsProvider);
      await settle();
      final vm = app.read(searchViewModelProvider.notifier);
      expect(app.read(searchViewModelProvider).recent, ['old']);
      expect(app.read(searchResultsProvider), isEmpty);

      vm.setQuery('  MILK ');
      expect(app.read(searchResultsProvider).map((n) => n.id), ['a', 'b', 'c']);
      vm.setFilter('fav');
      expect(app.read(searchResultsProvider).map((n) => n.id), ['b']);
      vm.setFilter('public');
      expect(app.read(searchResultsProvider).map((n) => n.id), ['c']);
      vm.setFilter('private');
      expect(app.read(searchResultsProvider).map((n) => n.id), ['a', 'b']);
      vm.setFilter('all');
      vm.setQuery('#fo');
      expect(app.read(searchResultsProvider).map((n) => n.id), ['a']);

      for (final q in ['one', 'two', 'OLD', 'three', 'four', 'five', 'six', ' ']) {
        vm.addRecent(q);
      }
      await settle();
      expect(app.read(searchViewModelProvider).recent, ['six', 'five', 'four', 'three', 'OLD', 'two']);
      expect(app.mem.read('users/u1/recent'), ['six', 'five', 'four', 'three', 'OLD', 'two']);
    });
  });

  group('sign-up', () {
    test('suggests a username, checks it, claims it and creates the profile', () async {
      final app = await TestApp.create(user: ana, data: {'usernames/taken': 'someone'});
      addTearDown(app.dispose);
      app.watch(authStateProvider);
      app.watch(settingsViewModelProvider);
      await settle();
      app.watch(profileViewModelProvider);
      await settle();
      expect(app.read(profileViewModelProvider).value, isNull);

      final sub = app.container.listen(setupProfileViewModelProvider, (_, _) {});
      addTearDown(sub.close);
      final vm = app.read(setupProfileViewModelProvider.notifier);
      expect(app.read(setupProfileViewModelProvider).name, 'Ana Khan');
      expect(app.read(setupProfileViewModelProvider).username, isNotEmpty);

      vm.setUsername('Taken');
      expect(app.read(setupProfileViewModelProvider).checking, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await settle();
      expect(app.read(setupProfileViewModelProvider).free, isFalse);
      expect(app.read(setupProfileViewModelProvider).canCreate, isFalse);

      vm.setUsername('ana_k');
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await settle();
      expect(app.read(setupProfileViewModelProvider).free, isTrue);
      await vm.create();
      await settle();
      expect(app.mem.read('usernames/ana_k'), 'u1');
      expect(app.mem.read('users/u1/profile/username'), 'ana_k');
      expect(app.mem.read('profiles/ana_k/name'), 'Ana Khan');
      expect(app.mem.read('users/u1/settings'), isNotNull);
      expect(app.read(profileViewModelProvider).value?.username, 'ana_k');
    });

    test('a username taken meanwhile shows the taken message', () async {
      final app = await TestApp.create(user: ana, data: {'usernames/ana_k': 'someone'});
      addTearDown(app.dispose);
      app.watch(authStateProvider);
      await settle();
      final sub = app.container.listen(setupProfileViewModelProvider, (_, _) {});
      addTearDown(sub.close);
      final vm = app.read(setupProfileViewModelProvider.notifier)..setUsername('ana_k');
      await vm.create();
      expect(app.read(setupProfileViewModelProvider).error, '@ana_k is taken — try another');
      expect(app.read(setupProfileViewModelProvider).free, isFalse);
      expect(app.read(setupProfileViewModelProvider).busy, isFalse);
    });

    test('onboarding is shown once per phone', () async {
      final app = await TestApp.create();
      addTearDown(app.dispose);
      expect(app.read(onboardingViewModelProvider), isFalse);
      app.read(onboardingViewModelProvider.notifier).finish();
      expect(app.read(onboardingViewModelProvider), isTrue);
      expect(app.prefs.getBool('ng.onboarded'), isTrue);
    });
  });
}
