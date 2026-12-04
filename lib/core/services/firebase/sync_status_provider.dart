import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database_service.dart';

/// Connection + writes still waiting to reach the server — the
/// "Synced" / "Saving…" / "Offline · 2" labels.
class SyncStatus {
  final bool connected;
  final int pending;
  const SyncStatus({this.connected = true, this.pending = 0});

  SyncStatus copyWith({bool? connected, int? pending}) =>
      SyncStatus(connected: connected ?? this.connected, pending: pending ?? this.pending);

  @override
  bool operator ==(Object other) => other is SyncStatus && other.connected == connected && other.pending == pending;

  @override
  int get hashCode => Object.hash(connected, pending);
}

class SyncStatusNotifier extends Notifier<SyncStatus> {
  @override
  SyncStatus build() {
    final db = ref.watch(databaseServiceProvider);
    void onPending() => state = state.copyWith(pending: db.pending.value);
    db.pending.addListener(onPending);
    final StreamSubscription<bool> sub = db.connected().listen((c) => state = state.copyWith(connected: c));
    ref.onDispose(() {
      db.pending.removeListener(onPending);
      sub.cancel();
    });
    return SyncStatus(pending: db.pending.value);
  }

  /// Drops and re-opens the connection so queued writes go out now.
  void syncNow() => ref.read(databaseServiceProvider).syncNow();
}

final syncStatusProvider = NotifierProvider<SyncStatusNotifier, SyncStatus>(SyncStatusNotifier.new);
