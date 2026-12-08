import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../app/shell/shell_view.dart';
import '../../../../core/services/firebase/sync_status_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/export.dart';
import '../../../../core/utils/markdown.dart';
import '../../../../core/utils/text.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/grain.dart';
import '../../../../core/widgets/icons.dart';
import '../../../../core/widgets/tick_box.dart';
import '../../../../core/widgets/wobbly.dart';
import '../../../auth/presentation/viewmodels/profile_viewmodel.dart';
import '../../../pro/presentation/widgets/pro_gate.dart';
import '../../../pro/pro_provider.dart';
import '../../../publishing/data/public_links.dart';
import '../../../publishing/presentation/views/public_note_view.dart';
import '../../data/models/note.dart';
import '../../data/templates.dart';
import '../viewmodels/editor_viewmodel.dart';
import '../widgets/reminder_labels.dart';
import '../widgets/reminder_sheet.dart';

class EditorView extends ConsumerStatefulWidget {
  final String? noteId;
  final Note? draft;
  const EditorView({super.key, this.noteId, this.draft}) : assert(noteId != null || draft != null);

  @override
  ConsumerState<EditorView> createState() => _EditorViewState();
}

class _EditorViewState extends ConsumerState<EditorView> {
  /// This screen's own view-model (see [EditorArgs]).
  late final _provider = editorViewModelProvider(EditorArgs(noteId: widget.noteId, draft: widget.draft));
  final title = TextEditingController();
  final body = MarkdownEditingController();
  final bodyFocus = FocusNode();
  final titleFocus = FocusNode();

  EditorViewModel get _vm => ref.read(_provider.notifier);
  EditorState get _s => ref.read(_provider);
  Note get note => _s.note;
  String get _username => ref.read(profileViewModelProvider).value?.username ?? '';

