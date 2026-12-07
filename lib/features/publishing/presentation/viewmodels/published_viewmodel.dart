import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/data/models/profile.dart';
import '../../../auth/presentation/viewmodels/profile_viewmodel.dart';
import '../../../notes/data/models/note.dart';
import '../../../notes/presentation/viewmodels/notes_viewmodel.dart';
import '../../data/publishing_repository.dart';

/// Published tab: the visibility chip and live view counts.
class PublishedState {
  /// all | public | unlisted | locked
  final String filter;

  /// slug → views (shown to Pro).
  final Map<String, int> views;

  const PublishedState({this.filter = 'all', this.views = const {}});

  PublishedState copyWith({String? filter, Map<String, int>? views}) =>
      PublishedState(filter: filter ?? this.filter, views: views ?? this.views);
}

/// Publishing a note and managing what is published: publish (public or
/// unlisted, optionally behind a password), switch visibility, unpublish,
/// undo an unpublish. Used by the Published tab and the editor.
///
/// Changes go through [NotesViewModel.save], so they are optimistic and the
/// note and its public copy are written in one update.
class PublishedViewModel extends Notifier<PublishedState> {
  PublishingRepository get _repo => ref.read(publishingRepositoryProvider);
  NotesViewModel get _notes => ref.read(notesViewModelProvider.notifier);

  @override
  PublishedState build() {
    final username = ref.watch(profileViewModelProvider.select((p) => p.value?.username ?? ''));
    if (username.isNotEmpty) {
      final StreamSubscription<Map<String, int>> sub = ref
          .watch(publishingRepositoryProvider)
          .watchViewCounts(username)
          .listen((v) => state = state.copyWith(views: v), onError: (Object _) {});
      ref.onDispose(sub.cancel);
    }
    return const PublishedState();
  }

  /// Signed-in profile; null while loading or before a @username is picked.
  Profile? get _profile {
    final p = ref.read(profileViewModelProvider);
    return p.isLoading ? null : p.value;
  }

  void setFilter(String f) => state = state.copyWith(filter: f);

  /// Publishes [n] as public or unlisted, optionally behind a password.
  /// Returns the saved note (unchanged when there's no @username yet).
  Note publish(Note n, NoteVis vis, {String? password}) {
    if (_profile == null || vis == NoteVis.private) return n;
    var slug = n.slug;
    if (slug.isEmpty) {
      final taken = ref
          .read(notesViewModelProvider)
          .all
          .where((x) => x.id != n.id && x.slug.isNotEmpty)
          .map((x) => x.slug)
          .toSet();
      slug = PublishingRepository.uniqueSlug(n, taken);
    }
    return _notes.save(PublishingRepository.published(n, vis, slug: slug, password: password), touch: false);
  }

  /// Public (listed on the author page) ↔ unlisted (link only).
  void setVisibility(Note n, NoteVis vis) {
    if (!n.isPublished || vis == NoteVis.private) return;
    _notes.save(n.copyWith(visibility: vis), touch: false);
  }

  /// Makes [n] private again and turns its link off. Returns the private note.
  Note unpublish(Note n) {
    final off = _repo.removePublicCopy(_profile?.username ?? '', n.slug);
    return _notes.save(PublishingRepository.unpublished(n), touch: false, extra: off);
  }

  /// Re-publishes a note exactly as it was (used by Undo).
  void restorePublished(Note snapshot) => _notes.save(snapshot, touch: false);
}

final publishedViewModelProvider = NotifierProvider<PublishedViewModel, PublishedState>(PublishedViewModel.new);

/// Published notes (newest first) that pass the chosen chip.
final publishedListProvider = Provider<List<Note>>((ref) {
  final filter = ref.watch(publishedViewModelProvider.select((s) => s.filter));
  final all = ref.watch(notesViewModelProvider).published;
  return all.where((n) {
    switch (filter) {
      case 'public':
        return n.visibility == NoteVis.public;
      case 'unlisted':
        return n.visibility == NoteVis.unlisted;
      case 'locked':
        return n.locked;
    }
    return true;
  }).toList();
});
