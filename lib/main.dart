import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'app/app.dart';
import 'app/shell/shell_view.dart';
import 'core/services/ads/ads_service.dart';
import 'data/app_state.dart';
import 'firebase_options.dart';
import 'screens/editor_screen.dart';
import 'services/pro_service.dart';
import 'util/reminders.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();
  String? setupError;
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    if (!kIsWeb) {
      // Notes are written to the phone first and synced when online.
      FirebaseDatabase.instance.setPersistenceEnabled(true);
      FirebaseDatabase.instance.setPersistenceCacheSizeBytes(50 * 1024 * 1024);
    }
    await AppState.I.init();
    // Reminders ring as local notifications on this phone.
    ReminderService.I.openNote = (id) => ReminderService.navigatorKey.currentState
        ?.push(instantRoute<void>(EditorScreen(noteId: id)));
    await ReminderService.I.init();
    // NotesGo Pro (Google Play) and banner ads — neither blocks the start.
    unawaited(ProService.I.init());
    AdsService.I.init();
  } catch (e) {
    setupError = '$e';
  }
  runApp(ProviderScope(child: NotesGoApp(setupError: setupError)));
}
