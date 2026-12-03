import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'billing_stub.dart' if (dart.library.io) 'billing_store.dart';
import 'billing_types.dart';

export 'billing_types.dart';

/// The app's one store connection for NotesGo Pro: Google Play / App Store
/// on phones, nothing on the web or desktop.
class BillingService implements ProStore {
  BillingService._(this._store);
  static final BillingService I = BillingService._(createProStore());

  final ProStore _store;

  @override
  Future<bool> isAvailable() => _store.isAvailable();

  @override
  Future<List<ProProduct>> loadProducts(Set<String> ids) => _store.loadProducts(ids);

  @override
  Future<bool> buy(ProProduct product) => _store.buy(product);

  @override
  Future<void> restore() => _store.restore();

  @override
  Stream<ProEvent> get events => _store.events;
}

final billingServiceProvider = Provider<BillingService>((ref) => BillingService.I);
