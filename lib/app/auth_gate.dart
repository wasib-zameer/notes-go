import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/data/auth_repository.dart';
import '../features/auth/presentation/viewmodels/profile_viewmodel.dart';
import '../features/auth/presentation/views/login_view.dart';
import '../features/auth/presentation/views/setup_profile_view.dart';
import '../features/onboarding/presentation/viewmodels/onboarding_viewmodel.dart';
import '../features/onboarding/presentation/views/onboarding_view.dart';
import '../features/onboarding/presentation/views/splash_view.dart';
import 'shell/shell_view.dart';

/// Decides between splash, onboarding, log in, pick-a-username and the app.
class AuthGate extends ConsumerStatefulWidget {
  const AuthGate({super.key});
  @override
  ConsumerState<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends ConsumerState<AuthGate> {
  bool _splashDone = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    // Let the splash finish its little moment, even when Firebase is fast.
    _t = Timer(SplashView.duration + const Duration(milliseconds: 250), () {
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
    final auth = ref.watch(authStateProvider);
    if (!_splashDone || !auth.hasValue) return const SplashView();
    if (auth.value == null) {
      return ref.watch(onboardingViewModelProvider) ? const LoginView() : const OnboardingView();
    }
    final profile = ref.watch(profileViewModelProvider);
    if (profile.isLoading) return const SplashView();
    if (profile.value == null) return const SetupProfileView();
    return const Shell();
  }
}
