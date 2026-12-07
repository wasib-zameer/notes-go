import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/shell/shell_view.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/export.dart';
import '../../../../core/utils/markdown.dart';
import '../../../../core/utils/parse.dart';
import '../../../../core/utils/text.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/grain.dart';
import '../../../../core/widgets/icons.dart';
import '../../../../core/widgets/wobbly.dart';
import '../../../notes/data/models/note.dart';
import '../../data/models/public_note.dart';
import '../../data/public_links.dart';
import '../viewmodels/public_note_viewmodel.dart';
import '../widgets/page_look.dart';
import 'author_view.dart';

Future<void> openLink(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// Reader view of a published note. Also used by the owner as "Preview"
/// (pass [ownerNote] to show the latest text even when it's locked).
class PublicNoteView extends ConsumerStatefulWidget {
  final String username;
  final String slug;
  final Note? ownerNote;
  final bool standalone;
  const PublicNoteView({
    super.key,
    required this.username,
    required this.slug,
    this.ownerNote,
    this.standalone = false,
  });

  @override
  ConsumerState<PublicNoteView> createState() => _PublicNoteViewState();
}

class _PublicNoteViewState extends ConsumerState<PublicNoteView> {
  late final PublicNoteArgs _args =
      PublicNoteArgs(username: widget.username, slug: widget.slug, ownerNote: widget.ownerNote);
  final pw = TextEditingController();

  PublicNoteViewModel get _vm => ref.read(publicNoteViewModelProvider(_args).notifier);

  static const sizes = [15.0, 17.0, 19.0];
  static const sizeNames = ['small', 'medium', 'large'];

  @override
  void dispose() {
    pw.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    final ok = await _vm.unlock(pw.text);
    if (ok == false && mounted) showToast(context, 'That password didn’t work', bottom: 28);
  }

  void _copy() {
    Clipboard.setData(ClipboardData(text: PublicLinks.https(_vm.link)));
    showToast(context, 'Link copied', bottom: 28);
  }

  void _share() =>
      shareText(PublicLinks.https(_vm.link), subject: ref.read(publicNoteViewModelProvider(_args)).note?.title);

  void _toAuthor() {
    Navigator.of(context)
        .push(instantRoute(AuthorView(username: widget.username, standalone: widget.standalone)));
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(publicNoteViewModelProvider(_args));
    return PageLookTheme(look: st.look, child: Builder(builder: (context) => _page(context, st)));
  }

  Widget _page(BuildContext context, PublicNoteState st) {
    final c = NgTheme.colors(context);
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      body: Desk(
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 8),
              child: Row(children: [
                if (canPop)
                  IconBox(icon: NgIcons.back, label: 'Back', onTap: () => Navigator.pop(context))
                else
                  const SizedBox(width: 44),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(_vm.authorLink,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.sans(size: 13, color: c.pencil)),
                ),
                const SizedBox(width: 8),
                IconBox(
                  icon: '',
                  label: 'Text size: ${sizeNames[st.size]}. Tap to change',
                  variant: Wob.b,
                  onTap: _vm.cycleSize,
                  child: Text.rich(
                    TextSpan(children: [
                      const TextSpan(text: 'A'),
                      TextSpan(text: 'a', style: T.sans(size: 19, weight: FontWeight.w700, color: c.ink)),
                    ]),
                    style: T.sans(size: 15, weight: FontWeight.w700, color: c.ink),
                  ),
                ),
                const SizedBox(width: 8),
                IconBox(icon: NgIcons.share, label: 'Share this note', onTap: _share),
              ]),
            ),
            Expanded(child: _body(context, c, st)),
          ]),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, NgPalette c, PublicNoteState st) {
    if (st.loading) return const Center(child: Logo(size: 34));
    final error = st.error;
    final n = st.note;
    if (n == null) {
      return Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          HandTitle(error == null ? 'This note isn’t here' : 'Hmm, no connection', size: 28, align: TextAlign.center),
          const SizedBox(height: 10),
          Text(error ?? 'It may have been unpublished, or the link has a typo.',
              textAlign: TextAlign.center, style: T.sans(size: 14, color: c.pencil)),
        ]),
      );
    }
    if (n.locked) return _gate(context, c, n, st.unlocking);
    final paper = parseHex(n.color, const Color(0xFFE4EEDA));
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 40),
      children: [
        Tap(
          onTap: _toAuthor,
          label: 'About ${n.authorName}',
          child: Row(children: [
            Avatar(name: n.authorName, size: 42, fontSize: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(n.authorName, style: T.sans(size: 14, weight: FontWeight.w700, color: c.ink)),
                Text('@${n.username} · ${fullDate(n.publishedAt)} · ${readMinutes(n.content)} min read',
                    style: T.sans(size: 13, color: c.pencil)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        Text(n.title, style: T.hand(context, size: 38, color: c.ink, height: 1.02)),
        const SizedBox(height: 8),
        const Align(alignment: Alignment.centerLeft, child: Squiggle(width: 170)),
        const SizedBox(height: 16),
        SelectionArea(
          child: MarkdownView(
            markdown: n.content,
            fontSize: sizes[st.size],
            textColor: NgTheme.of(context).dark ? c.ink : const Color(0xFF262626),
            quotePaper: paper,
            onLink: openLink,
          ),
        ),
        if (n.tags.isNotEmpty) ...[
          const SizedBox(height: 16),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (var i = 0; i < n.tags.length; i++) TagChip('#${n.tags[i]}', variant: i.isEven ? Wob.a : Wob.b),
          ]),
        ],
        const SizedBox(height: 20),
        Row(children: [
          Expanded(child: NgButton(label: 'Copy link', kind: BtnKind.dark, onTap: _copy)),
          const SizedBox(width: 10),
          Expanded(child: NgButton(label: 'Share…', variant: Wob.b, onTap: _share)),
        ]),
        const SizedBox(height: 20),
        WobBox(
          variant: Wob.b,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          borderColor: c.rust,
          dashed: true,
          onTap: _toAuthor,
          semanticLabel: 'More from @${n.username}',
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('More from @${n.username}', style: T.hand(context, size: 21, color: c.ink)),
                Text(
                  st.publicCount < 0
                      ? 'See their public notes'
                      : '${st.publicCount} public ${st.publicCount == 1 ? 'note' : 'notes'}',
                  style: T.sans(size: 13, color: c.pencil),
                ),
              ]),
            ),
            NgIcon(NgIcons.chevron, size: 20, color: c.ink),
          ]),
        ),
        if (st.look?.badge ?? true) ...[
          const SizedBox(height: 24),
          Center(
            child: Text.rich(
              TextSpan(children: [
                const TextSpan(text: 'written in Notes'),
                TextSpan(text: 'Go', style: TextStyle(color: c.rust)),
              ]),
              style: T.handAlways(size: 17, color: c.pencil),
            ),
          ),
        ],
        if (widget.ownerNote == null) ...[
          const SizedBox(height: 14),
          Center(
            child: Tap(
              onTap: _report,
              label: 'Report this note',
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                child: Text('Report this note',
                    style: T.sans(
                        size: 12, color: c.pencil, decoration: TextDecoration.underline, decorationColor: c.pencil)),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// Opens an email to us with the note's link filled in (UGC reporting).
  void _report() {
    // On the web, open the mail app from this tab instead of a blank new tab.
    launchUrl(_vm.reportUri, mode: LaunchMode.externalApplication, webOnlyWindowName: '_self');
  }

  Widget _gate(BuildContext context, NgPalette c, PublicNote n, bool unlocking) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(28, 40, 28, 40),
      children: [
        Center(
          child: Tilt(
            deg: -2,
            child: Stack(clipBehavior: Clip.none, children: [
              WobBox(
                width: 220,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
                color: Ng.note,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  NgIcon(NgIcons.lockKey.replaceAll('stroke-width="1.8"', 'stroke-width="1.6"'),
                      size: 46, color: Ng.rust),
                  const SizedBox(height: 8),
                  Text(n.title, style: T.hand(context, size: 22, color: Ng.ink, height: 1.1)),
                ]),
              ),
              const Positioned(top: -9, left: 80, child: Tape(width: 60, height: 18, rotate: 3)),
            ]),
          ),
        ),
        const SizedBox(height: 24),
        HandTitle('This note has a password', size: 28, align: TextAlign.center),
        const SizedBox(height: 14),
        Text('@${n.username} shared it privately. Ask them for the password.',
            textAlign: TextAlign.center, style: T.sans(size: 14, color: c.pencil)),
        const SizedBox(height: 14),
        NgField(label: 'Password', controller: pw, obscure: true, fill: Ng.note),
        const SizedBox(height: 14),
        PrimaryButton(
          label: 'Open note',
          height: 52,
          fontSize: 22,
          expand: true,
          busy: unlocking,
          onTap: _unlock,
        ),
      ],
    );
  }
}
