import 'package:flutter_test/flutter_test.dart';
import 'package:notes_go/core/theme/app_theme.dart';
import 'package:notes_go/core/utils/text.dart';
import 'package:notes_go/features/auth/data/auth_repository.dart';
import 'package:notes_go/features/auth/presentation/viewmodels/profile_viewmodel.dart';
import 'package:notes_go/features/notes/data/models/note.dart';
import 'package:notes_go/features/notes/presentation/viewmodels/notes_list_viewmodel.dart';
import 'package:notes_go/features/notes/presentation/viewmodels/notes_viewmodel.dart';
import 'package:notes_go/features/notes/presentation/viewmodels/trash_viewmodel.dart';
import 'package:notes_go/features/pro/pro_provider.dart';
import 'package:notes_go/features/publishing/presentation/viewmodels/published_viewmodel.dart';
import 'package:notes_go/features/settings/presentation/viewmodels/settings_viewmodel.dart';

import 'support/fakes.dart';

final ana = FakeUser('u1', email: 'ana@example.com', displayName: 'Ana Khan');
const day = 24 * 60 * 60 * 1000;

Map<String, Object?> noteMap(String title, {int updatedAt = 1, int trashedAt = 0, Map<String, Object?> extra = const {}}) =>
    {'title': title, 'content': 'Body of $title', 'updatedAt': updatedAt, 'trashedAt': trashedAt, ...extra};

Future<TestApp> signedIn({Map<String, Object?> data = const {}, Map<String, Object> prefs = const {}}) async {
  final app = await TestApp.create(
    user: ana,
    prefs: prefs,
    data: {
      'users/u1/profile': {'name': 'Ana Khan', 'username': 'ana', 'bio': '', 'since': 1},
      ...data,
    },
  );
  app.watch(authStateProvider);
  await settle();
  app.watch(profileViewModelProvider);
  app.watch(settingsViewModelProvider);
  app.watch(notesViewModelProvider);
  await settle();
  return app;
}

