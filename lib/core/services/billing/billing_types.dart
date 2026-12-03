/// Store-agnostic pieces for NotesGo Pro billing. The real Google Play /
/// App Store code lives in billing_store.dart; the web gets billing_stub.dart.
class ProProduct {
  final String id;
  final String title;
  final String price;
  final Object? raw; // the store's own product object, used to buy
  const ProProduct({required this.id, required this.title, required this.price, this.raw});
}

enum ProEventKind { active, pending, error, canceled }

class ProEvent {
  final ProEventKind kind;
  final String productId;
  final String? message;
  const ProEvent(this.kind, this.productId, [this.message]);
}

abstract class ProStore {
  Future<bool> isAvailable();
  Future<List<ProProduct>> loadProducts(Set<String> ids);
  Future<bool> buy(ProProduct product);
  Future<void> restore();
  Stream<ProEvent> get events;
}
