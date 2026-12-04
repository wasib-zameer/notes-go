import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/text.dart';
import '../../../../core/widgets/icons.dart';
import '../../../../core/widgets/wobbly.dart';
import '../../data/models/note.dart';
import 'reminder_labels.dart';

Wob wobFor(int i) => i.isEven ? Wob.a : Wob.b;

/// How note cards are drawn (Themes & style → Note cards).
class CardLook {
  final double tilt; // multiplier on each note's natural tilt
  final double border;
  final Offset? shadow;
  const CardLook(this.tilt, this.border, this.shadow);

  static const scrapbook = CardLook(1, 1.5, null);
  static const tidy = CardLook(0, 1.5, null);
  static const bold = CardLook(.5, 2.2, Offset(3, 3));

  static CardLook byName(String name) => switch (name) {
        'tidy' => tidy,
        'bold' => bold,
        _ => scrapbook,
      };

  /// The style in use from Themes & style (Bold only while Pro).
  static CardLook of(BuildContext context) => byName(NgTheme.of(context).cardStyle);
}

/// Small bell + next ring time on a note card (struck through once it's rung).
class ReminderLine extends StatelessWidget {
  final Note note;
  const ReminderLine({super.key, required this.note});
  @override
  Widget build(BuildContext context) {
    final past = note.nextReminder() == null;
    final color = past ? Ng.pencil : Ng.rust;
    return Row(children: [
      NgIcon(NgIcons.bell, size: 13, color: color),
      const SizedBox(width: 4),
      Expanded(
        child: Text(
          noteReminderLabel(note, h24: MediaQuery.of(context).alwaysUse24HourFormat),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: T.sans(
            size: 12,
            weight: FontWeight.w500,
            color: color,
            decoration: past ? TextDecoration.lineThrough : TextDecoration.none,
            decorationColor: color,
          ),
        ),
      ),
    ]);
  }
}

/// Pinned strip card (168 wide, tape on top).
class PinnedCard extends StatelessWidget {
  final Note note;
  final VoidCallback onTap;
  const PinnedCard({super.key, required this.note, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final look = CardLook.of(context);
    return Tilt(
      deg: note.tilt * look.tilt,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          WobBox(
            width: 168,
            constraints: const BoxConstraints(minHeight: 112),
            padding: const EdgeInsets.fromLTRB(14, 18, 14, 12),
            color: note.paper,
            borderWidth: look.border,
            shadow: look.shadow,
            onTap: onTap,
            semanticLabel: '${note.displayTitle}, pinned',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(note.category.toUpperCase(), style: T.label(), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 6),
                Text(note.displayTitle,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: T.hand(context, size: 19, color: Ng.ink, height: 1.1)),
                const SizedBox(height: 10),
                Text(relTime(note.updatedAt), style: T.sans(size: 12, color: Ng.pencil)),
              ],
            ),
          ),
          const Positioned(top: -8, left: 0, right: 0, child: Center(child: Tape())),
        ],
      ),
    );
  }
}

class _PrivacyMark extends StatelessWidget {
  final Note note;
  const _PrivacyMark(this.note);
  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      NgIcon(note.isPublished ? NgIcons.globe : NgIcons.lock, size: 14, color: Ng.pencil),
      const SizedBox(width: 3),
      Text(note.privacyLabel, style: T.sans(size: 12, weight: FontWeight.w500, color: Ng.pencil)),
    ]);
  }
}

class FavStar extends StatelessWidget {
  final double size;
  final Color stroke;
  const FavStar({super.key, this.size = 16, this.stroke = Ng.ink});
  @override
  Widget build(BuildContext context) =>
      NgIcon(NgIcons.star, size: size, color: stroke, fill: Ng.kraft, semanticLabel: 'Favorite');
}

/// Grid card: category, star, title, 3-line snippet, dashed footer.
class GridNoteCard extends StatelessWidget {
  final Note note;
  final int index;
  final VoidCallback onTap;
  const GridNoteCard({super.key, required this.note, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final snippet = note.snippet;
    final look = CardLook.of(context);
    return Tilt(
      deg: note.tilt * look.tilt,
      child: WobBox(
        variant: wobFor(index),
        constraints: const BoxConstraints(minHeight: 168),
        padding: const EdgeInsets.fromLTRB(13, 14, 13, 12),
        color: note.paper,
        borderWidth: look.border,
        shadow: look.shadow,
        onTap: onTap,
        semanticLabel: note.displayTitle,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(
                child: Text(note.category.toUpperCase(),
                    style: T.label(), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              if (note.fav) const FavStar(),
            ]),
            const SizedBox(height: 7),
            Text(note.displayTitle,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: T.hand(context, size: 20, color: Ng.ink, height: 1.08)),
            if (snippet.isNotEmpty) ...[
              const SizedBox(height: 7),
              Text(snippet,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: T.sans(size: 13, color: Ng.body, height: 1.4)),
            ],
            const Spacer(),
            if (note.checklist.$2 > 0) ...[
              const SizedBox(height: 7),
              Row(children: [
                NgIcon(NgIcons.check, size: 13, color: note.checklist.$1 == note.checklist.$2 ? Ng.ok : Ng.ink),
                const SizedBox(width: 4),
                Text('${note.checklist.$1}/${note.checklist.$2} done',
                    style: T.sans(size: 12, weight: FontWeight.w700, color: Ng.ink)),
              ]),
            ],
            if (note.hasReminder) ...[
              const SizedBox(height: 7),
              ReminderLine(note: note),
            ],
            const SizedBox(height: 7),
            Container(height: 1.5, margin: const EdgeInsets.only(bottom: 7), child: const DashedLine(color: Ng.dashedLine)),
            Row(children: [
              Expanded(child: Text(relTime(note.updatedAt), style: T.sans(size: 12, color: Ng.pencil))),
              _PrivacyMark(note),
            ]),
          ],
        ),
      ),
    );
  }
}

