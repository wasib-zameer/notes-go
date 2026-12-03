import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/wobbly.dart';

// ───────────────────────────── inline ─────────────────────────────

final _inlineRe = RegExp(
  r'(\*\*([^*\n]+?)\*\*)' // 1,2 bold
  r'|(`([^`\n]+)`)' // 3,4 code
  r'|(\[([^\]\n]+)\]\(([^)\s]+)\))' // 5,6,7 link
  r'|((?<![\w*])\*(?![\s*])([^*\n]+?)\*(?![\w*]))' // 8,9 italic *
  r'|((?<!\w)_(?![\s_])([^_\n]+?)_(?!\w))' // 10,11 italic _
  r'|(https?://[^\s<>()]+[^\s<>().,;:!?"\x27])', // 12 bare url
);

typedef LinkTap = void Function(String url);

/// Builds inline spans for one run of text.
///
/// [showMarks] keeps the markdown characters (dimmed) — used by the live
/// editor so the text stays identical to what is stored. When false (reader),
/// marks are hidden and links become tappable via [onLink].
List<InlineSpan> inlineSpans(
  String text, {
  required TextStyle base,
  required Color linkColor,
  required bool showMarks,
  Color? dimColor,
  LinkTap? onLink,
  List<GestureRecognizer>? recognizers,
}) {
  final spans = <InlineSpan>[];
  final dim = base.copyWith(color: dimColor ?? base.color?.withValues(alpha: .45));
  final codeStyle = T.mono(size: (base.fontSize ?? 15) * .87, color: base.color).copyWith(
    backgroundColor: const Color(0x141A1A1A),
    height: base.height,
  );
  final linkStyle = base.copyWith(
    color: linkColor,
    decoration: TextDecoration.underline,
    decorationColor: linkColor,
  );

  GestureRecognizer? rec(String url) {
    if (onLink == null || showMarks) return null;
    final r = TapGestureRecognizer()..onTap = () => onLink(url);
    recognizers?.add(r);
    return r;
  }

  var i = 0;
  for (final m in _inlineRe.allMatches(text)) {
    if (m.start > i) spans.add(TextSpan(text: text.substring(i, m.start), style: base));
    if (m.group(1) != null) {
      final bold = base.copyWith(fontWeight: FontWeight.w700);
      if (showMarks) spans.add(TextSpan(text: '**', style: dim));
      spans.add(TextSpan(text: m.group(2), style: bold));
      if (showMarks) spans.add(TextSpan(text: '**', style: dim));
    } else if (m.group(3) != null) {
      if (showMarks) spans.add(TextSpan(text: '`', style: dim));
      spans.add(TextSpan(text: m.group(4), style: codeStyle));
      if (showMarks) spans.add(TextSpan(text: '`', style: dim));
    } else if (m.group(5) != null) {
      final url = m.group(7)!;
      if (showMarks) {
        spans.add(TextSpan(text: '[', style: dim));
        spans.add(TextSpan(text: m.group(6), style: linkStyle));
        spans.add(TextSpan(text: '](${m.group(7)})', style: dim));
      } else {
        spans.add(TextSpan(text: m.group(6), style: linkStyle, recognizer: rec(url)));
      }
    } else if (m.group(8) != null || m.group(10) != null) {
      final inner = m.group(9) ?? m.group(11)!;
      final mark = m.group(8) != null ? '*' : '_';
      final it = base.copyWith(fontStyle: FontStyle.italic);
      if (showMarks) spans.add(TextSpan(text: mark, style: dim));
      spans.add(TextSpan(text: inner, style: it));
      if (showMarks) spans.add(TextSpan(text: mark, style: dim));
    } else if (m.group(12) != null) {
      final url = m.group(12)!;
      spans.add(TextSpan(text: url, style: linkStyle, recognizer: rec(url)));
    }
    i = m.end;
  }
  if (i < text.length) spans.add(TextSpan(text: text.substring(i), style: base));
  return spans;
}

// ───────────────────────────── editor controller ─────────────────────────────

