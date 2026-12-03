import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Temporary bridge while the refactor is in progress (Phases 3–8): the one
/// ProviderContainer the app runs on, so the old [AppState] singleton can read
/// Riverpod state (e.g. settings) without a BuildContext.
///
/// main.dart creates it and hands it to `UncontrolledProviderScope`.
/// Deleted together with AppState in Phase 8.
late final ProviderContainer appContainer;