/// Row used by the list view (and Trash).
class ListNoteRow extends StatelessWidget {
  final Note note;
  final int index;
  final VoidCallback? onTap;
  final Widget? trailing;
  final String? meta;
  const ListNoteRow({super.key, required this.note, required this.index, this.onTap, this.trailing, this.meta});

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    return WobBox(
      variant: Wob.b,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      color: c.note,
      borderColor: c.ink,
      onTap: onTap,
      semanticLabel: note.displayTitle,
      child: Row(children: [
        WobBox(
          width: 34,
          height: 40,
          color: note.paper,
          rotate: note.tilt * CardLook.of(context).tilt,
          borderColor: Ng.ink,
          borderWidth: CardLook.of(context).border,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(note.displayTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.hand(context, size: 19, color: c.ink, height: 1.1)),
            const SizedBox(height: 2),
            Text(meta ?? '${note.category} · ${relTime(note.updatedAt)} · ${note.privacyLabel}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: T.sans(size: 12, color: c.pencil)),
          ]),
        ),
        if (trailing != null)
          trailing!
        else ...[
          if (note.hasReminder) ...[
            NgIcon(NgIcons.bell, size: 15, color: reminderColor(context, note), semanticLabel: 'Has a reminder'),
            if (note.fav) const SizedBox(width: 6),
          ],
          if (note.fav) FavStar(stroke: c.ink),
        ],
      ]),
    );
  }
}

/// Two-up grid where cards in a row share the taller height (like CSS grid).
class NoteGrid extends StatelessWidget {
  final List<Note> notes;
  final void Function(Note) onOpen;
  const NoteGrid({super.key, required this.notes, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < notes.length; i += 2) {
      final a = notes[i];
      final b = i + 1 < notes.length ? notes[i + 1] : null;
      rows.add(IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: GridNoteCard(note: a, index: i, onTap: () => onOpen(a))),
          const SizedBox(width: 14),
          Expanded(
            child: b == null ? const SizedBox() : GridNoteCard(note: b, index: i + 1, onTap: () => onOpen(b)),
          ),
        ]),
      ));
      if (i + 2 < notes.length) rows.add(const SizedBox(height: 16));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }
}

/// Two stacked tilted papers with a big sketch icon (empty states).
class EmptyPapers extends StatelessWidget {
  final Color a;
  final Color b;
  final String icon;
  const EmptyPapers({super.key, required this.a, required this.b, required this.icon});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: 200,
        height: 170,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(left: 30, top: 14, child: WobBox(width: 140, height: 140, color: a, rotate: -7)),
          Positioned(
            left: 30,
            top: 14,
            child: Tilt(
              deg: 4,
              child: Stack(clipBehavior: Clip.none, children: [
                WobBox(
                  variant: Wob.b,
                  width: 140,
                  height: 140,
                  color: b,
                  alignment: Alignment.center,
                  child: NgIcon(icon.replaceAll('stroke-width="1.8"', 'stroke-width="1.2"'),
                      size: 74, color: Ng.ink),
                ),
                const Positioned(top: -9, left: 42, child: Tape(width: 56, height: 18, rotate: -4)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Illustration + title + body + optional CTA.
class EmptyState extends StatelessWidget {
  final Color a, b;
  final String icon;
  final String title;
  final String body;
  final Widget? action;
  const EmptyState({
    super.key,
    required this.a,
    required this.b,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        EmptyPapers(a: a, b: b, icon: icon),
        const SizedBox(height: 18),
        Text(title, textAlign: TextAlign.center, style: T.hand(context, size: 30, color: c.ink, height: 1.05)),
        const SizedBox(height: 12),
        Text(body, textAlign: TextAlign.center, style: T.sans(size: 15, height: 1.55, color: c.pencil)),
        if (action != null) ...[const SizedBox(height: 20), action!],
      ]),
    );
  }
}