final _headingRe = RegExp(r'^(\s{0,3}#{1,6})(\s+)(.*)$');
final _listRe = RegExp(r'^(\s*)([-*+]|\d+[.)])(\s+)(\[[ xX]\]\s+)?(.*)$');
final _quoteRe = RegExp(r'^(\s*>\s?)(.*)$');

/// TextEditingController that paints markdown as you type ("Write" mode),
/// or shows the raw source in DM Mono ("Markdown" mode). The stored text is
/// always plain markdown, so both modes edit the same note.
class MarkdownEditingController extends TextEditingController {
  MarkdownEditingController({super.text});

  bool rich = true;
  BuildContext? hostContext;

  static const ink = Color(0xFF1A1A1A);
  static const dimC = Color(0x8C4A4A4A);

  // No height multiplier on the text itself: the 28pt ruled lines come from
  // the TextField's forced strut, so the selection highlight stays tight to
  // the words instead of filling the whole ruled row.
  TextStyle get bodyStyle => T.sans(size: 15, color: ink);
  TextStyle get monoStyle => T.mono(size: 13, color: ink);

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    if (!rich) return TextSpan(text: text, style: monoStyle);
    final lines = text.split('\n');
    final children = <InlineSpan>[];
    var inCode = false;
    final body = bodyStyle;
    final dim = body.copyWith(color: dimC);

