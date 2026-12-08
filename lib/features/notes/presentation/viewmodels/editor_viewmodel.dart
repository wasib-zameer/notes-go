import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/text.dart';
import '../../../publishing/presentation/viewmodels/published_viewmodel.dart';
import '../../data/models/note.dart';
import '../../data/templates.dart';
import 'notes_viewmodel.dart';

/// What the editor opens: an existing note by id, or a fresh [draft].
///
/// Compared by identity on purpose: every editor screen gets its own
/// view-model, even when the same note is opened twice.
class EditorArgs {
  final String? noteId;
  final Note? draft;
  EditorArgs({this.noteId, this.draft}) : assert(noteId != null || draft != null);
}

class EditorState {
  /// The note as it is on screen (may be ahead of the saved copy).
  final Note note;

  /// Saved at least once (an empty new draft is never saved).
  final bool persisted;

  /// The note was deleted (e.g. on another device) before it was opened.
  final bool missing;

  /// Typed changes waiting for the autosave.
  final bool dirty;

  const EditorState({required this.note, this.persisted = false, this.missing = false, this.dirty = false});

  /// A blank note that hasn't been saved yet.
  bool get isBlankDraft => !persisted && note.isEmpty;
}

/// One open note: draft, autosave (600 ms after typing stops, and on close),
/// pin / favourite / folder / tags / paper / pattern / template / reminder,
/// trash and publish.
class EditorViewModel extends Notifier<EditorState> {
  EditorViewModel(this.args);

  final EditorArgs args;

  static const autosaveDelay = Duration(milliseconds: 600);

  late NotesViewModel _notes;
  late Note _note;
  bool _persisted = false;
  bool _missing = false;
  bool _dirty = false;
  Timer? _debounce;

  @override
  EditorState build() {
    _notes = ref.read(notesViewModelProvider.notifier);
    final saved = ref.read(notesViewModelProvider);
    final draft = args.draft;
    if (draft != null) {
      _note = draft;
      _persisted = saved.byId(draft.id) != null;
    } else {
      final n = saved.byId(args.noteId!);
      _missing = n == null;
      _note = n ?? Note(id: args.noteId!);
      _persisted = n != null;
    }
    ref.onDispose(_onClose);
    return _snapshot();
  }

  EditorState _snapshot() => EditorState(note: _note, persisted: _persisted, missing: _missing, dirty: _dirty);

  void _emit() => state = _snapshot();

  /// Saves what's left when the editor closes.
  void _onClose() {
    _debounce?.cancel();
    if (_dirty && !_missing && (_persisted || !_note.isEmpty)) {
      // Not while the screen is being torn down: save right after.
      final n = _note;
      final isNew = !_persisted;
      final notes = _notes;
      scheduleMicrotask(() => notes.save(n, isNew: isNew));
    }
  }

  // ───── saving ─────

  /// Title / body typed: autosave shortly after typing stops.
  void setText(String title, String content) {
    if (title == _note.title && content == _note.content) return;
    _note = _note.copyWith(title: title, content: content);
    _dirty = true;
    _debounce?.cancel();
    _debounce = Timer(autosaveDelay, save);
    _emit();
  }

  /// Saves now (empty new drafts are never kept).
  void save({bool touch = true}) {
    _debounce?.cancel();
    _dirty = false;
    if (_missing || (!_persisted && _note.isEmpty)) {
      if (ref.mounted) _emit();
      return;
    }
    _note = _notes.save(_note, touch: touch, isNew: !_persisted);
    _persisted = true;
    if (ref.mounted) _emit();
  }

  /// Saves only when there are typed changes waiting (before export/publish).
  void saveIfDirty() {
    if (_dirty || !_persisted) save();
  }

  /// Meta changes (pin, colour…) save right away once the note exists.
  void _meta(Note changed, {bool touch = false}) {
    _note = changed;
    if (_persisted || !_note.isEmpty) {
      save(touch: touch);
    } else {
      _emit();
    }
  }

  // ───── note actions ─────

  /// Returns the new pinned state.
  bool togglePin() {
    _meta(_note.copyWith(pinned: !_note.pinned));
    return _note.pinned;
  }

  /// Returns the new favourite state.
  bool toggleFav() {
    _meta(_note.copyWith(fav: !_note.fav));
    return _note.fav;
  }

  /// Folder names used by the other notes, for the folder picker.
  List<String> get folders => ref.read(notesViewModelProvider).folders;

  void setFolder(String folder) => _meta(_note.copyWith(folder: folder), touch: true);

  void setColor(String hex) => _meta(_note.copyWith(color: hex), touch: true);

  void setPattern(String pattern) => _meta(_note.copyWith(pattern: pattern), touch: true);

  /// Adds a tag typed by the user (cleaned up; duplicates ignored).
  void addTag(String raw) {
    final tag = cleanTag(raw);
    if (tag.isEmpty || _note.tags.contains(tag)) return;
    _meta(_note.copyWith(tags: [..._note.tags, tag]), touch: true);
  }

  void removeTag(String tag) => _meta(_note.copyWith(tags: _note.tags.where((x) => x != tag).toList()), touch: true);

  /// New reminder from the reminder sheet. A reminder on a blank new note
  /// still deserves a note to open, so it gets the title "Reminder".
  void setReminder(Note changed) {
    var n = _note.copyWith(reminderAt: changed.reminderAt, reminderRepeat: changed.reminderRepeat);
    if (!_persisted && n.isEmpty && n.hasReminder) n = n.copyWith(title: 'Reminder');
    _meta(n);
  }

  /// Fills a blank note from a template (typed-change autosave, like typing).
  void useTemplate(NoteTemplate t) {
    final (title, body) = t.build(DateTime.now());
    _note = _note.copyWith(color: Ng.hex(t.paper), pattern: t.checklist ? 'ruled' : null);
    setText(title, body);
  }

  /// Moves the note to Trash (it isn't kept at all if it was never saved).
  void trash() {
    _debounce?.cancel();
    _dirty = false;
    if (_persisted) _notes.trash(_note);
  }

  // ───── publishing (PublishedViewModel) ─────

  void publish(NoteVis vis, {String? password}) {
    _note = ref.read(publishedViewModelProvider.notifier).publish(_note, vis, password: password);
    _persisted = true;
    _emit();
  }

  void makePrivate() {
    if (!_note.isPublished) return;
    _note = ref.read(publishedViewModelProvider.notifier).unpublish(_note);
    _emit();
  }
}

final editorViewModelProvider =
    NotifierProvider.autoDispose.family<EditorViewModel, EditorState, EditorArgs>(EditorViewModel.new);
