import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../notes/presentation/viewmodels/notes_viewmodel.dart';
import '../../../publishing/data/models/page_look.dart';
import '../../data/auth_repository.dart';
import '../../data/models/profile.dart';
import '../../data/profile_repository.dart';

/// The signed-in writer's profile, live from users/{uid}/profile.
///
/// Loading while it is being read after sign-in; `null` when signed out or
/// when the user hasn't picked a @username yet.
class ProfileViewModel extends StreamNotifier<Profile?> {
  ProfileRepository get _repo => ref.read(profileRepositoryProvider);

  @override
  Stream<Profile?> build() {
    final uid = ref.watch(authStateProvider.select((a) => a.value?.uid));
    if (uid == null) return Stream.value(null);
    return ref.watch(profileRepositoryProvider).watch(uid);
  }

  Iterable<String> _publishedSlugs() => ref
      .read(notesViewModelProvider)
      .all
      .where((n) => n.isPublished && n.slug.isNotEmpty && !n.isTrashed)
      .map((n) => n.slug);

  Iterable<String> _allSlugs() =>
      ref.read(notesViewModelProvider).all.where((n) => n.slug.isNotEmpty).map((n) => n.slug);

  /// Saves name + bio right away on screen, then to the account and to the
  /// public copies.
  void updateProfile({required String name, required String bio}) {
    final p = state.value;
    if (p == null) return;
    final next = p.copyWith(name: name.trim().isEmpty ? p.name : name.trim(), bio: bio.trim());
    state = AsyncData(next);
    _repo.saveNameAndBio(next, publishedSlugs: _publishedSlugs());
  }

  /// Public page look (Pro).
  void updateLook(PageLook look) {
    final p = state.value;
    if (p == null) return;
    state = AsyncData(p.copyWith(look: look));
    _repo.saveLook(p, look);
  }

  Future<void> signOut() => ref.read(authRepositoryProvider).signOut();

  /// Deletes every note, the public page and all links, then the account.
  /// Returns an error message, or null when done.
  Future<String?> deleteAccount() =>
      _repo.deleteAccount(username: state.value?.username ?? '', noteSlugs: _allSlugs());
}

final profileViewModelProvider = StreamNotifierProvider<ProfileViewModel, Profile?>(
  ProfileViewModel.new,
  // A read error shows the username setup, as before — no silent retries.
  retry: (_, _) => null,
);
