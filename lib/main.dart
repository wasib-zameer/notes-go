import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/shell/shell_view.dart';
import 'core/services/ads/ads_service.dart';
import 'core/services/firebase/database_service.dart';
import 'core/services/storage/preferences.dart';
import 'data/app_container.dart';
import 'features/notes/data/reminders_controller.dart';
import 'features/notes/presentation/views/editor_view.dart';
import 'features/pro/data/ads_controller.dart';
import 'features/pro/presentation/viewmodels/pro_viewmodel.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();
  // Cached settings (theme, fonts…) are read from here on the first frame.
  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } catch (_) {}
  appContainer = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  String? setupError;
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    // Notes are written to the phone first and synced when online.
    DatabaseService.I.enablePersistence();
    // Reminders ring as local notifications on this phone. Listened (not
    // just read) so the controller and its note listeners stay active.
    final reminders = appContainer.listen(remindersControllerProvider, (_, _) {}).read();
    reminders.openNote = (id) => rootNavigatorKey.currentState?.push(instantRoute<void>(EditorView(noteId: id)));
    await reminders.init();
    // NotesGo Pro (Google Play) and banner ads — neither blocks the start.
    // Listened so the store listener and the ads/Pro link stay active.
    appContainer.listen(proViewModelProvider, (_, _) {});
    unawaited(appContainer.read(proViewModelProvider.notifier).init());
    AdsService.I.init();
    appContainer.listen(adsControllerProvider, (_, _) {});
  } catch (e) {
    setupError = '$e';
  }
  runApp(UncontrolledProviderScope(
    container: appContainer,
    child: NotesGoApp(setupError: setupError),
  ));
}
