import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/text.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../notes/data/models/note.dart';
import '../../../notes/presentation/viewmodels/notes_viewmodel.dart';
import '../../data/search_repository.dart';

/// Search tab: the typed query, the visibility chip and recent searches.
class SearchState {
  final String query;

  /// all | private | public | fav
  final String filter;
  final List<String> recent;

  const SearchState({this.query = '', this.filter = 'all', this.recent = const []});

  SearchState copyWith({String? query, String? filter, List<String>? recent}) =>
      SearchState(query: query ?? this.query, filter: filter ?? this.filter, recent: recent ?? this.recent);

  /// Lower-cased, trimmed query used for matching.
  String get needle => query.trim().toLowerCase();
}

class SearchViewModel extends Notifier<SearchState> {
  String? _uid;

  @override
  SearchState build() {
    final uid = ref.watch(authStateProvider.select((a) => a.value?.uid));
    _uid = uid;
    if (uid == null) return const SearchState();
    final StreamSubscription<List<String>> sub =
        ref.watch(searchRepositoryProvider).watchRecent(uid).listen((r) => state = state.copyWith(recent: r));
    ref.onDispose(sub.cancel);
    return const SearchState();
  }

  void setQuery(String q) => state = state.copyWith(query: q);

  void setFilter(String f) => state = state.copyWith(filter: f);

  /// Keeps the last 6 searches (newest first, no duplicates).
  void addRecent(String q) {
    final t = q.trim();
    final uid = _uid;
    if (t.isEmpty || uid == null) return;
    final list = [t, ...state.recent.where((x) => x.toLowerCase() != t.toLowerCase())].take(6).toList();
    state = state.copyWith(recent: list);
    ref.read(searchRepositoryProvider).saveRecent(uid, list);
  }
}

final searchViewModelProvider = NotifierProvider<SearchViewModel, SearchState>(SearchViewModel.new);

/// Notes matching the query: words in the title, text, tags and folder, or
/// "#tag" for tags only. Empty while nothing is typed.
final searchResultsProvider = Provider<List<Note>>((ref) {
  final s = ref.watch(searchViewModelProvider);
  final needle = s.needle;
  if (needle.isEmpty) return const [];
  final notes = ref.watch(notesViewModelProvider).active;
  final tagNeedle = needle.startsWith('#') ? needle.substring(1) : null;
  bool passes(Note n) => switch (s.filter) {
        'private' => !n.isPublished,
        'public' => n.isPublished,
        'fav' => n.fav,
        _ => true,
      };
  return notes.where((n) {
    if (!passes(n)) return false;
    if (tagNeedle != null) return n.tags.any((t) => t.startsWith(tagNeedle));
    final hay = '${n.title} ${mdToPlain(n.content)} ${n.tags.join(' ')} ${n.folder}'.toLowerCase();
    return hay.contains(needle);
  }).toList();
});
