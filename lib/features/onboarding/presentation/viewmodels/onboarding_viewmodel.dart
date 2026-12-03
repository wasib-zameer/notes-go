import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/onboarding_repository.dart';

/// true once this phone has seen (or skipped) the onboarding pages.
class OnboardingViewModel extends Notifier<bool> {
  @override
  bool build() => ref.read(onboardingRepositoryProvider).seen;

  void finish() {
    state = true;
    ref.read(onboardingRepositoryProvider).markSeen();
  }
}

final onboardingViewModelProvider = NotifierProvider<OnboardingViewModel, bool>(OnboardingViewModel.new);
