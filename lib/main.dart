import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'config.dart';
import 'data/app_state.dart';
import 'firebase_options.dart';
import 'screens/auth_screen.dart';
import 'screens/public_note_screen.dart';
import 'screens/author_screen.dart';
import 'screens/editor_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/shell.dart';
import 'screens/splash_screen.dart';
import 'services/ads_service.dart';
import 'services/pro_service.dart';
import 'theme/ng_theme.dart';
import 'util/reminders.dart';
import 'widgets/common.dart';
import 'widgets/grain.dart';
import 'widgets/ui_scale.dart';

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
  runApp(NotesGoApp(setupError: setupError));
}

/// Web links: /@username and /@username/note-slug open the public reader.
({String user, String? slug})? _publicRoute() {
  if (!kIsWeb) return null;
  final m = RegExp(r'^/@([a-z0-9_]{3,20})(?:/([a-z0-9-]+))?/?$').firstMatch(Uri.base.path);
  if (m == null) return null;
  return (user: m.group(1)!, slug: m.group(2));
}

class NotesGoApp extends StatelessWidget {
  final String? setupError;
  const NotesGoApp({super.key, this.setupError});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.I,
      builder: (context, _) {
        final s = AppState.I.settings;
        final dark = AppState.I.darkOn;
        final c = AppState.I.palette;
        final font = AppState.I.titleFont;
        final route = _publicRoute();
        Widget home;
        if (setupError != null) {
          home = _SetupError(setupError!);
        } else if (route != null) {
          home = route.slug == null
              ? AuthorScreen(username: route.user, standalone: true)
              : PublicNoteScreen(username: route.user, slug: route.slug!, standalone: true);
        } else {
          home = const AuthGate();
        }
        return NgTheme(
          c: c,
          dark: dark,
          grain: s.grain,
          handTitles: font == 'hand',
          titleFont: font,
          child: MaterialApp(
            title: 'NotesGo',
            debugShowCheckedModeBanner: false,
            navigatorKey: ReminderService.navigatorKey,
            navigatorObservers: [AdsService.routeObserver],
            theme: ThemeData(
              useMaterial3: true,
              brightness: dark ? Brightness.dark : Brightness.light,
              scaffoldBackgroundColor: c.paper,
              colorScheme: ColorScheme.fromSeed(
                seedColor: Ng.rust,
                brightness: dark ? Brightness.dark : Brightness.light,
              ),
              textSelectionTheme: TextSelectionThemeData(
                cursorColor: c.rust,
                selectionColor: Ng.kraft.withValues(alpha: .45),
                selectionHandleColor: c.rust,
              ),
              splashFactory: NoSplash.splashFactory,
              highlightColor: Colors.transparent,
            ),
            // One fixed first page, so web links like /@user/slug don't get
            // split into several stacked routes.
            // Normal phone-app sizes everywhere; "Bigger text & buttons" in
            // Settings switches back to the design's full size. Tablets and
            // wide web windows keep the full size.
            builder: (context, child) {
              final wide = MediaQuery.of(context).size.shortestSide >= 600;
              final scale = s.largeLayout || wide ? 1.0 : kCompactScale;
              return Stack(children: [
                Positioned.fill(child: UiScale(scale: scale, child: child ?? const SizedBox())),
                // Banner ad (Notes screen only, never for Pro).
                BannerLayer(scale: scale),
              ]);
            },
            onGenerateInitialRoutes: (_) => [instantRoute<void>(home)],
            onGenerateRoute: (_) => instantRoute<void>(home),
          ),
        );
      },
    );
  }
}

/// Decides between splash, onboarding, log in, pick-a-username and the app.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _splashDone = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    // Let the splash finish its little moment, even when Firebase is fast.
    _t = Timer(SplashScreen.duration + const Duration(milliseconds: 250), () {
      if (mounted) setState(() => _splashDone = true);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.I,
      builder: (context, _) {
        final s = AppState.I;
        if (!_splashDone || !s.authReady) return const SplashScreen();
        if (s.user == null) return s.onboarded ? const AuthScreen() : const OnboardingScreen();
        if (!s.profileLoaded) return const SplashScreen();
        if (s.profile == null) return const SetupProfileScreen();
        return const Shell();
      },
    );
  }
}

class _SetupError extends StatelessWidget {
  final String error;
  const _SetupError(this.error);
  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    return Scaffold(
      body: Desk(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Logo(size: 46),
              const SizedBox(height: 18),
              HandTitle('Firebase isn’t connected yet', size: 28, color: c.ink),
              const SizedBox(height: 10),
              Text(
                'Run “flutterfire configure” in the project folder (see README.md), then restart the app.\n\n$error',
                style: T.sans(size: 14, color: c.pencil, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
