import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/ads/ads_service.dart';
import '../../../core/services/firebase/sync_status_provider.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/viewmodels/profile_viewmodel.dart';
import '../pro_provider.dart';

/// Keeps the banner in step with [proProvider] and the sign-in: hidden for
/// NotesGo Pro, loaded only once signed in with a @username. Listened from
/// main.dart for the life of the app.
final adsControllerProvider = Provider<void>((ref) {
  final pro = ref.watch(proProvider);
  final signedIn = ref.watch(authStateProvider.select((a) => a.value != null));
  final hasProfile = ref.watch(profileViewModelProvider.select((p) => !p.isLoading && p.value != null));
  // A change in the connection re-checks too (a banner that failed to load
  // may be tried again).
  ref.watch(syncStatusProvider.select((s) => s.connected));
  ref.read(adsServiceProvider).setAudience(pro: pro, signedIn: signedIn, hasProfile: hasProfile);
});
