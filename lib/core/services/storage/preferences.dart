import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences, opened once in main() before the first frame so cached
/// settings are ready without a flash. null when the platform couldn't open
/// it. main.dart overrides this provider.
final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);