    for (var li = 0; li < lines.length; li++) {
      final line = lines[li];
      final nl = li < lines.length - 1 ? '\n' : '';
      if (line.trimLeft().startsWith('```')) {
        inCode = !inCode;
        children.add(TextSpan(text: '$line$nl', style: T.mono(size: 13, color: dimC)));
        continue;
      }
      if (inCode) {
        children.add(TextSpan(
          text: '$line$nl',
          style: T.mono(size: 13, color: ink).copyWith(backgroundColor: const Color(0x121A1A1A)),
        ));
        continue;
      }
      final h = _headingRe.firstMatch(line);
      if (h != null) {
        final level = h.group(1)!.trim().length;
        final size = level == 1 ? 27.0 : (level == 2 ? 24.0 : 21.0);
        final hs = T.hand(context, size: size, color: ink);
        children.add(TextSpan(text: '${h.group(1)}${h.group(2)}', style: dim.copyWith(fontSize: 13)));
        children.addAll(inlineSpans(h.group(3)!, base: hs, linkColor: Ng.rust, showMarks: true, dimColor: dimC));
        if (nl.isNotEmpty) children.add(TextSpan(text: nl, style: body));
        continue;
      }
      final l = _listRe.firstMatch(line);
      if (l != null) {
        children.add(TextSpan(text: l.group(1), style: body));
        children.add(TextSpan(
            text: l.group(2), style: body.copyWith(color: Ng.rust, fontWeight: FontWeight.w700)));
        children.add(TextSpan(text: l.group(3), style: body));
        final box = l.group(4);
        final done = box != null && box.toLowerCase().contains('x');
        if (box != null) {
          children.add(TextSpan(
              text: box, style: body.copyWith(color: Ng.rust, fontWeight: FontWeight.w700, letterSpacing: .5)));
        }
        final itemStyle = done
            ? body.copyWith(
                color: const Color(0xFF6A6A6A),
                decoration: TextDecoration.lineThrough,
                decorationColor: const Color(0xFF6A6A6A))
            : body;
        children.addAll(inlineSpans(l.group(5)!, base: itemStyle, linkColor: Ng.rust, showMarks: true, dimColor: dimC));
        if (nl.isNotEmpty) children.add(TextSpan(text: nl, style: body));
        continue;
      }
      final q = _quoteRe.firstMatch(line);
      if (q != null) {
        children.add(TextSpan(text: q.group(1), style: body.copyWith(color: Ng.rust, fontWeight: FontWeight.w700)));
        children.addAll(inlineSpans(q.group(2)!,
            base: body.copyWith(fontStyle: FontStyle.italic), linkColor: Ng.rust, showMarks: true, dimColor: dimC));
        if (nl.isNotEmpty) children.add(TextSpan(text: nl, style: body));
        continue;
      }
      children.addAll(inlineSpans(line, base: body, linkColor: Ng.rust, showMarks: true, dimColor: dimC));
      if (nl.isNotEmpty) children.add(TextSpan(text: nl, style: body));
    }
    return TextSpan(style: body, children: children);
  }

  // ───── toolbar actions ─────

  (int, int) _lineBounds(int offset) {
    final t = text;
    final o = offset < 0 ? 0 : (offset > t.length ? t.length : offset);
    final start = o == 0 ? 0 : t.lastIndexOf('\n', o - 1) + 1;
    var end = t.indexOf('\n', o);
    if (end < 0) end = t.length;
    return (start, end);
  }

  TextSelection get _sel {
    final s = selection;
    if (!s.isValid) return TextSelection.collapsed(offset: text.length);
    return s;
  }

  void _replace(int start, int end, String insert, {int? selStart, int? selEnd}) {
    final t = text.replaceRange(start, end, insert);
    value = TextEditingValue(
      text: t,
      selection: TextSelection(
        baseOffset: selStart ?? start + insert.length,
        extentOffset: selEnd ?? selStart ?? start + insert.length,
      ),
    );
  }

  /// Wraps the selection with [mark] (bold **, italic _), or inserts a pair.
  void wrap(String mark, {String placeholder = 'text'}) {
    final s = _sel;
    final a = s.start, b = s.end;
    final selected = text.substring(a, b);
    // Unwrap when already wrapped.
    if (a >= mark.length &&
        b + mark.length <= text.length &&
        text.substring(a - mark.length, a) == mark &&
        text.substring(b, b + mark.length) == mark) {
      _replace(a - mark.length, b + mark.length, selected,
          selStart: a - mark.length, selEnd: b - mark.length);
      return;
    }
    final inner = selected.isEmpty ? placeholder : selected;
    _replace(a, b, '$mark$inner$mark', selStart: a + mark.length, selEnd: a + mark.length + inner.length);
  }

  /// Toggles a line prefix ("## ", "- ") on every selected line.
  void togglePrefix(String prefix, {bool numbered = false}) {
    final s = _sel;
    final (start, _) = _lineBounds(s.start);
    final (_, end) = _lineBounds(s.end);
    final lines = text.substring(start, end).split('\n');
    final numRe = RegExp(r'^\d+[.)]\s+');
    final strip = RegExp(r'^(#{1,6}\s+|[-*+]\s+|\d+[.)]\s+)');
    final allHave = lines.every((l) => numbered ? numRe.hasMatch(l) : l.startsWith(prefix));
    var n = 0;
    final out = lines.map((l) {
      if (allHave) return numbered ? l.replaceFirst(numRe, '') : l.substring(prefix.length);
      final bare = l.replaceFirst(strip, '');
      n++;
      return numbered ? '$n. $bare' : '$prefix$bare';
    }).join('\n');
    _replace(start, end, out);
  }

  static final _checkRe = RegExp(r'^(\s*)([-*+])(\s+)\[([ xX])\](\s+)');

  /// Turns the selected lines into tick boxes ("- [ ] "), or back to text.
  void toggleChecklist() {
    final s = _sel;
    final (start, _) = _lineBounds(s.start);
    final (_, end) = _lineBounds(s.end);
    final lines = text.substring(start, end).split('\n');
    final allChecks = lines.every((l) => _checkRe.hasMatch(l));
    final strip = RegExp(r'^\s*([-*+]\s+(\[[ xX]\]\s+)?|\d+[.)]\s+|#{1,6}\s+)');
    final out = lines
        .map((l) => allChecks ? l.replaceFirst(_checkRe, '') : '- [ ] ${l.replaceFirst(strip, '')}')
        .join('\n');
    final caret = start + out.length;
    _replace(start, end, out, selStart: caret, selEnd: caret);
  }

  /// Tapping the [ ] of a tick-box line ticks / unticks it.
  /// Returns true when a box was toggled.
  bool toggleCheckAtCaret() {
    final s = selection;
    if (!s.isValid || !s.isCollapsed) return false;
    final (ls, le) = _lineBounds(s.start);
    final line = text.substring(ls, le);
    final m = _checkRe.firstMatch(line);
    if (m == null) return false;
    final boxStart = ls + m.group(1)!.length + m.group(2)!.length + m.group(3)!.length; // at "["
    final boxEnd = boxStart + 3; // after "]"
    if (s.start < boxStart - 2 || s.start > boxEnd) return false;
    final ticked = m.group(4)!.trim().isNotEmpty;
    final t = text.replaceRange(boxStart + 1, boxStart + 2, ticked ? ' ' : 'x');
    value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: le));
    return true;
  }

  void insertLink(String label, String url) {
    final s = _sel;
    final l = label.trim().isEmpty ? url : label.trim();
    final md = '[$l]($url)';
    _replace(s.start, s.end, md);
  }

  void insertCode() {
    final s = _sel;
    final selected = text.substring(s.start, s.end);
    if (selected.isNotEmpty && !selected.contains('\n')) {
      wrap('`', placeholder: 'code');
      return;
    }
    final (ls, _) = _lineBounds(s.start);
    final atLineStart = s.start == ls;
    final before = atLineStart ? '' : '\n';
    final inner = selected.isEmpty ? 'code' : selected;
    final block = '$before```\n$inner\n```\n';
    final innerStart = s.start + before.length + 4;
    _replace(s.start, s.end, block, selStart: innerStart, selEnd: innerStart + inner.length);
  }

  /// Is the caret inside **bold** / _italic_ on its line? (toolbar pressed state)
  bool caretInside(String mark) {
    final s = _sel;
    final (ls, _) = _lineBounds(s.start);
    final end = s.start < ls ? ls : (s.start > text.length ? text.length : s.start);
    final before = text.substring(ls, end);
    if (mark == '**') return '**'.allMatches(before).length.isOdd;
    final singles = before.replaceAll('**', '');
    return (RegExp(r'(?<!\w)_|_(?!\w)').allMatches(singles).length +
            RegExp(r'\*').allMatches(singles).length)
        .isOdd;
  }
}

