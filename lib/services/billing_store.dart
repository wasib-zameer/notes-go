import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'billing_types.dart';

/// Google Play Billing / App Store through the official in_app_purchase plugin.
ProStore createProStore() {
  final supported = defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;
  return supported ? _PlayStore() : _Unsupported();
}

class _PlayStore implements ProStore {
  final _iap = InAppPurchase.instance;
  final _events = StreamController<ProEvent>.broadcast();
  StreamSubscription<List<PurchaseDetails>>? _sub;

  _PlayStore() {
    _sub = _iap.purchaseStream.listen(_onPurchases, onError: (Object e) {
      _events.add(ProEvent(ProEventKind.error, '', '$e'));
    });
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      final st = p.status;
      if (st == PurchaseStatus.pending) {
        _events.add(ProEvent(ProEventKind.pending, p.productID));
      } else if (st == PurchaseStatus.purchased || st == PurchaseStatus.restored) {
        _events.add(ProEvent(ProEventKind.active, p.productID));
      } else if (st == PurchaseStatus.canceled) {
        _events.add(ProEvent(ProEventKind.canceled, p.productID));
      } else {
        _events.add(ProEvent(ProEventKind.error, p.productID, p.error?.message));
      }
      // Google refunds purchases that are never acknowledged — always complete.
      if (p.pendingCompletePurchase) {
        try {
          await _iap.completePurchase(p);
        } catch (e) {
          debugPrint('NotesGo: completePurchase failed: $e');
        }
      }
    }
  }

  @override
  Future<bool> isAvailable() async {
    try {
      return await _iap.isAvailable();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<ProProduct>> loadProducts(Set<String> ids) async {
    final res = await _iap.queryProductDetails(ids);
    final seen = <String>{};
    final out = <ProProduct>[];
    for (final d in res.productDetails) {
      // A subscription can come back once per offer — keep the first.
      if (!seen.add(d.id)) continue;
      out.add(ProProduct(id: d.id, title: d.title, price: d.price, raw: d));
    }
    return out;
  }

  @override
  Future<bool> buy(ProProduct product) async {
    final d = product.raw;
    if (d is! ProductDetails) return false;
    // Subscriptions and the lifetime unlock are both "non-consumable" here.
    return _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: d));
  }

  @override
  Future<void> restore() => _iap.restorePurchases();

  @override
  Stream<ProEvent> get events => _events.stream;

  void dispose() {
    _sub?.cancel();
    _events.close();
  }
}

class _Unsupported implements ProStore {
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
