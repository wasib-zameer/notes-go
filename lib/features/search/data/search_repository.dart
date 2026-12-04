import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/firebase/database_service.dart';
import '../../../core/utils/parse.dart';

/// Recent searches, synced across devices: users/{uid}/recent  [search, …]
class SearchRepository {
  SearchRepository(this._db);

  final DatabaseService _db;

  static String _path(String uid) => 'users/$uid/recent';

  Stream<List<String>> watchRecent(String uid) =>
      _db.ref(_path(uid)).onValue.map((e) => asStringList(e.snapshot.value));

  void saveRecent(String uid, List<String> list) => _db.track(_db.ref(_path(uid)).set(list));
}

final searchRepositoryProvider = Provider<SearchRepository>((ref) => SearchRepository(ref.watch(databaseServiceProvider)));
