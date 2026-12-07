import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/app_config.dart';
import '../../../core/services/billing/billing_service.dart';
import '../../../core/services/firebase/database_service.dart';
import '../../../core/services/storage/preferences.dart';
import 'models/entitlement.dart';

/// NotesGo Pro data: the store (Google Play / App Store), the copy kept on
/// this phone so Pro survives offline starts, and the account record at
/// users/{uid}/pro {active, product, checkedAt}.
class EntitlementRepository {
  EntitlementRepository(this._db, this._prefs, this._store);

  final DatabaseService _db;
  final SharedPreferences? _prefs;
  final ProStore _store;

  // ─────────────────────────── on this phone ───────────────────────────

  /// What this phone knew last time (nothing on a fresh install).
  Entitlement loadCached() {
    final p = _prefs;
    if (p == null) return const Entitlement();
    try {
      return Entitlement(
        store: p.getBool('ng.pro') ?? false,
        product: p.getString('ng.proProduct') ?? '',
        debug: p.getBool('ng.proDebug') ?? false,
      );
    } catch (_) {
      return const Entitlement();
    }
  }

  void cacheStore(bool active, String product) {
    _prefs?.setBool('ng.pro', active);
    _prefs?.setString('ng.proProduct', product);
  }

  void cacheDebug(bool on) => _prefs?.setBool('ng.proDebug', on);

  /// Pro given for free to the accounts listed in [kProGrantEmails].
  bool isGranted(String? email) => kProGrantEmails.contains((email ?? '').trim().toLowerCase());

  // ─────────────────────────── account ───────────────────────────

  /// Records the store state on the account (users/{uid}/pro).
  void saveToAccount(String uid, {required bool active, required String product}) {
    _db.track(_db.ref('users/$uid/pro').set({
      'active': active,
      'product': product,
      'checkedAt': DateTime.now().millisecondsSinceEpoch,
    }));
  }

  // ─────────────────────────── store ───────────────────────────

  Future<bool> isAvailable() => _store.isAvailable();

  Future<List<ProProduct>> loadProducts(Set<String> ids) => _store.loadProducts(ids);

  /// Starts a purchase; false when the store didn't open it.
  Future<bool> buy(ProProduct product) => _store.buy(product);

  /// Asks the store to replay what this account owns (answers on [events]).
  Future<void> restore() => _store.restore();

  Stream<ProEvent> get events => _store.events;
}

final entitlementRepositoryProvider = Provider<EntitlementRepository>((ref) => EntitlementRepository(
      ref.watch(databaseServiceProvider),
      ref.watch(sharedPreferencesProvider),
      ref.watch(billingServiceProvider),
    ));
