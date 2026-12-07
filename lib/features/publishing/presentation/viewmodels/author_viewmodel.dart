import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/public_profile.dart';
import '../../data/public_links.dart';
import '../../data/publishing_repository.dart';

/// Public author page (@username): the writer's name, bio and public notes.
///
/// Loading while it's read; `null` when no one has that @username; an error
/// when it couldn't be read (offline).
class AuthorViewModel extends AsyncNotifier<PublicProfile?> {
  AuthorViewModel(this.username);

  final String username;

  /// The page's link without the scheme, e.g. notesgo.web.app/@ana.
  String get link => PublicLinks.profileLink(username);

  @override
  Future<PublicProfile?> build() => ref.watch(publishingRepositoryProvider).fetchProfile(username);
}

final authorViewModelProvider = AsyncNotifierProvider.autoDispose.family<AuthorViewModel, PublicProfile?, String>(
  AuthorViewModel.new,
  // Show "no connection" instead of retrying silently, as before.
  retry: (_, _) => null,
);
