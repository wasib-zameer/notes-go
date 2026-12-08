import 'package:flutter_test/flutter_test.dart';
import 'package:notes_go/features/auth/data/auth_repository.dart';
import 'package:notes_go/features/auth/presentation/viewmodels/profile_viewmodel.dart';
import 'package:notes_go/features/auth/presentation/viewmodels/setup_profile_viewmodel.dart';
import 'package:notes_go/features/notes/data/templates.dart';
import 'package:notes_go/features/notes/presentation/viewmodels/editor_viewmodel.dart';
import 'package:notes_go/features/notes/presentation/viewmodels/notes_viewmodel.dart';
import 'package:notes_go/features/publishing/presentation/viewmodels/public_note_viewmodel.dart';
import 'package:notes_go/features/settings/presentation/viewmodels/settings_viewmodel.dart';

import 'support/fakes.dart';

final ana = FakeUser('u1', email: 'ana@example.com', displayName: 'Ana');

/// Signed in with a profile and the notes loaded, inside a widget test.
Future<TestApp> _app(WidgetTester tester, {Map<String, Object?> data = const {}}) async {
  final app = (await tester.runAsync(() => TestApp.create(user: ana, data: {
        'users/u1/profile': {'name': 'Ana', 'username': 'ana', 'since': 1},
        ...data,
      })))!;
  app.watch(authStateProvider);
  app.watch(profileViewModelProvider);
  app.watch(settingsViewModelProvider);
  app.watch(notesViewModelProvider);
  for (var i = 0; i < 4; i++) {
    await tester.pump(Duration.zero);
  }
  return app;
}

