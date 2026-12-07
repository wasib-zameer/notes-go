import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/services/billing/billing_types.dart';
import '../../../../core/services/firebase/sync_status_provider.dart';
import '../../data/entitlement_repository.dart';
import '../../pro_provider.dart';

/// The Pro screen's state: store availability, prices, purchase progress.
class ProState {
  final bool available;
  final bool loading;
  final bool busy;
  final List<ProProduct> products;
  final String? message;

  const ProState({
    this.available = false,
    this.loading = false,
    this.busy = false,
    this.products = const [],
    this.message,
  });

  static const _keep = Object();

  ProState copyWith({
    bool? available,
    bool? loading,
    bool? busy,
    List<ProProduct>? products,
    Object? message = _keep,
  }) =>
      ProState(
        available: available ?? this.available,
        loading: loading ?? this.loading,
        busy: busy ?? this.busy,
        products: products ?? this.products,
        message: identical(message, _keep) ? this.message : message as String?,
      );
}

/// NotesGo Pro: loads prices from Google Play, buys, restores, and keeps
/// store Pro ([entitlementProvider]) in step with what the store says this
/// account owns. Started once from main.dart and kept alive for the app.
class ProViewModel extends Notifier<ProState> {
  EntitlementRepository get _repo => ref.read(entitlementRepositoryProvider);

  StreamSubscription<ProEvent>? _sub;
  bool _started = false;
  bool _sawActive = false;
  bool _connected = true;

  static const _order = [kProYearly, kProMonthly, kProLifetime];

  @override
  ProState build() {
    // Pro checks never revoke while offline.
    ref.listen<bool>(syncStatusProvider.select((s) => s.connected), (_, c) => _connected = c,
        fireImmediately: true);
    ref.onDispose(() => _sub?.cancel());
    return const ProState();
  }

  Future<void> init() async {
    if (_started) return;
    _started = true;
    _sub = _repo.events.listen(_onEvent);
    final available = await _repo.isAvailable();
    state = state.copyWith(available: available);
    if (!available) return;
    await loadProducts();
    unawaited(_verify());
  }

  Future<void> loadProducts() async {
    if (!state.available) return;
    state = state.copyWith(loading: true);
    try {
      final list = await _repo.loadProducts(kProProducts);
      list.sort((a, b) => _order.indexOf(a.id).compareTo(_order.indexOf(b.id)));
      state = state.copyWith(products: list);
    } catch (e) {
      state = state.copyWith(message: 'Couldn’t load prices. Check your connection.');
      debugPrint('NotesGo: product query failed: $e');
    }
    state = state.copyWith(loading: false);
  }

  /// On start: ask the store what this account owns. If the store answers
  /// and Pro isn't there any more (subscription ended), switch Pro off.
  /// If the store can't be reached (offline), keep the last known state.
  Future<void> _verify() async {
    _sawActive = false;
    try {
      await _repo.restore();
    } catch (_) {
      return;
    }
    await Future<void>.delayed(const Duration(seconds: 6));
    // Offline, Play can answer with nothing — never take Pro away then.
    if (!_connected) return;
    if (!_sawActive && ref.read(entitlementProvider).store) {
      ref.read(entitlementProvider.notifier).setStore(false);
    }
  }

  void _onEvent(ProEvent e) {
    switch (e.kind) {
      case ProEventKind.active:
        _sawActive = true;
        state = state.copyWith(busy: false, message: null);
        ref.read(entitlementProvider.notifier).setStore(true, product: e.productId);
        break;
      case ProEventKind.pending:
        state = state.copyWith(message: 'Payment pending — Pro turns on as soon as it goes through.');
        break;
      case ProEventKind.error:
        state = state.copyWith(busy: false, message: e.message ?? 'The purchase didn’t go through.');
        break;
      case ProEventKind.canceled:
        state = state.copyWith(busy: false, message: null);
        break;
    }
  }

  Future<void> buy(ProProduct p) async {
    state = state.copyWith(busy: true, message: null);
    try {
      final started = await _repo.buy(p);
      if (!started) state = state.copyWith(busy: false);
    } catch (e) {
      state = state.copyWith(busy: false, message: 'Couldn’t start the purchase: $e');
    }
  }

  /// "Restore purchase" button.
  Future<void> restore() async {
    _sawActive = false;
    state = state.copyWith(busy: true, message: null);
    try {
      await _repo.restore();
      await Future<void>.delayed(const Duration(seconds: 4));
      if (!_sawActive) state = state.copyWith(message: 'No NotesGo Pro purchase found on this Google account.');
    } catch (e) {
      state = state.copyWith(message: 'Couldn’t reach Google Play. Try again when you’re online.');
    }
    state = state.copyWith(busy: false);
  }
}

final proViewModelProvider = NotifierProvider<ProViewModel, ProState>(ProViewModel.new);
