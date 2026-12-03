import 'dart:async';

import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../screens/auth_screen.dart';
import '../screens/onboarding_screen.dart';
import '../screens/splash_screen.dart';
import 'shell/shell_view.dart';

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
