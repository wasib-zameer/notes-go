import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/firebase/database_service.dart';
import '../../../core/services/storage/preferences.dart';
import '../../../data/models.dart' show asMap;
import 'models/app_settings.dart';

/// Settings in the Realtime Database (users/{uid}/settings) plus the copy
/// kept in SharedPreferences so the theme is right on the very first frame.
class SettingsRepository {
  SettingsRepository(this._db, this._prefs);

  final DatabaseService _db;
  final SharedPreferences? _prefs;

  static String _path(String uid) => 'users/$uid/settings';

  /// The settings saved on this phone last time (defaults on a fresh install).
  AppSettings loadCached() {
    final p = _prefs;
    if (p == null) return const AppSettings();
    try {
      return AppSettings(
        dark: p.getBool('ng.dark') ?? false,
        grain: p.getBool('ng.grain') ?? true,
        handTitles: p.getBool('ng.hand') ?? true,
        keepOffline: p.getBool('ng.offline') ?? true,
        gridView: p.getBool('ng.grid') ?? true,
        largeLayout: p.getBool('ng.large') ?? false,
        desk: p.getString('ng.desk') ?? 'paper',
        titleFont: p.getString('ng.font') ?? ((p.getBool('ng.hand') ?? true) ? 'hand' : 'sans'),
        cardStyle: p.getString('ng.card') ?? 'scrapbook',
      );
    } catch (_) {
      return const AppSettings();
    }
  }

  /// Keeps the look on this phone for the next start.
  void cache(AppSettings s) {
    final p = _prefs;
    if (p == null) return;
    p.setBool('ng.dark', s.dark);
    p.setBool('ng.grain', s.grain);
    p.setBool('ng.hand', s.handTitles);
    p.setBool('ng.offline', s.keepOffline);
    p.setBool('ng.grid', s.gridView);
    p.setBool('ng.large', s.largeLayout);
    p.setString('ng.desk', s.desk);
    p.setString('ng.font', s.titleFont);
    p.setString('ng.card', s.cardStyle);
  }

  /// Live settings for [uid]; only emits when the node exists.
  Stream<AppSettings> watch(String uid) => _db
      .ref(_path(uid))
      .onValue
      .where((e) => e.snapshot.exists)
      .map((e) => AppSettings.fromMap(asMap(e.snapshot.value)));

  /// Saves [s] (queued on the phone while offline, counted as a pending write).
  void save(String uid, AppSettings s) => _db.track(_db.ref(_path(uid)).update(s.toMap()));

  /// "Keep all notes on this phone": keeps users/{uid}/notes synced offline.
  void keepNotesOffline(String uid, bool on) => _db.keepSynced('users/$uid/notes', on);
}

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(databaseServiceProvider), ref.watch(sharedPreferencesProvider)),
);
