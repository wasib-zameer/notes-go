import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/app_config.dart';
import '../core/services/ads/ads_service.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/theme_provider.dart';
import '../core/widgets/common.dart';
import '../core/widgets/grain.dart';
import '../core/widgets/ui_scale.dart';
import '../features/publishing/presentation/views/author_view.dart';
import '../features/publishing/presentation/views/public_note_view.dart';
import '../features/settings/presentation/viewmodels/settings_viewmodel.dart';
import 'auth_gate.dart';
import 'shell/shell_view.dart';

/// The app's one navigator, so a tapped reminder can open its note from
/// anywhere (see main.dart).
final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Web links: /@username and /@username/note-slug open the public reader.
({String user, String? slug})? _publicRoute() {
  if (!kIsWeb) return null;
  final m = RegExp(r'^/@([a-z0-9_]{3,20})(?:/([a-z0-9-]+))?/?$').firstMatch(Uri.base.path);
  if (m == null) return null;
  return (user: m.group(1)!, slug: m.group(2));
}

class NotesGoApp extends ConsumerWidget {
  final String? setupError;
  const NotesGoApp({super.key, this.setupError});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final largeLayout = ref.watch(settingsViewModelProvider.select((s) => s.largeLayout));
    final dark = theme.dark;
    final c = theme.palette;
    final route = _publicRoute();
    Widget home;
    if (setupError != null) {
      home = _SetupError(setupError!);
    } else if (route != null) {
      home = route.slug == null
          ? AuthorView(username: route.user, standalone: true)
          : PublicNoteView(username: route.user, slug: route.slug!, standalone: true);
    } else {
      home = const AuthGate();
    }
    return NgTheme(
      c: c,
      dark: dark,
      grain: theme.grain,
      handTitles: theme.handTitles,
      titleFont: theme.titleFont,
      cardStyle: theme.cardStyle,
      child: MaterialApp(
        title: 'NotesGo',
        debugShowCheckedModeBanner: false,
        navigatorKey: rootNavigatorKey,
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
          final scale = largeLayout || wide ? 1.0 : kCompactScale;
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
