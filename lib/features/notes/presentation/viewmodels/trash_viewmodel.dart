import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/note.dart';
import '../../data/notes_repository.dart';
import 'notes_viewmodel.dart';

/// Trash: notes deleted in the last [NotesRepository.trashDays] days, newest
/// first. Older ones are removed for good after sign-in.
class TrashViewModel extends Notifier<List<Note>> {
  NotesViewModel get _notes => ref.read(notesViewModelProvider.notifier);

  @override
  List<Note> build() => ref.watch(notesViewModelProvider).trashed;

  /// Whole days until [n] is deleted for good (never below 0).
  static int daysLeft(Note n, [DateTime? now]) {
    final gone = DateTime.fromMillisecondsSinceEpoch(n.trashedAt).add(const Duration(days: NotesRepository.trashDays));
    final d = gone.difference(now ?? DateTime.now()).inDays;
    return d < 0 ? 0 : d;
  }

  void restore(Note n) => _notes.restore(n);

  void deleteForever(Note n) => _notes.deleteForever(n);

  void emptyTrash() => _notes.emptyTrash();
}

final trashViewModelProvider = NotifierProvider.autoDispose<TrashViewModel, List<Note>>(TrashViewModel.new);