// ───────────────────────────── reader ─────────────────────────────

enum _B { heading, para, bullet, ordered, code, quote, rule }

class _Block {
  final _B kind;
  final String text;
  final int level;
  final String marker;
  _Block(this.kind, this.text, {this.level = 0, this.marker = ''});
}

List<_Block> _parseBlocks(String md) {
  final out = <_Block>[];
  final lines = md.replaceAll('\r\n', '\n').split('\n');
  final para = <String>[];
  final quote = <String>[];
  void flushPara() {
    if (para.isNotEmpty) out.add(_Block(_B.para, para.join('\n')));
    para.clear();
  }

  void flushQuote() {
    if (quote.isNotEmpty) out.add(_Block(_B.quote, quote.join('\n')));
    quote.clear();
  }

  var i = 0;
  while (i < lines.length) {
    final line = lines[i];
    final trimmed = line.trim();
    if (trimmed.startsWith('```')) {
      flushPara();
      flushQuote();
      final buf = <String>[];
      i++;
      while (i < lines.length && !lines[i].trim().startsWith('```')) {
        buf.add(lines[i]);
        i++;
      }
      out.add(_Block(_B.code, buf.join('\n')));
      i++;
      continue;
    }
    if (trimmed.isEmpty) {
      flushPara();
      flushQuote();
      i++;
      continue;
    }
    if (RegExp(r'^(-{3,}|\*{3,}|_{3,})$').hasMatch(trimmed)) {
      flushPara();
      flushQuote();
      out.add(_Block(_B.rule, ''));
      i++;
      continue;
    }
    final h = _headingRe.firstMatch(line);
    if (h != null) {
      flushPara();
      flushQuote();
      out.add(_Block(_B.heading, h.group(3)!, level: h.group(1)!.trim().length));
      i++;
      continue;
    }
    final q = _quoteRe.firstMatch(line);
    if (q != null) {
      flushPara();
      quote.add(q.group(2)!);
      i++;
      continue;
    }
    final l = _listRe.firstMatch(line);
    if (l != null) {
      flushPara();
      flushQuote();
      final m = l.group(2)!;
      final ordered = RegExp(r'^\d').hasMatch(m);
      var marker = ordered ? m.replaceAll(')', '.') : '•';
      final check = l.group(4);
      if (check != null) marker = check.toLowerCase().contains('x') ? '☑' : '☐';
      out.add(_Block(ordered ? _B.ordered : _B.bullet, l.group(5)!,
          marker: marker, level: (l.group(1)!.length / 2).floor()));
      i++;
      continue;
    }
    flushQuote();
    para.add(line);
    i++;
  }
  flushPara();
  flushQuote();
  return out;
}

