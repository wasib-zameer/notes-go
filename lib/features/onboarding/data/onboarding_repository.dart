import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/storage/preferences.dart';

/// "Has this phone seen the onboarding pages?" — kept in SharedPreferences.
class OnboardingRepository {
  OnboardingRepository(this._prefs);

  final SharedPreferences? _prefs;

  static const _key = 'ng.onboarded';

  /// Skips onboarding when the phone's storage can't be read.
  bool get seen {
    final p = _prefs;
    if (p == null) return true;
    try {
      return p.getBool(_key) ?? false;
    } catch (_) {
      return true;
    }
  }

  void markSeen() => _prefs?.setBool(_key, true);
}

final onboardingRepositoryProvider =
    Provider<OnboardingRepository>((ref) => OnboardingRepository(ref.watch(sharedPreferencesProvider)));
