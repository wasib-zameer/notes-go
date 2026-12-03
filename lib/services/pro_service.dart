import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/config/app_config.dart';
import '../data/app_state.dart';
import '../core/services/billing/billing_stub.dart' if (dart.library.io) '../core/services/billing/billing_store.dart';
import '../core/services/billing/billing_types.dart';

/// NotesGo Pro: loads prices from Google Play, buys, restores, and keeps
/// [AppState.pro] in step with what the store says this account owns.
class ProService extends ChangeNotifier {
  ProService._();
  static final ProService I = ProService._();

  final ProStore _store = createProStore();
  StreamSubscription<ProEvent>? _sub;

  bool available = false;
  bool loading = false;
  bool busy = false;
  bool _started = false;
  List<ProProduct> products = [];
  String? message;
  bool _sawActive = false;

  static const _order = [kProYearly, kProMonthly, kProLifetime];

  Future<void> init() async {
    if (_started) return;
    _started = true;
    _sub = _store.events.listen(_onEvent);
    available = await _store.isAvailable();
    notifyListeners();
    if (!available) return;
    await loadProducts();
    unawaited(_verify());
  }

  Future<void> loadProducts() async {
    if (!available) return;
    loading = true;
    notifyListeners();
    try {
      final list = await _store.loadProducts(kProProducts);
      list.sort((a, b) => _order.indexOf(a.id).compareTo(_order.indexOf(b.id)));
      products = list;
    } catch (e) {
      message = 'Couldn’t load prices. Check your connection.';
      debugPrint('NotesGo: product query failed: $e');
    }
    loading = false;
    notifyListeners();
  }

  /// On start: ask the store what this account owns. If the store answers
  /// and Pro isn't there any more (subscription ended), switch Pro off.
  /// If the store can't be reached (offline), keep the last known state.
  Future<void> _verify() async {
    _sawActive = false;
    try {
      await _store.restore();
    } catch (_) {
      return;
    }
    await Future<void>.delayed(const Duration(seconds: 6));
    // Offline, Play can answer with nothing — never take Pro away then.
    if (!AppState.I.connected) return;
    if (!_sawActive && AppState.I.proStore) AppState.I.setPro(false);
  }

  void _onEvent(ProEvent e) {
    switch (e.kind) {
      case ProEventKind.active:
        _sawActive = true;
        busy = false;
        message = null;
        AppState.I.setPro(true, product: e.productId);
        break;
      case ProEventKind.pending:
        message = 'Payment pending — Pro turns on as soon as it goes through.';
        break;
      case ProEventKind.error:
        busy = false;
        message = e.message ?? 'The purchase didn’t go through.';
        break;
      case ProEventKind.canceled:
        busy = false;
        message = null;
        break;
    }
    notifyListeners();
  }

  Future<void> buy(ProProduct p) async {
    busy = true;
    message = null;
    notifyListeners();
    try {
      final started = await _store.buy(p);
      if (!started) busy = false;
    } catch (e) {
      busy = false;
      message = 'Couldn’t start the purchase: $e';
    }
    notifyListeners();
  }

  /// "Restore purchase" button.
  Future<void> restore() async {
    busy = true;
    message = null;
    _sawActive = false;
    notifyListeners();
    try {
      await _store.restore();
      await Future<void>.delayed(const Duration(seconds: 4));
      if (!_sawActive) message = 'No NotesGo Pro purchase found on this Google account.';
    } catch (e) {
      message = 'Couldn’t reach Google Play. Try again when you’re online.';
    }
    busy = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