void main() {
  test('notes load newest first; trash older than 30 days is removed once', () async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final app = await signedIn(data: {
      'users/u1/notes/a': noteMap('Old', updatedAt: 10),
      'users/u1/notes/b': noteMap('New', updatedAt: 20),
      'users/u1/notes/c': noteMap('Trash fresh', updatedAt: 5, trashedAt: now - 2 * day),
      'users/u1/notes/d': noteMap('Trash old', updatedAt: 5, trashedAt: now - 31 * day),
    });
    addTearDown(app.dispose);
    await settle();

    final s = app.read(notesViewModelProvider);
    expect(s.loaded, isTrue);
    expect(s.active.map((n) => n.title), ['New', 'Old']);
    expect(s.trashed.map((n) => n.title), ['Trash fresh']);
    expect(app.mem.read('users/u1/notes/d'), isNull);
    expect(app.mem.read('users/u1/notes/c'), isNotNull);
  });

  test('new note: default paper / pattern, saved with the next colour in one update', () async {
    final app = await signedIn(data: {
      'users/u1/settings': {'nextColor': 2, 'defaultPattern': 'graph'},
    });
    addTearDown(app.dispose);
    final notes = app.read(notesViewModelProvider.notifier);

    final d = notes.draft(title: 'Groceries');
    expect(d.color, Ng.hex(Ng.paperColor(2)));
    expect(d.pattern, 'ruled', reason: 'Graph is Pro');
    expect(app.read(notesViewModelProvider).byId(d.id), isNull, reason: 'drafts are not saved');

    app.mem.writes.clear();
    final saved = notes.save(d.copyWith(content: 'milk'), isNew: true);
    await settle();
    expect(app.mem.writes, hasLength(1));
    expect(app.mem.writes.single.keys, containsAll(['users/u1/notes/${d.id}', 'users/u1/settings/nextColor']));
    expect(app.mem.read('users/u1/notes/${d.id}/content'), 'milk');
    expect(app.mem.read('users/u1/settings/nextColor'), (2 + 1) % Ng.papers.length);
    expect(app.read(settingsViewModelProvider).nextColor, (2 + 1) % Ng.papers.length);
    expect(saved.updatedAt, greaterThan(d.updatedAt - 1));
    expect(app.read(notesViewModelProvider).active.first.id, d.id);

    // With Pro the default pattern is used.
    app.read(entitlementProvider.notifier).setDebug(true);
    expect(notes.draft().pattern, 'graph');
  });

  test('trash a published note: unpublished and trashed in one update; restore; delete; empty', () async {
    final app = await signedIn(data: {
      'users/u1/notes/p': noteMap('Shared', extra: {
        'visibility': 'public',
        'slug': 'shared',
        'publishedAt': 5,
      }),
      'users/u1/notes/q': noteMap('Plain'),
      'publicNotes/ana/shared': {'title': 'Shared', 'content': 'x'},
      'profiles/ana/notes/shared': {'title': 'Shared'},
    });
    addTearDown(app.dispose);
    final notes = app.read(notesViewModelProvider.notifier);
    final p = app.read(notesViewModelProvider).byId('p')!;

    app.mem.writes.clear();
    notes.trash(p.copyWith(pinned: true));
    await settle();
    expect(app.mem.writes, hasLength(1));
    expect(app.mem.read('publicNotes/ana/shared'), isNull);
    expect(app.mem.read('profiles/ana/notes/shared'), isNull);
    final trashed = app.read(notesViewModelProvider).byId('p')!;
    expect(trashed.isTrashed, isTrue);
    expect(trashed.isPublished, isFalse);
    expect(trashed.pinned, isFalse);
    expect(trashed.slug, 'shared', reason: 'slug is kept, as before');
    expect(trashed.updatedAt, p.updatedAt, reason: 'trash does not touch updatedAt');

    final trash = app.watch(trashViewModelProvider);
    expect(trash.map((n) => n.id), ['p']);
    expect(TrashViewModel.daysLeft(trashed), inInclusiveRange(29, 30));

    app.read(trashViewModelProvider.notifier).restore(trashed);
    await settle();
    expect(app.read(notesViewModelProvider).byId('p')!.isTrashed, isFalse);

    notes.trash(app.read(notesViewModelProvider).byId('p')!);
    notes.trash(app.read(notesViewModelProvider).byId('q')!);
    await settle();
    app.read(trashViewModelProvider.notifier).deleteForever(app.read(notesViewModelProvider).byId('q')!);
    await settle();
    expect(app.mem.read('users/u1/notes/q'), isNull);
    app.read(trashViewModelProvider.notifier).emptyTrash();
    await settle();
    expect(app.mem.read('users/u1/notes'), isNull);
    expect(app.read(notesViewModelProvider).all, isEmpty);
  });

  test('home filters, folders, tags, pinned and reminders', () async {
    final future = DateTime.now().add(const Duration(days: 2));
    String at(DateTime t) => Note(id: 'x').withReminder(t).reminderAt;
    final app = await signedIn(data: {
      'users/u1/notes/a': noteMap('A', updatedAt: 3, extra: {'folder': 'Work', 'tags': ['x', 'y'], 'pinned': true}),
      'users/u1/notes/b': noteMap('B', updatedAt: 2, extra: {'visibility': 'unlisted', 'slug': 'b', 'fav': true}),
      'users/u1/notes/c': noteMap('C', updatedAt: 1, extra: {'folder': 'Work', 'reminderAt': at(future)}),
    });
    addTearDown(app.dispose);
    final s = app.watch(notesListViewModelProvider);
    expect(s.list.map((n) => n.title), ['A', 'B', 'C']);
    expect(s.pinned.map((n) => n.title), ['A']);
    expect(s.folderCounts, {'Work': 2});
    expect(s.tags, ['x', 'y']);
    expect(s.library.map((r) => r.$4), [3, 2, 1, 1, 1]);

    final vm = app.read(notesListViewModelProvider.notifier);
    vm.setFilter('public');
    expect(app.read(notesListViewModelProvider).list.map((n) => n.title), ['B']);
    vm.setFilter('folder:Work');
    expect(app.read(notesListViewModelProvider).title, 'Work');
    expect(app.read(notesListViewModelProvider).list.map((n) => n.title), ['A', 'C']);
    vm.setFilter('tag:y');
    expect(app.read(notesListViewModelProvider).title, '#y');
    vm.setFilter('reminders');
    expect(app.read(notesListViewModelProvider).list.map((n) => n.title), ['C']);

    // The filter survives notes changing.
    app.read(notesViewModelProvider.notifier).save(app.read(notesViewModelProvider).byId('a')!.copyWith(title: 'A2'));
    await settle();
    expect(app.read(notesListViewModelProvider).filter, 'reminders');
  });

  test('signing out clears the notes; signing in again loads them', () async {
    final app = await signedIn(data: {'users/u1/notes/a': noteMap('A')});
    addTearDown(app.dispose);
    expect(app.read(notesViewModelProvider).all, hasLength(1));
    app.auth.setUser(null);
    await settle();
    expect(app.read(notesViewModelProvider).all, isEmpty);
    expect(app.read(notesViewModelProvider).loaded, isFalse);
    app.auth.setUser(ana);
    await settle();
    expect(app.read(notesViewModelProvider).all, hasLength(1));
  });

  group('publishing', () {
    test('publish public with a password writes the same paths as before', () async {
      final app = await signedIn(data: {
        'users/u1/notes/n1': noteMap('Chai recipe', extra: {'content': '# Chai\nBoil **milk**', 'folder': 'Food'}),
        'users/u1/notes/n2': noteMap('Chai recipe', extra: {'slug': 'chai-recipe'}),
      });
      addTearDown(app.dispose);
      app.watch(publishedViewModelProvider);
      final n = app.read(notesViewModelProvider).byId('n1')!;

      app.mem.writes.clear();
      final pub = app.read(publishedViewModelProvider.notifier).publish(n, NoteVis.public, password: 'pw');
      await settle();
      expect(pub.slug, 'chai-recipe-2', reason: 'slug unique among my notes');
      expect(pub.locked, isTrue);
      expect(pub.lockKey, lockKeyFor('chai-recipe-2', 'pw'));
      expect(pub.updatedAt, n.updatedAt, reason: 'publishing does not touch updatedAt');
      expect(app.mem.writes, hasLength(1));
      expect(app.mem.read('users/u1/notes/n1/visibility'), 'public');
      final copy = app.mem.read('publicNotes/ana/chai-recipe-2') as Map;
      expect(copy['content'], '', reason: 'locked: no text in the public copy');
      expect(copy['authorName'], 'Ana Khan');
      expect(copy['uid'], 'u1');
      expect(copy['noteId'], 'n1');
      expect(copy['locked'], isTrue);
      expect(copy['visibility'], 'public');
      final summary = app.mem.read('profiles/ana/notes/chai-recipe-2') as Map;
      expect(summary['excerpt'], '');
      expect(summary['locked'], isTrue);
      expect(app.mem.read('lockedNotes/ana/chai-recipe-2/${lockKeyFor('chai-recipe-2', 'pw')}/content'),
          '# Chai\nBoil **milk**');

      // Editing the published note refreshes its public copy.
      app.read(notesViewModelProvider.notifier).save(pub.copyWith(content: 'New text'));
      await settle();
      expect(app.mem.read('lockedNotes/ana/chai-recipe-2/${pub.lockKey}/content'), 'New text');

      // Unlisted without password: no summary, no locked copy, text public.
      final unl = app.read(publishedViewModelProvider.notifier).publish(
          app.read(notesViewModelProvider).byId('n1')!, NoteVis.unlisted);
      await settle();
      expect(unl.publishedAt, pub.publishedAt, reason: 'keeps first publish date');
      expect(app.mem.read('profiles/ana/notes/chai-recipe-2'), isNull);
      expect(app.mem.read('lockedNotes/ana/chai-recipe-2'), isNull);
      expect((app.mem.read('publicNotes/ana/chai-recipe-2') as Map)['content'], 'New text');

      // Visibility switch keeps it published.
      app.read(publishedViewModelProvider.notifier).setVisibility(unl, NoteVis.public);
      await settle();
      expect((app.mem.read('profiles/ana/notes/chai-recipe-2') as Map)['excerpt'], 'New text');
      expect(app.read(publishedListProvider).map((n) => n.id), ['n1']);
      app.read(publishedViewModelProvider.notifier).setFilter('unlisted');
      expect(app.read(publishedListProvider), isEmpty);

      // Unpublish → link stops working; Undo puts it back exactly.
      final before = app.read(notesViewModelProvider).byId('n1')!;
      final priv = app.read(publishedViewModelProvider.notifier).unpublish(before);
      await settle();
      expect(priv.isPublished, isFalse);
      expect(priv.slug, 'chai-recipe-2');
      expect(priv.publishedAt, 0);
      expect(app.mem.read('publicNotes/ana/chai-recipe-2'), isNull);
      expect(app.mem.read('profiles/ana/notes/chai-recipe-2'), isNull);
      app.read(publishedViewModelProvider.notifier).restorePublished(before);
      await settle();
      expect(app.mem.read('publicNotes/ana/chai-recipe-2'), isNotNull);
      expect(app.read(notesViewModelProvider).byId('n1')!.publishedAt, before.publishedAt);
    });

    test('renaming the profile updates the author name on published notes', () async {
      final app = await signedIn(data: {
        'users/u1/notes/p': noteMap('P', extra: {'visibility': 'public', 'slug': 'p'}),
        'users/u1/notes/t': noteMap('T', trashedAt: 9, extra: {'slug': 't'}),
        'publicNotes/ana/p': {'authorName': 'Ana Khan'},
      });
      addTearDown(app.dispose);
      app.read(profileViewModelProvider.notifier).updateProfile(name: '  Ana K ', bio: ' hi ');
      expect(app.read(profileViewModelProvider).value?.name, 'Ana K');
      await settle();
      expect(app.mem.read('users/u1/profile/name'), 'Ana K');
      expect(app.mem.read('users/u1/profile/bio'), 'hi');
      expect(app.mem.read('profiles/ana/name'), 'Ana K');
      expect(app.mem.read('publicNotes/ana/p/authorName'), 'Ana K');
      expect(app.mem.read('publicNotes/ana/t'), isNull);

      // Empty name keeps the old one.
      app.read(profileViewModelProvider.notifier).updateProfile(name: ' ', bio: '');
      expect(app.read(profileViewModelProvider).value?.name, 'Ana K');
    });

    test('delete account removes every path, then the account', () async {
      final app = await signedIn(data: {
        'users/u1/notes/p': noteMap('P', extra: {'visibility': 'public', 'slug': 'p'}),
        'users/u1/notes/o': noteMap('O', extra: {'slug': 'old'}),
        'publicNotes/ana/p': {'title': 'P'},
        'lockedNotes/ana/old/k': {'content': 'x'},
        'profiles/ana': {'name': 'Ana'},
        'views/ana/p': 3,
        'usernames/ana': 'u1',
      });
      addTearDown(app.dispose);
      final err = await app.read(profileViewModelProvider.notifier).deleteAccount();
      expect(err, isNull);
      expect(app.mem.tree.keys, ['.info']);
      expect(app.auth.deletes, 1);
      expect(app.auth.signOuts, 1);
    });
  });
}