void main() {
  testWidgets('typing autosaves after 600 ms; closing saves what is left', (tester) async {
    final app = await _app(tester);
    addTearDown(app.dispose);
    final draft = app.read(notesViewModelProvider.notifier).draft();
    final p = editorViewModelProvider(EditorArgs(draft: draft));
    final sub = app.container.listen(p, (_, _) {});
    final vm = app.read(p.notifier);

    vm.setText('Plan', 'Step one');
    expect(app.read(p).dirty, isTrue);
    await tester.pump(const Duration(milliseconds: 500));
    expect(app.mem.read('users/u1/notes/${draft.id}'), isNull, reason: 'still typing');
    await tester.pump(const Duration(milliseconds: 150));
    expect(app.mem.read('users/u1/notes/${draft.id}/title'), 'Plan');
    expect(app.read(p).persisted, isTrue);
    final nextColor = app.read(settingsViewModelProvider).nextColor;

    vm.setText('Plan', 'Step one\nStep two');
    sub.close(); // back button before the autosave
    await tester.pump(Duration.zero);
    await tester.pump(Duration.zero);
    expect(app.mem.read('users/u1/notes/${draft.id}/content'), 'Step one\nStep two');
    expect(app.read(settingsViewModelProvider).nextColor, nextColor, reason: 'only a new note moves the colour on');
  });

  testWidgets('a blank new note is never saved; pin on it does not save either', (tester) async {
    final app = await _app(tester);
    addTearDown(app.dispose);
    final draft = app.read(notesViewModelProvider.notifier).draft();
    final p = editorViewModelProvider(EditorArgs(draft: draft));
    final sub = app.container.listen(p, (_, _) {});
    app.read(p.notifier).togglePin();
    expect(app.read(p).note.pinned, isTrue);
    app.read(p.notifier).setText('  ', '');
    sub.close();
    await tester.pump(const Duration(seconds: 1));
    expect(app.mem.read('users/u1/notes'), isNull);
    expect(app.mem.writes, isEmpty);
  });

  testWidgets('a reminder on a blank new note saves it as "Reminder"', (tester) async {
    final app = await _app(tester);
    addTearDown(app.dispose);
    final draft = app.read(notesViewModelProvider.notifier).draft();
    final p = editorViewModelProvider(EditorArgs(draft: draft));
    final sub = app.container.listen(p, (_, _) {});
    addTearDown(sub.close);
    final when = DateTime.now().add(const Duration(days: 1));
    app.read(p.notifier).setReminder(draft.withReminder(when, repeat: 'weekly'));
    await tester.pump(Duration.zero);
    expect(app.mem.read('users/u1/notes/${draft.id}/title'), 'Reminder');
    expect(app.mem.read('users/u1/notes/${draft.id}/reminderRepeat'), 'weekly');
    expect(app.read(p).persisted, isTrue);
  });

  testWidgets('editing an existing note: meta changes save at once, touch rules as before', (tester) async {
    final app = await _app(tester, data: {
      'users/u1/notes/n1': {'title': 'Old', 'content': 'x', 'updatedAt': 100, 'folder': 'Work'},
    });
    addTearDown(app.dispose);
    final p = editorViewModelProvider(EditorArgs(noteId: 'n1'));
    final sub = app.container.listen(p, (_, _) {});
    addTearDown(sub.close);
    final vm = app.read(p.notifier);
    expect(app.read(p).persisted, isTrue);
    expect(vm.folders, ['Work']);

    expect(vm.togglePin(), isTrue);
    await tester.pump(Duration.zero);
    expect(app.mem.read('users/u1/notes/n1/pinned'), isTrue);
    expect(app.mem.read('users/u1/notes/n1/updatedAt'), 100, reason: 'pin does not touch');

    vm.addTag('#Ideas!');
    vm.addTag('ideas');
    await tester.pump(Duration.zero);
    expect(app.mem.read('users/u1/notes/n1/tags'), ['ideas']);
    expect(app.mem.read('users/u1/notes/n1/updatedAt') as int, greaterThan(100), reason: 'tags touch');

    vm.trash();
    await tester.pump(Duration.zero);
    expect(app.read(notesViewModelProvider).byId('n1')!.isTrashed, isTrue);
  });

  testWidgets('a template fills a blank note like typing', (tester) async {
    final app = await _app(tester);
    addTearDown(app.dispose);
    final draft = app.read(notesViewModelProvider.notifier).draft();
    final p = editorViewModelProvider(EditorArgs(draft: draft));
    final sub = app.container.listen(p, (_, _) {});
    addTearDown(sub.close);
    final t = noteTemplates.first;
    app.read(p.notifier).useTemplate(t);
    expect(app.read(p).note.title, isNotEmpty);
    await tester.pump(const Duration(milliseconds: 700));
    expect(app.mem.read('users/u1/notes/${draft.id}/title'), app.read(p).note.title);
  });

  testWidgets('a deleted note opens as missing and is never re-created', (tester) async {
    final app = await _app(tester);
    addTearDown(app.dispose);
    final p = editorViewModelProvider(EditorArgs(noteId: 'gone'));
    final sub = app.container.listen(p, (_, _) {});
    expect(app.read(p).missing, isTrue);
    app.read(p.notifier).setText('x', 'y');
    sub.close();
    await tester.pump(const Duration(seconds: 1));
    expect(app.mem.read('users/u1/notes/gone'), isNull);
  });

  testWidgets('username screen: a Create error stays when the name check comes back', (tester) async {
    final app = (await tester.runAsync(() => TestApp.create(user: ana)))!;
    addTearDown(app.dispose);
    app.watch(authStateProvider);
    await tester.pump(Duration.zero);
    final sub = app.container.listen(setupProfileViewModelProvider, (_, _) {});
    addTearDown(sub.close);
    final vm = app.read(setupProfileViewModelProvider.notifier);
    vm.setUsername('ana_new');
    app.mem.failWritesWith = Exception('offline');
    await vm.create(); // fails before the 450 ms check returns
    expect(app.read(setupProfileViewModelProvider).error, startsWith('Could not create your notebook'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(app.read(setupProfileViewModelProvider).free, isTrue);
    expect(app.read(setupProfileViewModelProvider).error, startsWith('Could not create your notebook'));
    vm.setUsername('ana_new2');
    expect(app.read(setupProfileViewModelProvider).error, isNull, reason: 'typing clears it');
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('public note: one view per reader, even one who leaves before it loads', (tester) async {
    final app = await _app(tester, data: {
      'publicNotes/bob/hi': {'title': 'Hi', 'content': 'there', 'visibility': 'public'},
      'publicNotes/ana/mine': {'title': 'Mine', 'content': 'x', 'visibility': 'public'},
    });
    addTearDown(app.dispose);

    // Slow connection: the reader goes back before the note arrives.
    app.mem.readDelay = const Duration(seconds: 2);
    final p = publicNoteViewModelProvider(PublicNoteArgs(username: 'bob', slug: 'hi'));
    final sub = app.container.listen(p, (_, _) {});
    sub.close();
    await tester.pump(Duration.zero);
    await tester.pump(Duration.zero);
    expect(app.container.exists(p), isFalse, reason: 'screen gone');
    await tester.pump(const Duration(seconds: 3));
    await tester.runAsync(() => settle());
    expect(app.mem.read('views/bob/hi'), 1);
    app.mem.readDelay = Duration.zero;

    // Same phone again: not counted twice.
    final again = publicNoteViewModelProvider(PublicNoteArgs(username: 'bob', slug: 'hi'));
    final sub2 = app.container.listen(again, (_, _) {});
    for (var i = 0; i < 4; i++) {
      await tester.pump(Duration.zero);
    }
    await tester.runAsync(() => settle());
    expect(app.read(again).note?.title, 'Hi');
    expect(app.mem.read('views/bob/hi'), 1);
    sub2.close();

    // The author's own reads never count.
    final mine = publicNoteViewModelProvider(PublicNoteArgs(username: 'ana', slug: 'mine'));
    final sub3 = app.container.listen(mine, (_, _) {});
    for (var i = 0; i < 4; i++) {
      await tester.pump(Duration.zero);
    }
    await tester.runAsync(() => settle());
    expect(app.mem.read('views/ana/mine'), isNull);
    sub3.close();
    await tester.pump(Duration.zero);
  });
}