/// Read-only rendering of a note's markdown in the NotesGo style.
class MarkdownView extends StatefulWidget {
  final String markdown;
  final double fontSize;
  final Color textColor;
  final Color quotePaper;
  final LinkTap? onLink;
  const MarkdownView({
    super.key,
    required this.markdown,
    this.fontSize = 15,
    this.textColor = const Color(0xFF262626),
    this.quotePaper = const Color(0xFFE4EEDA),
    this.onLink,
  });

  @override
  State<MarkdownView> createState() => _MarkdownViewState();
}

class _MarkdownViewState extends State<MarkdownView> {
  final List<GestureRecognizer> _recs = [];

  void _clear() {
    for (final r in _recs) {
      r.dispose();
    }
    _recs.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    final c = NgTheme.colors(context);
    final blocks = _parseBlocks(widget.markdown);
    // Roomy 1.7 line spacing comes from a strut, so selecting text in the
    // reader highlights just the words.
    final base = T.sans(size: widget.fontSize, color: widget.textColor);
    final strut = StrutStyle(fontSize: widget.fontSize, height: 1.7, forceStrutHeight: true);
    final link = c.rust;
    List<InlineSpan> spans(String t, TextStyle s) =>
        inlineSpans(t, base: s, linkColor: link, showMarks: false, onLink: widget.onLink, recognizers: _recs);

    final children = <Widget>[];
    for (final b in blocks) {
      switch (b.kind) {
        case _B.heading:
          final size = b.level == 1 ? 30.0 : (b.level == 2 ? 26.0 : 22.0);
          children.add(Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text.rich(TextSpan(children: spans(b.text, T.hand(context, size: size, color: c.ink, height: 1.15)))),
          ));
          break;
        case _B.para:
          children.add(Text.rich(TextSpan(children: spans(b.text, base)), strutStyle: strut));
          break;
        case _B.bullet:
        case _B.ordered:
          children.add(Padding(
            padding: EdgeInsets.only(left: 4.0 + b.level * 18),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 24,
                child: Text(b.marker,
                    strutStyle: strut, style: base.copyWith(color: link, fontWeight: FontWeight.w700)),
              ),
              Expanded(child: Text.rich(TextSpan(children: spans(b.text, base)), strutStyle: strut)),
            ]),
          ));
          break;
        case _B.code:
          children.add(Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0x121A1A1A),
              border: Border.all(color: const Color(0x591A1A1A), width: 1.5),
            ),
            child: SelectableText(b.text, style: T.mono(size: 13, color: widget.textColor, height: 20 / 13)),
          ));
          break;
        case _B.quote:
          children.add(Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Transform.rotate(
              angle: -.8 * 3.14159 / 180,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                decoration: ShapeDecoration(
                  color: widget.quotePaper,
                  shape: const WobblyBorder(),
                ),
                child: Text.rich(TextSpan(
                    children: spans(b.text, T.hand(context, size: 23, color: Ng.ink, height: 1.25)))),
              ),
            ),
          ));
          break;
        case _B.rule:
          children.add(Container(height: 1.5, color: c.sand));
          break;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 14),
          children[i],
        ]
      ],
    );
  }
}
