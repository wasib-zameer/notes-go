import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/data/auth_repository.dart';
import '../auth/presentation/viewmodels/profile_viewmodel.dart';
import '../publishing/data/models/page_look.dart';
import 'data/entitlement_repository.dart';
import 'data/models/entitlement.dart';

/// Store Pro + debug pretend-Pro, kept on this phone and on the account.
class EntitlementNotifier extends Notifier<Entitlement> {
  EntitlementRepository get _repo => ref.read(entitlementRepositoryProvider);

  String? get _uid => ref.read(authStateProvider).value?.uid;

  @override
  Entitlement build() {
    final repo = ref.watch(entitlementRepositoryProvider);
    final cached = repo.loadCached();
    // On sign-in (and at start when already signed in), put this phone's
    // store Pro on the account. At start it runs just after build: the
    // write counts as a pending sync, and a provider must not change other
    // providers while it is being built.
    final uid = _uid;
    if (uid != null && cached.store) {
      Future.microtask(() => repo.saveToAccount(uid, active: true, product: cached.product));
    }
    ref.listen<String?>(authStateProvider.select((a) => a.value?.uid), (_, uid) {
      if (uid != null && state.store) _repo.saveToAccount(uid, active: true, product: state.product);
    });
    return cached;
  }

  /// What the store says this account owns.
  void setStore(bool active, {String product = ''}) {
    final s = state;
    if (s.store == active && (!active || product == s.product)) return;
    final next = s.copyWith(store: active, product: active ? product : '');
    state = next;
    _repo.cacheStore(next.store, next.product);
    final uid = _uid;
    if (uid != null) _repo.saveToAccount(uid, active: next.store, product: next.product);
    // Pro ended: public pages go back to the free look.
    final p = ref.read(profileViewModelProvider);
    final profile = p.isLoading ? null : p.value;
    if (!active && profile != null && !profile.look.isDefault) {
      ref.read(profileViewModelProvider.notifier).updateLook(const PageLook());
    }
  }

  /// Debug builds only.
  void setDebug(bool on) {
    state = state.copyWith(debug: on);
    _repo.cacheDebug(on);
  }
}

final entitlementProvider = NotifierProvider<EntitlementNotifier, Entitlement>(EntitlementNotifier.new);

/// Is NotesGo Pro on? Store purchase **or** granted email (kProGrantEmails)
/// **or** debug pretend-Pro. The one source of truth for every Pro gate and
/// for hiding ads.
final proProvider = Provider<bool>((ref) {
  final e = ref.watch(entitlementProvider);
  final email = ref.watch(authStateProvider.select((a) => a.value?.email));
  return e.store || ref.watch(entitlementRepositoryProvider).isGranted(email) || (kDebugMode && e.debug);
});