  @override
  void initState() {
    super.initState();
    final n = _s.note;
    title.text = n.title;
    body.text = n.content;
    title.addListener(_onText);
    body.addListener(_onText);
    if (widget.draft != null && n.title.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => titleFocus.requestFocus());
    }
    // The ruled lines follow the body font's baseline; re-measure once it loads.
    PaintingBinding.instance.systemFonts.addListener(_fontsChanged);
  }

  void _fontsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_fontsChanged);
    // Unsaved typing is saved by the view-model when it is disposed.
    title.dispose();
    body.dispose();
    bodyFocus.dispose();
    titleFocus.dispose();
    super.dispose();
  }

  // ───── saving ─────

  void _onText() {
    _vm.setText(title.text, body.text);
    if (mounted) setState(() {}); // toolbar pressed states follow the caret
  }

  /// After the view-model changed the text (template, reminder title).
  void _syncText() {
    final n = note;
    if (title.text != n.title) title.text = n.title;
    if (body.text != n.content) body.text = n.content;
  }

  void _toast(String m) => showToast(context, m, top: 74, bottom: null);

  // ───── actions ─────

  void _togglePin() => _toast(_vm.togglePin() ? 'Pinned to top' : 'Unpinned');

  void _toggleFav() => _toast(_vm.toggleFav() ? 'Added to favorites' : 'Removed from favorites');

  void _makePrivate() {
    if (!note.isPublished) return;
    _vm.makePrivate();
    _toast('Private again — link turned off');
  }

  void _copyLink() {
    if (!note.isPublished) {
      _toast('Publish first to get a link');
      return;
    }
    Clipboard.setData(ClipboardData(text: PublicLinks.https(PublicLinks.noteLink(_username, note.slug))));
    _toast('Link copied');
  }

  Future<void> _askPublish() async {
    if (note.isPublished) return;
    if (note.isEmpty) {
      _toast('Write something first');
      return;
    }
    _vm.saveIfDirty();
    var vis = NoteVis.public;
    var pwOn = false;
    final pw = TextEditingController();
    final username = _username;
    final link = PublicLinks.noteLink(username, note.slug.isEmpty ? slugify(note.displayTitle) : note.slug);
    final ok = await showPaperSheet<bool>(context, label: 'Cancel publishing', builder: (ctx) {
      return StatefulBuilder(builder: (ctx, setS) {
        final c = NgTheme.colors(ctx);
        Widget option(NoteVis v, String label, String hint) {
          final on = vis == v;
          return WobBox(
            variant: Wob.b,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            color: on ? Ng.note : Colors.transparent,
            borderColor: on ? Ng.ink : c.ink,
            onTap: () => setS(() => vis = v),
            selected: on,
            semanticLabel: label,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                margin: const EdgeInsets.only(top: 2),
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: on ? Ng.ink : c.ink, width: 2),
                ),
                alignment: Alignment.center,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: on ? Ng.rust : Colors.transparent),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: T.sans(size: 15, weight: FontWeight.w700, color: on ? Ng.ink : c.ink)),
                  const SizedBox(height: 2),
                  Text(hint, style: T.sans(size: 13, color: on ? Ng.pencil : c.pencil)),
                ]),
              ),
            ]),
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            HandTitle('Publish this note?', size: 28),
            const SizedBox(height: 14),
            Text('Anyone with the link can read it. Your other notes stay private, and you can unpublish anytime.',
                style: T.sans(size: 14, height: 1.5, color: c.pencil)),
            const SizedBox(height: 14),
            option(NoteVis.public, 'Public', 'Shown on your profile at @$username'),
            const SizedBox(height: 8),
            option(NoteVis.unlisted, 'Unlisted', 'Only people with the link can open it'),
            const SizedBox(height: 14),
            Tap(
              onTap: () async {
                if (!pwOn && !ref.read(proProvider)) {
                  if (!await requirePro(ctx, feature: 'Password notes')) return;
                }
                setS(() => pwOn = !pwOn);
              },
              label: 'Password protect',
              selected: pwOn,
              child: SizedBox(
                height: 44,
                child: Row(children: [
                  Text('Password protect', style: T.sans(size: 15, weight: FontWeight.w500, color: c.ink)),
                  if (!ref.read(proProvider)) ...[const SizedBox(width: 8), const ProTag()],
                  const Spacer(),
                  NgSwitch(value: pwOn, onColor: Ng.kraft),
                ]),
              ),
            ),
            if (pwOn) ...[
              const SizedBox(height: 10),
              NgField(label: 'Password readers will need', controller: pw, obscure: true, height: 44, fill: Ng.note),
            ],
            const SizedBox(height: 14),
            Text.rich(
              TextSpan(children: [
                const TextSpan(text: 'Link: '),
                TextSpan(text: link, style: T.sans(size: 13, weight: FontWeight.w500, color: c.ink)),
              ]),
              style: T.sans(size: 13, color: c.pencil),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                flex: 10,
                child: NgButton(label: 'Keep private', height: 50, onTap: () => Navigator.pop(ctx, false)),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 13,
                child: PrimaryButton(
                  label: 'Publish note',
                  variant: Wob.b,
                  height: 50,
                  shadow: const Offset(3, 3),
                  expand: true,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  onTap: () {
                    if (pwOn && pw.text.trim().isEmpty) {
                      showToast(ctx, 'Add a password first', top: 74, bottom: null);
                      return;
                    }
                    Navigator.pop(ctx, true);
                  },
                ),
              ),
            ]),
          ]),
        );
      });
    });
    if (ok != true || !mounted) return;
    _vm.publish(vis, password: pwOn ? pw.text.trim() : null);
    _showDone(pwOn);
  }

  void _showDone(bool locked) {
    final link = PublicLinks.noteLink(_username, note.slug);
    final text = (note.visibility == NoteVis.public ? 'Listed on your profile' : 'Unlisted — only people with the link') +
        (locked ? ' · password protected.' : '.');
    showPaperSheet<void>(context, builder: (ctx) {
      final c = NgTheme.colors(ctx);
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 26),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: SvgPicture.string(NgIcons.plane, width: 64, height: 54, excludeFromSemantics: true)),
          const SizedBox(height: 14),
          HandTitle("It's out in the world!", size: 30, align: TextAlign.center),
          const SizedBox(height: 14),
          Text(text, textAlign: TextAlign.center, style: T.sans(size: 14, color: c.pencil)),
          const SizedBox(height: 14),
          WobBox(
            variant: Wob.b,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            color: Ng.note,
            borderColor: Ng.rust,
            dashed: true,
            child: Text(link, textAlign: TextAlign.center, style: T.sans(size: 14, color: Ng.ink)),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: NgButton(
                label: 'Copy link',
                kind: BtnKind.dark,
                fontSize: 14,
                padding: EdgeInsets.zero,
                onTap: () {
                  Navigator.pop(ctx);
                  _copyLink();
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: NgButton(
                label: 'Share…',
                variant: Wob.b,
                fontSize: 14,
                padding: EdgeInsets.zero,
                onTap: () => shareText(PublicLinks.https(link), subject: note.displayTitle),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: NgButton(
                label: 'Preview',
                fontSize: 14,
                padding: EdgeInsets.zero,
                onTap: () {
                  Navigator.pop(ctx);
                  _preview();
                },
              ),
            ),
          ]),
        ]),
      );
    });
  }

  void _preview() {
    Navigator.of(context).push(instantRoute(PublicNoteView(
      username: _username,
      slug: note.slug,
      ownerNote: note,
    )));
  }

  Future<void> _pickFolder() async {
    final folders = _vm.folders;
    final picked = await showPaperSheet<String>(context, builder: (ctx) {
      final c = NgTheme.colors(ctx);
      Widget row(String label, String value, {String? icon}) {
        final on = note.folder == value;
        return WobBox(
          variant: Wob.b,
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          color: on ? c.chip : Colors.transparent,
          borderColor: on ? c.ink : Colors.transparent,
          onTap: () => Navigator.pop(ctx, value),
          selected: on,
          semanticLabel: label,
          child: Row(children: [
            NgIcon(icon ?? NgIcons.folder, size: 18, color: c.ink),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: T.sans(size: 15, weight: FontWeight.w500, color: c.ink))),
          ]),
        );
      }

      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 8), child: HandTitle('Move to folder', size: 24)),
          row('No folder', ''),
          for (final f in folders) row(f, f),
          row('New folder…', '\u0000new', icon: NgIcons.pen),
        ]),
      );
    });
    if (picked == null || !mounted) return;
    var folder = picked;
    if (picked == '\u0000new') {
      final name = await promptText(context, title: 'New folder', label: 'Folder name', hint: 'e.g. Ideas', okLabel: 'Create');
      if (name == null || name.trim().isEmpty || !mounted) return;
      folder = cleanFolder(name);
      if (folder.isEmpty) return;
    }
    _vm.setFolder(folder);
    _toast(folder.isEmpty ? 'Removed from folder' : 'Moved to $folder');
  }

  bool _morePapers = false;

  /// Paper colours (8 free + 8 Pro) and paper pattern.
  Widget _paperPicker() {
    final pro = ref.read(proProvider); // watched in build()
    final current = note.paper;
    if (Ng.isProPaper(current)) _morePapers = true;

    Widget swatch(NotePaper p, {bool locked = false}) => Tap(
          onTap: () async {
            if (locked && !await requirePro(context, feature: 'Extra paper colours') || !mounted) return;
            _vm.setColor(Ng.hex(p.color));
          },
          label: '${p.name} paper${locked ? ', Pro' : ''}',
          selected: current == p.color,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
              WobBox(
                variant: p.name.length.isEven ? Wob.a : Wob.b,
                width: 24,
                height: 24,
                color: p.color,
                borderColor: Ng.ink,
                borderWidth: current == p.color ? 3 : 1.5,
              ),
              if (locked)
                Positioned(right: 1, bottom: 2, child: NgIcon(NgIcons.lock, size: 11, color: Ng.ink)),
            ]),
          ),
        );

    Widget pattern(String id, String label, {bool proOnly = false}) {
      final on = note.pattern == id;
      return WobBox(
        variant: id.length.isEven ? Wob.a : Wob.b,
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        color: on ? Ng.ink : const Color(0x66FFFFFF),
        borderColor: Ng.ink,
        selected: on,
        semanticLabel: '$label paper${proOnly && !pro ? ', Pro' : ''}',
        onTap: () async {
          if (proOnly && !await requirePro(context, feature: '$label paper') || !mounted) return;
          _vm.setPattern(id);
        },
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: T.sans(size: 12, weight: FontWeight.w500, color: on ? Ng.note : Ng.ink)),
          if (proOnly && !pro) ...[const SizedBox(width: 4), NgIcon(NgIcons.lock, size: 10, color: Ng.ink)],
        ]),
      );
    }

    return Transform.translate(
      offset: const Offset(-4, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final p in Ng.papers) swatch(p),
          Tap(
            onTap: () => setState(() => _morePapers = !_morePapers),
            label: _morePapers ? 'Fewer colours' : 'More colours',
            child: SizedBox(
              height: 34,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Center(
                  child: Text(_morePapers ? 'less' : '+ more',
                      style: T.sans(size: 12, weight: FontWeight.w700, color: Ng.rust)),
                ),
              ),
            ),
          ),
        ]),
        if (_morePapers)
          Wrap(spacing: 4, children: [for (final p in Ng.proPapers) swatch(p, locked: !pro)]),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            pattern('ruled', 'Ruled'),
            pattern('plain', 'Plain'),
            pattern('graph', 'Graph', proOnly: true),
            pattern('dotted', 'Dotted', proOnly: true),
          ]),
        ),
      ]),
    );
  }

  /// New, empty notes can start from a template (Pro).
  Widget _templateRow() {
    final pro = ref.read(proProvider); // watched in build()
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text('Start from a template', style: T.sans(size: 12, weight: FontWeight.w700, color: Ng.pencil)),
        if (!pro) ...[const SizedBox(width: 6), const ProTag()],
      ]),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final t in noteTemplates)
          WobBox(
            variant: t.name.length.isEven ? Wob.a : Wob.b,
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            color: t.paper,
            borderColor: Ng.ink,
            onTap: () => _useTemplate(t),
            semanticLabel: '${t.name} template',
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(t.name, style: T.sans(size: 12, weight: FontWeight.w500, color: Ng.ink)),
            ]),
          ),
      ]),
    ]);
  }

  Future<void> _useTemplate(NoteTemplate t) async {
    if (!await requirePro(context, feature: 'Templates') || !mounted) return;
    _vm.useTemplate(t);
    _syncText();
    body.selection = TextSelection.collapsed(offset: body.text.length);
    bodyFocus.requestFocus();
  }

  /// "✓ 3/5 done" for notes with tick boxes.
  Widget _progressChip() {
    final (done, total) = note.checklist;
    final all = done == total;
    return WobBox(
      variant: Wob.a,
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      color: all ? const Color(0xFFE4EEDA) : const Color(0x99FFFFFF),
      borderColor: Ng.ink,
      semanticLabel: '$done of $total done',
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        NgIcon(NgIcons.check, size: 13, color: all ? Ng.ok : Ng.ink),
        const SizedBox(width: 5),
        Text('$done/$total done', style: T.sans(size: 12, weight: FontWeight.w700, color: Ng.ink)),
      ]),
    );
  }

  bool get _h24 => MediaQuery.of(context).alwaysUse24HourFormat;

  Future<void> _remind() => showReminderSheet(context, note, (changed) {
        _vm.setReminder(changed);
        _syncText();
      });

  /// "Remind me" chip in the paper's chip row (bell + next ring time).
  Widget _reminderChip() {
    final has = note.hasReminder;
    final past = has && note.nextReminder() == null;
    final color = past ? Ng.pencil : (has ? Ng.rust : Ng.ink);
    return WobBox(
      variant: Wob.b,
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      color: has ? const Color(0x99FFFFFF) : Colors.transparent,
      borderColor: has ? color : Ng.ink,
      dashed: !has,
      onTap: _remind,
      semanticLabel: has ? 'Reminder: ${noteReminderLabel(note, h24: _h24)}. Tap to change' : 'Add a reminder',
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        NgIcon(NgIcons.bell, size: 14, color: color),
        const SizedBox(width: 5),
        Text(
          has ? noteReminderLabel(note, h24: _h24) : 'Remind me',
          style: T.sans(
            size: 12,
            weight: FontWeight.w500,
            color: color,
            decoration: past ? TextDecoration.lineThrough : TextDecoration.none,
            decorationColor: color,
          ),
        ),
      ]),
    );
  }

  Future<void> _addTag() async {
    final t = await promptText(context, title: 'Add a tag', label: 'Tag', hint: 'e.g. ideas', okLabel: 'Add tag');
    if (t == null || !mounted) return;
    _vm.addTag(t);
  }

  void _removeTag(String t) => _vm.removeTag(t);

  Future<void> _insertLink() async {
    final sel = body.selection;
    final selected = sel.isValid ? body.text.substring(sel.start, sel.end) : '';
    final textCtrl = TextEditingController(text: selected);
    final urlCtrl = TextEditingController();
    final ok = await showPaperSheet<bool>(context, builder: (ctx) {
      final c = NgTheme.colors(ctx);
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Insert link', style: T.hand(ctx, size: 26, color: c.ink)),
          const SizedBox(height: 14),
          NgField(label: 'Text', controller: textCtrl, hint: 'this essay on calm software'),
          const SizedBox(height: 12),
          NgField(
            label: 'Link',
            controller: urlCtrl,
            hint: 'https://…',
            keyboard: TextInputType.url,
            autofocus: true,
            variant: Wob.a,
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(flex: 10, child: NgButton(label: 'Cancel', height: 50, onTap: () => Navigator.pop(ctx, false))),
            const SizedBox(width: 10),
            Expanded(
              flex: 13,
              child: PrimaryButton(
                label: 'Insert link',
                variant: Wob.b,
                height: 50,
                shadow: const Offset(3, 3),
                expand: true,
                onTap: () => Navigator.pop(ctx, true),
              ),
            ),
          ]),
        ]),
      );
    });
    if (ok != true || !mounted) return;
    var url = urlCtrl.text.trim();
    if (url.isEmpty) return;
    if (!RegExp(r'^[a-z][a-z0-9+.-]*:', caseSensitive: false).hasMatch(url)) url = 'https://$url';
    if (sel.isValid) body.selection = sel;
    body.insertLink(textCtrl.text, url);
    bodyFocus.requestFocus();
  }

  Future<void> _openMore() async {
    final action = await showPaperSheet<String>(context, label: 'Close options', builder: (ctx) {
      final c = NgTheme.colors(ctx);
      Widget tile(String ext, String label, Color bg, Wob v, String id) => Expanded(
            child: WobBox(
              variant: v,
              height: 64,
              color: bg,
              borderColor: Ng.ink,
              onTap: () => Navigator.pop(ctx, id),
              semanticLabel: 'Export as $label',
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(ext, style: T.handAlways(size: 20, color: Ng.ink, height: 1.1)),
                Text(label, style: T.sans(size: 12, color: Ng.ink)),
              ]),
            ),
          );
      Widget row(String icon, String label, String id, {Color? color}) => Tap(
            onTap: () => Navigator.pop(ctx, id),
            label: label,
            child: SizedBox(
              height: 48,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(children: [
                  NgIcon(icon, size: 20, color: color ?? c.ink),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(label, style: T.sans(size: 15, weight: FontWeight.w500, color: color ?? c.ink)),
                  ),
                ]),
              ),
            ),
          );
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 10), child: HandTitle('Export', size: 24)),
          Row(children: [
            tile('.md', 'Markdown', const Color(0xFFFFF3C4), Wob.a, 'md'),
            const SizedBox(width: 8),
            tile('.txt', 'Plain text', const Color(0xFFDFE9F3), Wob.b, 'txt'),
            const SizedBox(width: 8),
            tile('.pdf', 'PDF', const Color(0xFFFBE3D6), Wob.a, 'pdf'),
          ]),
          const SizedBox(height: 14),
          row(NgIcons.eye, note.isPublished ? 'Preview published version' : 'Preview as a reader', 'preview'),
          row(NgIcons.link, 'Copy public link', 'copy'),
          row(NgIcons.bell, note.hasReminder ? 'Reminder · ${noteReminderLabel(note, h24: _h24)}' : 'Add a reminder', 'remind'),
          row(NgIcons.folder, 'Move to folder · ${note.folder.isEmpty ? 'None' : note.folder}', 'folder'),
          row(NgIcons.trash, 'Move to trash', 'trash', color: c.danger),
        ]),
      );
    });
    if (action == null || !mounted) return;
    switch (action) {
      case 'md':
      case 'txt':
      case 'pdf':
        if (_s.dirty) _vm.save();
        try {
          final name = action == 'md'
              ? await exportMarkdown(note)
              : action == 'txt'
                  ? await exportText(note)
                  : await exportPdf(note);
          if (mounted) _toast('Exported $name');
        } catch (e) {
          if (mounted) _toast('Couldn’t export this note');
        }
        break;
      case 'preview':
        _preview();
        break;
      case 'copy':
        _copyLink();
        break;
      case 'folder':
        _pickFolder();
        break;
      case 'remind':
        _remind();
        break;
      case 'trash':
        final ok = await confirmDialog(
          context,
          title: 'Move this note to trash?',
          body: '“${note.displayTitle}” will wait in Trash for 30 days. You can restore it anytime before then.'
              '${note.isPublished ? ' Its public link will stop working.' : ''}',
          cancelLabel: 'Keep it',
          okLabel: 'Move to trash',
        );
        if (!ok || !mounted) return;
        _vm.trash();
        final nav = Navigator.of(context);
        showToast(context, 'Moved to trash');
        nav.pop();
        break;
    }
  }

  // ───── toolbar ─────

  void _tool(String id) {
    switch (id) {
      case 'h':
        body.togglePrefix('## ');
        break;
      case 'b':
        body.wrap('**');
        break;
      case 'i':
        body.wrap('_');
        break;
      case 'ul':
        body.togglePrefix('- ');
        break;
      case 'ol':
        body.togglePrefix('1. ', numbered: true);
        break;
      case 'link':
        _insertLink();
        return;
      case 'code':
        body.insertCode();
        break;
      case 'check':
        _checklist();
        return;
    }
    bodyFocus.requestFocus();
  }

  Future<void> _checklist() async {
    final sel = body.selection;
    if (!await requirePro(context, feature: 'Checklists') || !mounted) return;
    if (sel.isValid) body.selection = sel;
    body.toggleChecklist();
    bodyFocus.requestFocus();
  }

  // ───── build ─────

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    final st = ref.watch(_provider);
    // Paper and template pickers (built during layout) read Pro; watch it here.
    ref.watch(proProvider);
    if (st.missing) {
      return Scaffold(
        body: Desk(
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                IconBox(icon: NgIcons.back, label: 'Back to notes', onTap: () => Navigator.pop(context)),
                const SizedBox(height: 30),
                HandTitle('This note is gone', size: 30),
                const SizedBox(height: 8),
                Text('It may have been deleted on another device.', style: T.sans(size: 15, color: c.pencil)),
              ]),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Desk(
        child: SafeArea(
          child: Column(children: [
            _header(c, st),
            _privacyRow(c),
            if (st.note.isPublished) _linkBar(),
            Expanded(child: _paper(c)),
            _toolbar(c),
          ]),
        ),
      ),
    );
  }

  Widget _header(NgPalette c, EditorState st) {
    final s = ref.watch(syncStatusProvider);
    final note = st.note;
    return Builder(
      builder: (context) {
        final saving = st.dirty || (s.pending > 0 && s.connected);
        Widget icon;
        String label;
        if (st.isBlankDraft) {
          icon = NgIcon(NgIcons.lock, size: 16, color: c.pencil);
          label = 'New note · private';
        } else if (saving) {
          icon = NgIcon(NgIcons.saving, size: 16, color: c.pencil);
          label = 'Saving…';
        } else if (!s.connected) {
          icon = NgIcon(NgIcons.cloudOff, size: 16, color: c.rust);
          label = 'Saved on this phone · offline';
        } else {
          icon = NgIcon(NgIcons.check, size: 16, color: NgTheme.of(context).dark ? const Color(0xFF8FC79A) : Ng.ok);
          label = 'Saved on this phone · synced';
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 8),
          child: Row(children: [
            IconBox(icon: NgIcons.back, label: 'Back to notes', onTap: () => Navigator.maybePop(context)),
            const SizedBox(width: 6),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Row(children: [
                    icon,
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(label,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: T.sans(size: 13, color: c.pencil)),
                    ),
                  ]),
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconBox(
              icon: NgIcons.pin,
              label: note.pinned ? 'Unpin note' : 'Pin note',
              variant: Wob.b,
              bg: note.pinned ? Ng.kraft : null,
              fill: note.pinned ? Ng.ink : null,
              selected: note.pinned,
              onTap: _togglePin,
            ),
            const SizedBox(width: 6),
            IconBox(
              icon: NgIcons.star,
              label: note.fav ? 'Remove from favorites' : 'Add to favorites',
              bg: note.fav ? Ng.kraft : null,
              fill: note.fav ? Ng.ink : null,
              selected: note.fav,
              onTap: _toggleFav,
            ),
            const SizedBox(width: 6),
            IconBox(
              icon: NgIcons.dots,
              label: 'More options: export, preview, move',
              variant: Wob.b,
              onTap: _openMore,
            ),
          ]),
        );
      },
    );
  }

  Widget _seg(String label, String icon, bool on, Color onBg, VoidCallback tap, NgPalette c) => WobBox(
        variant: Wob.b,
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        color: on ? onBg : Colors.transparent,
        borderWidth: 0,
        onTap: tap,
        selected: on,
        semanticLabel: label,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          NgIcon(icon, size: 15, color: on ? Ng.note : c.ink),
          const SizedBox(width: 5),
          Text(label, style: T.sans(size: 14, weight: FontWeight.w500, color: on ? Ng.note : c.ink)),
        ]),
      );

  Widget _modeBtn(String label, bool on, VoidCallback tap, NgPalette c) => Tap(
        onTap: tap,
        label: label,
        selected: on,
        child: SizedBox(
          height: 36,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              child: Text(
                label,
                style: T.sans(
                  size: 13,
                  weight: FontWeight.w700,
                  color: on ? c.rust : c.pencil,
                  decoration: on ? TextDecoration.underline : TextDecoration.none,
                  decorationColor: c.rust,
                ).copyWith(decorationThickness: 2),
              ),
            ),
          ),
        ),
      );

  Widget _privacyRow(NgPalette c) {
    final pub = note.isPublished;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Row(children: [
        WobBox(
          padding: const EdgeInsets.all(3),
          color: c.chip,
          borderColor: c.ink,
          semanticLabel: 'Note visibility',
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            _seg('Private', NgIcons.lock, !pub, Ng.ink, _makePrivate, c),
            _seg('Public', NgIcons.globe, pub, Ng.rust, _askPublish, c),
          ]),
        ),
        const Spacer(),
        _modeBtn('Write', body.rich, () => setState(() => body.rich = true), c),
        const SizedBox(width: 4),
        _modeBtn('Markdown', !body.rich, () => setState(() => body.rich = false), c),
      ]),
    );
  }

  Widget _linkBar() {
    final link = PublicLinks.noteLink(_username, note.slug);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: WobBox(
        variant: Wob.b,
        padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
        color: Ng.note,
        borderColor: Ng.rust,
        dashed: true,
        child: Row(children: [
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                  text: note.visibility == NoteVis.public ? 'Public' : 'Unlisted',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (note.locked) const TextSpan(text: ' · Password'),
                TextSpan(text: ' · $link'),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.sans(size: 13, color: Ng.ink),
            ),
          ),
          const SizedBox(width: 8),
          NgButton(
            label: 'Copy link',
            kind: BtnKind.dark,
            height: 34,
            fontSize: 13,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            onTap: _copyLink,
          ),
        ]),
      ),
    );
  }

  /// Top padding of the paper; body rows start here + n × 28.
  static const _paperTop = 18.0;

  /// Where a ruled line runs: just under the first body row's baseline, so
  /// the words sit on the lines like handwriting in a paper notebook.
  double _ruleY() {
    final tp = TextPainter(
      text: TextSpan(text: 'Hg', style: body.style),
      strutStyle: body.strut,
      textDirection: TextDirection.ltr,
    )..layout();
    final baseline = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    tp.dispose();
    return (_paperTop + baseline + 2).floorToDouble() + .5; // crisp 1px line
  }

  Widget _paper(NgPalette c) {
    final font = NgTheme.of(context).titleFont;
    final ruleY = _ruleY();
    return LayoutBuilder(builder: (context, box) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
        child: Tilt(
          deg: -.4,
          child: Container(
            constraints: BoxConstraints(minHeight: box.maxHeight - 22 < 200 ? 200.0 : box.maxHeight - 22),
            decoration: ShapeDecoration(color: note.paper, shape: const WobblyBorder(width: 0)),
            foregroundDecoration: const ShapeDecoration(shape: WobblyBorder()),
            child: ClipPath(
              clipper: const ShapeBorderClipper(shape: WobblyBorder()),
              child: CustomPaint(
                painter: PaperPainter(pattern: note.pattern, lineY: ruleY),
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => bodyFocus.requestFocus(),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(44, _paperTop, 16, 24),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      // Whole rows, so the body below always starts on a ruled line.
                      SnapToRows(
                        step: MarkdownEditingController.rowHeight,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          TextField(
                            controller: title,
                            focusNode: titleFocus,
                            maxLines: null,
                            textInputAction: TextInputAction.next,
                            textCapitalization: TextCapitalization.sentences,
                            onSubmitted: (_) => bodyFocus.requestFocus(),
                            cursorColor: Ng.rust,
                            style: T.hand(context, size: 30, color: Ng.ink),
                            // Line spacing from the strut keeps the highlight tight to the words.
                            strutStyle: StrutStyle(
                                fontSize: font == 'hand' ? 30 : 25, height: font == 'hand' ? 36 / 30 : 36 / 25, forceStrutHeight: true),
                            decoration: InputDecoration.collapsed(
                              hintText: 'Title',
                              hintStyle: T.hand(context, size: 30)
                                  .copyWith(color: const Color(0x804A4A4A)),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(spacing: 6, runSpacing: 6, children: [
                            WobBox(
                              height: 28,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              color: const Color(0x99FFFFFF),
                              borderColor: Ng.ink,
                              onTap: _pickFolder,
                              semanticLabel: 'Folder: ${note.folder.isEmpty ? 'none' : note.folder}. Tap to change',
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                NgIcon(NgIcons.folder, size: 14, color: Ng.ink),
                                const SizedBox(width: 5),
                                Text(note.folder.isEmpty ? 'No folder' : note.folder,
                                    style: T.sans(size: 12, weight: FontWeight.w500, color: Ng.ink)),
                              ]),
                            ),
                            _reminderChip(),
                            if (note.checklist.$2 > 0) _progressChip(),
                            for (final t in note.tags)
                              WobBox(
                                variant: Wob.b,
                                height: 28,
                                padding: const EdgeInsets.symmetric(horizontal: 9),
                                borderColor: Ng.tagBorder,
                                dashed: true,
                                onTap: () => _removeTag(t),
                                semanticLabel: 'Remove tag $t',
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  Text('#$t', style: T.sans(size: 12, color: Ng.ink)),
                                  const SizedBox(width: 4),
                                  Text('×', style: T.sans(size: 14, color: Ng.ink)),
                                ]),
                              ),
                            WobBox(
                              height: 28,
                              padding: const EdgeInsets.symmetric(horizontal: 9),
                              borderColor: Ng.rust,
                              dashed: true,
                              onTap: _addTag,
                              semanticLabel: 'Add tag',
                              alignment: Alignment.center,
                              child: Text('+ tag', style: T.sans(size: 12, weight: FontWeight.w500, color: Ng.rust)),
                            ),
                          ]),
                          if (_s.isBlankDraft) ...[
                            const SizedBox(height: 12),
                            _templateRow(),
                          ],
                          const SizedBox(height: 10),
                          _paperPicker(),
                          const SizedBox(height: 8),
                        ]),
                      ),
                      TextField(
                        controller: body,
                        focusNode: bodyFocus,
                        // Lists continue on Enter; Backspace skips hidden markdown characters.
                        inputFormatters: [body.listFormatter],
                        maxLines: null,
                        minLines: 8,
                        keyboardType: TextInputType.multiline,
                        textCapitalization: TextCapitalization.sentences,
                        cursorColor: Ng.rust,
                        style: body.style,
                        strutStyle: body.strut,
                        decoration: InputDecoration.collapsed(
                          hintText: 'Start writing… (links, lists, code — all welcome)',
                          // Same 28pt rows as the text (the strut does not reach the hint).
                          hintStyle: T.sans(size: 15, color: const Color(0x804A4A4A), height: 28 / 15),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _toolbar(NgPalette c) {
    final boldOn = bodyFocus.hasFocus && body.caretInside('**');
    final italicOn = bodyFocus.hasFocus && body.caretInside('_');
    final tools = <(String, String, String, bool)>[
      ('h', 'H', 'Heading', false),
      ('b', 'B', 'Bold', boldOn),
      ('i', 'I', 'Italic', italicOn),
      ('ul', '•≡', 'Bulleted list', false),
      ('ol', '1.', 'Numbered list', false),
      ('check', '☑', 'Checklist', false),
      ('link', '⌁', 'Insert link', false),
      ('code', '</>', 'Code block', false),
    ];
    return Container(
      decoration: BoxDecoration(
        color: c.paper,
        border: Border(top: BorderSide(color: c.ink, width: 1.5)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 16),
        child: Row(children: [
          for (var i = 0; i < tools.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            WobBox(
              variant: Wob.b,
              width: 44,
              height: 44,
              color: tools[i].$4 ? Ng.ink : Colors.transparent,
              borderColor: tools[i].$4 ? Ng.ink : c.sand,
              onTap: () => _tool(tools[i].$1),
              semanticLabel: tools[i].$3,
              selected: tools[i].$4,
              alignment: Alignment.center,
              child: tools[i].$1 == 'check'
                  // Drawn, not the ☑ glyph (some phones show that as a blue emoji).
                  ? TickBox(done: true, size: 18, color: c.ink, solid: false, fill: Colors.transparent)
                  : Text(
                      tools[i].$2,
                      style: tools[i].$1 == 'h'
                          ? T.handAlways(size: 18, color: tools[i].$4 ? Ng.note : c.ink)
                          : T.sans(
                              size: 16,
                              weight: FontWeight.w700,
                              color: tools[i].$4 ? Ng.note : c.ink,
                              style: tools[i].$1 == 'i' ? FontStyle.italic : FontStyle.normal,
                            ),
                    ),
            ),
          ],
        ]),
      ),
    );
  }
}
