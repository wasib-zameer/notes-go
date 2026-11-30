import 'billing_types.dart';

/// Web / unsupported platforms: no purchases.
ProStore createProStore() => _NoStore();

class _NoStore implements ProStore {
  @override
  Future<bool> isAvailable() async => false;
  @override
  Future<List<ProProduct>> loadProducts(Set<String> ids) async => const [];
  @override
  Future<bool> buy(ProProduct product) async => false;
  @override
  Future<void> restore() async {}
  @override
  Stream<ProEvent> get events => const Stream<ProEvent>.empty();
}
