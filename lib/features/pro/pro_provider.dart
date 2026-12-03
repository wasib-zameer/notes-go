import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/app_state.dart';

/// Is NotesGo Pro on (store purchase, granted email or debug pretend-Pro)?
///
/// For now this mirrors the existing source, `AppState.I.pro`, so Riverpod
/// widgets (theme, Themes & style) update when Pro changes. Phase 7 replaces
/// the body with EntitlementRepository; readers keep watching this provider.
final proProvider = NotifierProvider<_ProFromAppState, bool>(_ProFromAppState.new);

class _ProFromAppState extends Notifier<bool> {
  @override
  bool build() {
    void sync() => state = AppState.I.pro;
    AppState.I.addListener(sync);
    ref.onDispose(() => AppState.I.removeListener(sync));
    return AppState.I.pro;
  }
}
