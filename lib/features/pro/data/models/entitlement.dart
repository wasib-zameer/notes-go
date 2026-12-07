/// What this phone knows about NotesGo Pro, apart from granted emails.
class Entitlement {
  /// NotesGo Pro, as confirmed by Google Play on this phone.
  final bool store;

  /// The product that unlocked it ('' when [store] is off).
  final String product;

  /// Debug builds only: pretend to be Pro to test the features.
  final bool debug;

  const Entitlement({this.store = false, this.product = '', this.debug = false});

  Entitlement copyWith({bool? store, String? product, bool? debug}) => Entitlement(
        store: store ?? this.store,
        product: product ?? this.product,
        debug: debug ?? this.debug,
      );

  @override
  bool operator ==(Object other) =>
      other is Entitlement && other.store == store && other.product == product && other.debug == debug;

  @override
  int get hashCode => Object.hash(store, product, debug);
}
