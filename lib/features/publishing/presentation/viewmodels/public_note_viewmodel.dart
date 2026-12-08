import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../auth/data/models/profile.dart';
import '../../../auth/presentation/viewmodels/profile_viewmodel.dart';
import '../../../notes/data/models/note.dart';
import '../../data/models/page_look.dart';
import '../../data/models/public_note.dart';
import '../../data/public_links.dart';
import '../../data/publishing_repository.dart';

/// What the reader opens: @[username]/[slug]. Pass [ownerNote] for the
/// owner's "Preview" (latest text, even when it's locked; no view counted).
///
/// Compared by identity on purpose: every reader screen gets its own
/// view-model.
class PublicNoteArgs {
  final String username;
  final String slug;
  final Note? ownerNote;
  PublicNoteArgs({required this.username, required this.slug, this.ownerNote});
}

class PublicNoteState {
  final PublicNote? note;
  final bool loading;
  final bool unlocking;

  /// Set when the note couldn't be read (offline).
  final String? error;

  /// Text size: 0 small, 1 medium, 2 large.
  final int size;

  /// Public notes on the author's page; -1 until it is read.
  final int publicCount;

  /// The writer's page look (Pro); null = the reader's own theme.
  final PageLook? look;

  const PublicNoteState({
    this.note,
    this.loading = true,
    this.unlocking = false,
    this.error,
    this.size = 0,
    this.publicCount = -1,
    this.look,
  });

  PublicNoteState copyWith({
    PublicNote? note,
    bool? loading,
    bool? unlocking,
    String? error,
    int? size,
    int? publicCount,
    PageLook? look,
  }) =>
      PublicNoteState(
        note: note ?? this.note,
        loading: loading ?? this.loading,
        unlocking: unlocking ?? this.unlocking,
        error: error ?? this.error,
        size: size ?? this.size,
        publicCount: publicCount ?? this.publicCount,
        look: look ?? this.look,
      );
}

/// Reader view of a published note: loads it (and the author's page for the
/// look and the "More from" count), unlocks password notes, counts one view
/// per reader, and builds the share and report links.
class PublicNoteViewModel extends Notifier<PublicNoteState> {
  PublicNoteViewModel(this.args);

  final PublicNoteArgs args;

  bool _counted = false;

  PublishingRepository get _repo => ref.read(publishingRepositoryProvider);

  /// Signed-in profile; null while loading, signed out or before a @username.
  Profile? get _me {
    final p = ref.read(profileViewModelProvider);
    return p.isLoading ? null : p.value;
  }

  /// The link without the scheme, e.g. notesgo.web.app/@ana/my-note.
  String get link => PublicLinks.noteLink(args.username, args.slug);

  String get authorLink => PublicLinks.profileLink(args.username);

  @override
  PublicNoteState build() {
    final own = args.ownerNote;
    var initial = const PublicNoteState();
    if (own != null) {
      final me = _me;
      initial = PublicNoteState(
        loading: false,
        note: PublicNote.preview(own,
            username: args.username, slug: args.slug, authorName: me?.name ?? args.username),
        look: me?.look,
      );
    }
    _load();
    return initial;
  }

  Future<void> _load() async {
    if (args.ownerNote == null) {
      // Read before the await: a reader who goes back before the note
      // arrives is still counted, as before.
      final repo = _repo;
      final me = _me?.username ?? '';
      try {
        final n = await repo.fetchNote(args.username, args.slug);
        if (n != null && !n.locked && !_counted) {
          _counted = true;
          repo.recordView(args.username, args.slug, me: me);
        }
        if (!ref.mounted) return;
        state = PublicNoteState(note: n, loading: false, size: state.size);
      } catch (_) {
        if (!ref.mounted) return;
        state = state.copyWith(loading: false, error: 'Couldn’t load this note. Check your connection.');
      }
    }
    try {
      final p = await _repo.fetchProfile(args.username);
      if (!ref.mounted || p == null) return;
      // The owner's preview keeps the look from their own profile.
      state = state.copyWith(publicCount: p.notes.length, look: args.ownerNote == null ? p.look : null);
    } catch (_) {}
  }

  /// One view per reader (never the author's own, never the owner preview).
  void _countView() {
    if (_counted || args.ownerNote != null) return;
    _counted = true;
    _repo.recordView(args.username, args.slug, me: _me?.username ?? '');
  }

  /// Small → medium → large → small.
  void cycleSize() => state = state.copyWith(size: (state.size + 1) % 3);

  /// Opens a password note. true = unlocked, false = wrong password (or
  /// offline), null = nothing to do.
  Future<bool?> unlock(String password) async {
    final n = state.note;
    if (n == null || password.isEmpty) return null;
    state = state.copyWith(unlocking: true);
    String? content;
    try {
      content = await _repo.unlock(args.username, args.slug, password);
    } catch (_) {}
    if (!ref.mounted) return null;
    state = state.copyWith(unlocking: false, note: content == null ? null : n.withContent(content));
    if (content == null) return false;
    _countView();
    return true;
  }

  /// An email to us with the note's link filled in (UGC reporting).
  Uri get reportUri => Uri(
        scheme: 'mailto',
        path: kSupportEmail,
        query: 'subject=${Uri.encodeComponent('Report a NotesGo note')}'
            '&body=${Uri.encodeComponent('Note: ${PublicLinks.https(link)}\n\nWhat is wrong with this note?\n')}',
      );
}

final publicNoteViewModelProvider =
    NotifierProvider.autoDispose.family<PublicNoteViewModel, PublicNoteState, PublicNoteArgs>(PublicNoteViewModel.new);
