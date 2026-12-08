import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../widgets/tick_box.dart';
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

/// Markdown characters the live editor keeps in the text but does not show:
/// laid out at (almost) zero width and never painted.
const hiddenMarkStyle = TextStyle(fontSize: .01, color: Color(0x00000000), letterSpacing: 0, wordSpacing: 0);

/// Builds inline spans for one run of text.
///
/// [showMarks] keeps the markdown characters in the spans — used by the live
/// editor so the text stays identical to what is stored. They are dimmed, or
/// invisible with [hideMarks]. When false (reader), marks are left out and
/// links become tappable via [onLink].
List<InlineSpan> inlineSpans(
  String text, {
  required TextStyle base,
  required Color linkColor,
  required bool showMarks,
  bool hideMarks = false,
  Color? dimColor,
  LinkTap? onLink,
  List<GestureRecognizer>? recognizers,
}) {
  final spans = <InlineSpan>[];
  final dim = hideMarks ? hiddenMarkStyle : base.copyWith(color: dimColor ?? base.color?.withValues(alpha: .45));
  // Built only when a line has `code` (this runs for every line on every keystroke).
  TextStyle codeStyle() => T.mono(size: (base.fontSize ?? 15) * .87, color: base.color).copyWith(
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
      spans.add(TextSpan(text: m.group(4), style: codeStyle()));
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
final _listRe = RegExp(r'^(\s*)([-*+]|\d+[.)])(\s+)(\[[ xX]\](?:\s+|$))?(.*)$');
final _quoteRe = RegExp(r'^(\s*>\s?)(.*)$');

// Line markers the editor understands (single lines, no "\n").
final _checkLineRe = RegExp(r'^(\s*)[-*+](\s+)\[([ xX])\](?=\s|$)\s*');
final _bulletLineRe = RegExp(r'^(\s*)[-*+]\s+');
final _orderedLineRe = RegExp(r'^(\s*)(\d{1,9})[.)]\s+');
final _quoteLineRe = RegExp(r'^(\s*)>\s?');

bool _isFence(String line) => line.trimLeft().startsWith('```');

enum _Mk { bullet, check, ordered, quote }

/// Where a list / quote line's marker sits: the words start at [textStart].
class _Marker {
  final _Mk kind;
  final int indent; // leading whitespace
  final int textStart;
  final bool done; // check: ticked
  final int number; // ordered: the item number
  const _Marker(this.kind, this.indent, this.textStart, {this.done = false, this.number = 0});

  /// Drawn as a dot / box / bar in Write mode (numbers stay as typed).
  bool get drawn => kind != _Mk.ordered;
}

_Marker? _markerOf(String line) {
  var m = _checkLineRe.firstMatch(line);
  if (m != null) return _Marker(_Mk.check, m[1]!.length, m.end, done: m[3] != ' ');
  m = _bulletLineRe.firstMatch(line);
  if (m != null) return _Marker(_Mk.bullet, m[1]!.length, m.end);
  m = _orderedLineRe.firstMatch(line);
  if (m != null) return _Marker(_Mk.ordered, m[1]!.length, m.end, number: int.parse(m[2]!));
  m = _quoteLineRe.firstMatch(line);
  if (m != null) return _Marker(_Mk.quote, m[1]!.length, m.end);
  return null;
}

/// One inline format: its marks sit at [start, innerStart) and [innerEnd, end).
class _Fmt {
  final String kind; // b bold · i italic · c code · l link
  final int start, innerStart, innerEnd, end;
  const _Fmt(this.kind, this.start, this.innerStart, this.innerEnd, this.end);

  bool inMarks(int p) => (p >= start && p < innerStart) || (p >= innerEnd && p < end);
}

/// The formats in [s] (same matches [inlineSpans] draws), shifted by [offset].
List<_Fmt> _formatsIn(String s, int offset) {
  final out = <_Fmt>[];
  for (final m in _inlineRe.allMatches(s)) {
    final a = offset + m.start, e = offset + m.end;
    if (m.group(1) != null) {
      out.add(_Fmt('b', a, a + 2, e - 2, e));
    } else if (m.group(3) != null) {
      out.add(_Fmt('c', a, a + 1, e - 1, e));
    } else if (m.group(5) != null) {
      out.add(_Fmt('l', a, a + 1, a + 1 + m.group(6)!.length, e));
    } else if (m.group(8) != null || m.group(10) != null) {
      out.add(_Fmt('i', a, a + 1, e - 1, e));
    }
  }
  return out;
}

/// How Write mode shows one line. Offsets are within the line.
class _Line {
  final bool fence; // a ``` line
  final bool code; // inside a code block
  final int head; // heading: length of the hidden "## " (0 = not a heading)
  final _Marker? marker; // list / quote marker
  final List<_Fmt> fmts; // inline formats (their marks are hidden)
  const _Line({this.fence = false, this.code = false, this.head = 0, this.marker, this.fmts = const []});

  /// Ranges the caret may not sit inside (start, end exclusive). With `lead`
  /// the start is off limits too: a hidden "## " looks the same either side.
  List<(int, int, bool)> zones(String line) {
    if (fence) {
      final f = line.indexOf('`');
      return [(f, f + 3, false)];
    }
    if (code) return const [];
    return [
      if (head > 0) (0, head, true),
      if (marker != null && marker!.drawn) (marker!.indent, marker!.textStart, false),
      for (final f in fmts) ...[(f.start, f.innerStart, false), (f.innerEnd, f.end, false)],
    ];
  }
}

_Line _lineOf(String line, bool inCode) {
  if (_isFence(line)) return const _Line(fence: true);
  if (inCode) return const _Line(code: true);
  final h = _headingRe.firstMatch(line);
  if (h != null) {
    final head = h[1]!.length + h[2]!.length;
    return _Line(head: head, fmts: _formatsIn(h[3]!, head));
  }
  final mk = _markerOf(line);
  if (mk != null) return _Line(marker: mk, fmts: _formatsIn(line.substring(mk.textStart), mk.textStart));
  return _Line(fmts: _formatsIn(line, 0));
}

/// Is the line starting at [ls] inside a ``` code block?
bool _inCodeAt(String t, int ls) {
  var inCode = false;
  var i = 0;
  while (i < ls) {
    var e = t.indexOf('\n', i);
    if (e < 0 || e > ls) e = ls;
    if (_isFence(t.substring(i, e))) inCode = !inCode;
    i = e + 1;
  }
  return inCode;
}

/// Start and end of the line holding [offset] in [t].
(int, int) _bounds(String t, int offset) {
  final o = offset < 0 ? 0 : (offset > t.length ? t.length : offset);
  final start = o == 0 ? 0 : t.lastIndexOf('\n', o - 1) + 1;
  var end = t.indexOf('\n', o);
  if (end < 0) end = t.length;
  return (start, end);
}

TextEditingValue _at(String text, int caret) =>
    TextEditingValue(text: text, selection: TextSelection.collapsed(offset: caret));

/// TextEditingController that shows markdown formatted as you type ("Write"
/// mode), or the raw source in DM Mono ("Markdown" mode). The stored text is
/// always plain markdown, so both modes edit the same note.
///
/// In Write mode the markdown characters are kept in the text but not shown:
/// **bold**, _italic_, `code`, [links](…) and "## " headings only show their
/// formatting; "- " is drawn as a dot, "- [ ] " as a tick box (tap to tick),
/// "> " as a bar and ``` fences as a small tag. A drawn mark stands in for
/// exactly one character and the rest are laid out at zero width, so caret
/// offsets still match the stored text. Caret moves, Backspace and Enter
/// treat the hidden characters as part of what they belong to.
class MarkdownEditingController extends TextEditingController {
  MarkdownEditingController({super.text});

  bool rich = true;

  static const ink = Color(0xFF1A1A1A);
  static const dimC = Color(0x8C4A4A4A);
  static const doneC = Color(0xFF6A6A6A);

  /// Body line spacing: 28pt rows (the ruled paper's line gap).
  static const richStrut = StrutStyle(fontSize: 15, height: 28 / 15, forceStrutHeight: true);
  static const rawStrut = StrutStyle(fontSize: 13, height: 28 / 13, forceStrutHeight: true);
  static const rowHeight = 28.0;

  // No height multiplier on the text itself: the 28pt rows come from the
  // TextField's forced strut, so the selection highlight stays tight to the
  // words instead of filling the whole ruled row.
  late final TextStyle bodyStyle = T.sans(size: 15, color: ink);
  late final TextStyle monoStyle = T.mono(size: 13, color: ink);
  late final TextStyle _codeLine = T.mono(size: 13, color: ink).copyWith(backgroundColor: const Color(0x121A1A1A));
  late final TextStyle _fence = T.mono(size: 13, color: dimC);

  TextStyle get style => rich ? bodyStyle : monoStyle;
  StrutStyle get strut => rich ? richStrut : rawStrut;

  /// Input formatter for the body field: list-aware Enter, and Backspace that
  /// works on what you see (see [_smartEdit]).
  late final TextInputFormatter listFormatter = TextInputFormatter.withFunction(
    (oldValue, newValue) => _smartEdit(oldValue, newValue) ?? newValue,
  );

  /// Keeps the caret out of hidden characters (Write mode): it lands after
  /// them, or before them when moving left.
  @override
  set value(TextEditingValue newValue) => super.value = rich ? _snapCaret(newValue) : newValue;

  TextEditingValue _snapCaret(TextEditingValue v) {
    final s = v.selection;
    if (!s.isValid || !s.isCollapsed || s.baseOffset > v.text.length) return v;
    if (v.composing.isValid && !v.composing.isCollapsed) return v;
    final t = v.text, c = s.baseOffset;
    final (ls, le) = _bounds(t, c);
    final line = t.substring(ls, le);
    final old = value.selection;
    for (final (a, b, lead) in _lineOf(line, _inCodeAt(t, ls)).zones(line)) {
      final p = c - ls;
      if (!((p > a && p < b) || (lead && p == a))) continue;
      final back = value.text == t && old.isValid && old.isCollapsed && old.baseOffset >= ls + b && old.baseOffset <= le;
      final to = !back ? ls + b : (lead ? (ls > 0 ? ls - 1 : ls + b) : ls + a);
      return v.copyWith(selection: TextSelection.collapsed(offset: to, affinity: s.affinity));
    }
    return v;
  }

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    if (!rich) return TextSpan(text: text, style: monoStyle);
    final lines = text.split('\n');
    final children = <InlineSpan>[];
    var inCode = false;
    final body = bodyStyle;
    final marker = body.copyWith(color: Ng.rust, fontWeight: FontWeight.w700);
    List<InlineSpan> inline(String t, TextStyle base) =>
        inlineSpans(t, base: base, linkColor: Ng.rust, showMarks: true, hideMarks: true);

    var pos = 0;
    for (var li = 0; li < lines.length; li++) {
      final line = lines[li];
      final start = pos;
      pos += line.length + 1;
      final nl = li < lines.length - 1 ? '\n' : '';
      final info = _lineOf(line, inCode);
      if (info.fence) {
        inCode = !inCode;
        final f = line.indexOf('`');
        if (f > 0) children.add(TextSpan(text: line.substring(0, f), style: _fence));
        children.add(WidgetSpan(alignment: PlaceholderAlignment.middle, child: _FenceTag(opening: inCode)));
        children.add(TextSpan(text: line.substring(f + 1, f + 3), style: hiddenMarkStyle));
        children.add(TextSpan(text: '${line.substring(f + 3)}$nl', style: _fence));
        continue;
      }
      if (info.code) {
        children.add(TextSpan(text: '$line$nl', style: _codeLine));
        continue;
      }
      if (info.head > 0) {
        final level = line.substring(0, info.head).trim().length;
        final size = level == 1 ? 27.0 : (level == 2 ? 24.0 : 21.0);
        children.add(TextSpan(text: line.substring(0, info.head), style: hiddenMarkStyle));
        children.addAll(inline(line.substring(info.head), T.hand(context, size: size, color: ink)));
        if (nl.isNotEmpty) children.add(TextSpan(text: nl, style: body));
        continue;
      }
      final mk = info.marker;
      if (mk != null) {
        // Wider indent so nested items read as nested.
        if (mk.indent > 0) {
          children.add(TextSpan(text: line.substring(0, mk.indent), style: body.copyWith(letterSpacing: 6)));
        }
        var itemStyle = body;
        switch (mk.kind) {
          case _Mk.check:
            final boxEnd = line.indexOf(']', mk.indent) + 1;
            children.add(WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: _EditorTickBox(done: mk.done, onTap: () => toggleCheckAt(start)),
            ));
            children.add(TextSpan(text: line.substring(mk.indent + 1, boxEnd), style: hiddenMarkStyle));
            children.add(TextSpan(text: line.substring(boxEnd, mk.textStart), style: body));
            if (mk.done) {
              itemStyle = body.copyWith(color: doneC, decoration: TextDecoration.lineThrough, decorationColor: doneC);
            }
          case _Mk.bullet:
            children.add(WidgetSpan(alignment: PlaceholderAlignment.middle, child: _BulletDot(level: mk.indent ~/ 2)));
            children.add(TextSpan(text: line.substring(mk.indent + 1, mk.textStart), style: body));
          case _Mk.ordered:
            final numEnd = mk.indent + '${mk.number}'.length + 1;
            children.add(TextSpan(text: line.substring(mk.indent, numEnd), style: marker));
            children.add(TextSpan(text: line.substring(numEnd, mk.textStart), style: body));
          case _Mk.quote:
            children.add(const WidgetSpan(alignment: PlaceholderAlignment.middle, child: _QuoteBar()));
            children.add(TextSpan(text: line.substring(mk.indent + 1, mk.textStart), style: body));
            itemStyle = body.copyWith(fontStyle: FontStyle.italic, color: const Color(0xFF3A3A3A));
        }
        children.addAll(inline(line.substring(mk.textStart), itemStyle));
        if (nl.isNotEmpty) children.add(TextSpan(text: nl, style: body));
        continue;
      }
      children.addAll(inline(line, body));
      if (nl.isNotEmpty) children.add(TextSpan(text: nl, style: body));
    }
    return TextSpan(style: body, children: children);
  }

  // ───── smart typing ─────

  /// Enter and Backspace that work on what you see. Returns null to keep [n].
  TextEditingValue? _smartEdit(TextEditingValue o, TextEditingValue n) {
    final os = o.selection, ns = n.selection;
    if (!os.isValid || !os.isCollapsed || !ns.isValid || !ns.isCollapsed) return null;
    final ot = o.text, nt = n.text, at = os.baseOffset;
    if (at > ot.length) return null;
    // One newline typed at the caret.
    if (nt.length == ot.length + 1 &&
        ns.baseOffset == at + 1 &&
        nt.codeUnitAt(at) == 0x0A &&
        nt.startsWith(ot.substring(0, at)) &&
        nt.endsWith(ot.substring(at))) {
      return _enter(ot, at);
    }
    // One character deleted just before the caret (Write mode only: in
    // Markdown mode every character is visible and edited one by one).
    if (rich &&
        at > 0 &&
        nt.length == ot.length - 1 &&
        ns.baseOffset == at - 1 &&
        nt.startsWith(ot.substring(0, at - 1)) &&
        nt.endsWith(ot.substring(at))) {
      return _backspace(ot, at);
    }
    return null;
  }

  /// Enter inside a list item starts the next item ("- ", "- [ ] ", "2. ",
  /// "> "); on an empty item it steps out one level, or ends the list.
  /// In Write mode it also keeps **bold** and friends whole (closing and
  /// reopening them around the break) and adds a line above a heading when
  /// the caret is at its start.
  TextEditingValue? _enter(String t, int at) {
    final (ls, le) = _bounds(t, at);
    final line = t.substring(ls, le);
    final info = _lineOf(line, _inCodeAt(t, ls));
    if (info.fence || info.code) return null;
    final c = at - ls;
    if (rich && info.head > 0 && c <= info.head) {
      if (line.substring(info.head).trim().isEmpty) return _at(t.replaceRange(ls, le, ''), ls);
      return _at(t.replaceRange(ls, ls, '\n'), at + 1);
    }
    final mk = info.marker;
    if (mk != null && c < mk.textStart) return null;
    if (mk != null && line.substring(mk.textStart).trim().isEmpty) {
      final String out;
      if (mk.indent > 0 && mk.kind != _Mk.quote) {
        out = line.substring(line.startsWith('\t') ? 1 : (mk.indent >= 2 ? 2 : 1));
      } else {
        out = '';
      }
      return _at(t.replaceRange(ls, le, out), ls + out.length);
    }
    // Where the line breaks, keeping inline formats whole.
    var ip = c;
    var close = '', open = '';
    if (rich) {
      for (final f in info.fmts) {
        if (c == f.innerStart) {
          ip = f.start;
        } else if (c == f.innerEnd) {
          ip = f.end;
        } else if (c > f.innerStart && c < f.innerEnd && f.kind != 'l') {
          close = line.substring(f.innerEnd, f.end);
          open = line.substring(f.start, f.innerStart);
        } else {
          continue;
        }
        break;
      }
    }
    final head = mk == null ? '' : line.substring(0, mk.textStart);
    final next = switch (mk?.kind) {
      null => '',
      _Mk.check => '${head.substring(0, head.indexOf('['))}[ ] ',
      _Mk.ordered => head.replaceFirst(RegExp(r'\d+'), '${mk!.number + 1}'),
      _ => head,
    };
    final ins = '$close\n$next$open';
    if (ins == '\n' && ip == c) return null; // a plain newline
    var out = t.replaceRange(ls + ip, ls + ip, ins);
    final caret = ls + ip + ins.length;
    if (mk?.kind == _Mk.ordered) out = _renumberAfter(out, caret, mk!.indent, mk.number + 2);
    return _at(out, caret);
  }

  /// Numbers the ordered items that follow the line holding [offset]
  /// (same indent) from [next] on; nested lines in between are skipped.
  static String _renumberAfter(String t, int offset, int indent, int next) {
    var (_, i) = _bounds(t, offset);
    final buf = StringBuffer(t.substring(0, i));
    while (i < t.length) {
      final s = i + 1;
      var e = t.indexOf('\n', s);
      if (e < 0) e = t.length;
      var line = t.substring(s, e);
      final m = _orderedLineRe.firstMatch(line);
      if (m != null && m[1]!.length == indent) {
        line = '${m[1]}$next${line.substring(m[1]!.length + m[2]!.length)}';
        next++;
      } else {
        final lead = line.length - line.trimLeft().length;
        if (line.trim().isEmpty || lead <= indent) break;
      }
      buf
        ..write('\n')
        ..write(line);
      i = e;
    }
    buf.write(t.substring(i));
    return buf.toString();
  }

  /// Backspace on what you see: hidden marks are skipped, so it deletes the
  /// visible character before them (or the whole format when that was its
  /// last character). Right after a heading, bullet, tick box, quote or
  /// number it removes that marker and keeps the words.
  TextEditingValue? _backspace(String t, int at) {
    final (ls, le) = _bounds(t, at);
    if (at == ls) return _joinLines(t, ls);
    final line = t.substring(ls, le);
    final info = _lineOf(line, _inCodeAt(t, ls));
    if (info.code) return null;
    if (info.fence) {
      final f = line.indexOf('`');
      final d = at - 1 - ls;
      return d >= f && d < f + 3 ? _fenceBackspace(t, ls, le) : null;
    }
    TextEditingValue cut(int a, int b) => _at(t.replaceRange(ls + a, ls + b, ''), ls + a);
    final mk = info.marker;
    var p = at - 1 - ls; // the character this Backspace is for
    while (true) {
      if (p < 0) return ls > 0 ? (_joinLines(t, ls) ?? _at(t.replaceRange(ls - 1, ls, ''), ls - 1)) : _at(t, ls);
      if (info.head > 0 && p < info.head) return cut(0, info.head);
      if (mk != null) {
        if (mk.drawn && p >= mk.indent && p < mk.textStart) return cut(mk.indent, mk.textStart);
        if (!mk.drawn && p == mk.textStart - 1) return cut(mk.indent, mk.textStart);
      }
      final f = info.fmts.where((f) => f.inMarks(p)).firstOrNull;
      if (f == null) break;
      p = p >= f.innerEnd ? f.innerEnd - 1 : f.start - 1;
    }
    final only = info.fmts.where((f) => f.innerStart == p && f.innerEnd == p + 1).firstOrNull;
    if (only != null) return cut(only.start, only.end);
    if (p == at - 1 - ls) return null; // a plain Backspace
    return cut(p, p + 1);
  }

  /// Backspace at the start of a line joins it to the line above, except
  /// where that would break a ``` fence: then the caret just moves up.
  TextEditingValue? _joinLines(String t, int ls) {
    if (ls == 0) return null;
    final (ps, _) = _bounds(t, ls - 1);
    final (_, le) = _bounds(t, ls);
    final prev = t.substring(ps, ls - 1), cur = t.substring(ls, le);
    if ((_isFence(cur) && prev.trim().isNotEmpty) || (_isFence(prev) && cur.trim().isNotEmpty)) {
      return _at(t, ls - 1);
    }
    return null;
  }

  /// Backspace on a ``` fence: an empty code block goes away; otherwise the
  /// caret steps over the fence (the block's text is left alone).
  TextEditingValue _fenceBackspace(String t, int ls, int le) {
    if (_inCodeAt(t, ls)) return _at(t, ls - 1); // closing fence: into the block
    var i = le;
    int? closeStart, closeEnd;
    while (i < t.length) {
      final s = i + 1;
      var e = t.indexOf('\n', s);
      if (e < 0) e = t.length;
      if (_isFence(t.substring(s, e))) {
        closeStart = s;
        closeEnd = e;
        break;
      }
      i = e;
    }
    final contentEnd = closeStart ?? t.length;
    final content = le + 1 < contentEnd ? t.substring(le + 1, contentEnd) : '';
    if (content.trim().isNotEmpty) return _at(t, ls > 0 ? ls - 1 : ls);
    var a = ls, b = closeEnd ?? t.length;
    if (b < t.length) {
      b++;
    } else if (a > 0) {
      a--;
    }
    return _at(t.replaceRange(a, b, ''), a);
  }

  // ───── toolbar actions ─────

  (int, int) _lineBounds(int offset) => _bounds(text, offset);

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

  /// Bold / italic / code on the selection, or off again.
  ///
  /// With just a caret inside a word that already has it: at its end, the
  /// caret steps past the hidden marks so new typing is plain; elsewhere the
  /// format is removed. Otherwise wraps the selection with [mark] (or inserts
  /// a [placeholder] to type over).
  void wrap(String mark, {String placeholder = 'text'}) {
    final s = _sel;
    final (ls, le) = _lineBounds(s.start);
    if (s.end <= le) {
      final kind = mark == '**' ? 'b' : (mark == '`' ? 'c' : 'i');
      final a = s.start - ls, b = s.end - ls;
      for (final f in _lineOf(text.substring(ls, le), _inCodeAt(text, ls)).fmts) {
        if (f.kind != kind) continue;
        final inner = text.substring(ls + f.innerStart, ls + f.innerEnd);
        if (s.isCollapsed) {
          if (a < f.innerStart || a > f.innerEnd) continue;
          if (a == f.innerEnd && rich) {
            // End of the word: carry on typing without the format.
            selection = TextSelection.collapsed(offset: ls + f.end);
            return;
          }
          // Remove the format; the caret stays by the same letter.
          _replace(ls + f.start, ls + f.end, inner, selStart: s.start - (f.innerStart - f.start));
          return;
        }
        // A selection over the format's words (with or without its marks).
        if (a < f.start || a > f.innerStart || b < f.innerEnd || b > f.end) continue;
        _replace(ls + f.start, ls + f.end, inner, selStart: ls + f.start, selEnd: ls + f.start + inner.length);
        return;
      }
    }
    final a = s.start, b = s.end;
    final selected = text.substring(a, b);
    final inner = selected.isEmpty ? placeholder : selected;
    _replace(a, b, '$mark$inner$mark', selStart: a + mark.length, selEnd: a + mark.length + inner.length);
  }

  /// Any line marker (heading, list, tick box, quote) with its indent in group 1.
  static final _anyMarkRe = RegExp(r'^(\s*)(#{1,6}\s+|[-*+]\s+(?:\[[ xX]\](?:\s+|$))?|\d+[.)]\s+|>\s?)');

  /// The selected lines, and whether blank ones are left alone (several lines).
  (int, int, List<String>, bool) _selectedLines() {
    final s = _sel;
    final (start, _) = _lineBounds(s.start);
    final (_, end) = _lineBounds(s.end);
    final lines = text.substring(start, end).split('\n');
    return (start, end, lines, lines.length > 1);
  }

  /// Toggles a line prefix ("## ", "- ", "1. ") on every selected line,
  /// replacing any other marker and keeping list indents.
  void togglePrefix(String prefix, {bool numbered = false}) {
    final (start, end, lines, skipBlank) = _selectedLines();
    final heading = prefix.startsWith('#');
    final has = numbered
        ? _orderedLineRe
        : heading
            ? RegExp('^${RegExp.escape(prefix)}')
            : RegExp(r'^(\s*)[-*+]\s+(?!\[[ xX]\](?:\s|$))');
    bool blank(String l) => skipBlank && l.trim().isEmpty;
    final allHave = lines.every((l) => blank(l) || has.hasMatch(l)) && lines.any((l) => !blank(l));
    var n = 0;
    final out = lines.map((l) {
      if (blank(l)) return l;
      final m = _anyMarkRe.firstMatch(l);
      final indent = heading ? '' : (m?[1] ?? '');
      final bare = m == null ? l : l.substring(m.end);
      if (allHave) return '$indent$bare';
      n++;
      return numbered ? '$indent$n. $bare' : '$indent$prefix$bare';
    }).join('\n');
    _replace(start, end, out);
  }

  /// Turns the selected lines into tick boxes ("- [ ] "), or back to text.
  void toggleChecklist() {
    final (start, end, lines, skipBlank) = _selectedLines();
    bool blank(String l) => skipBlank && l.trim().isEmpty;
    final allChecks = lines.every((l) => blank(l) || _checkLineRe.hasMatch(l)) && lines.any((l) => !blank(l));
    final out = lines.map((l) {
      if (blank(l)) return l;
      final m = _anyMarkRe.firstMatch(l);
      final indent = m?[1] ?? '';
      final bare = m == null ? l : l.substring(m.end);
      return allChecks ? '$indent$bare' : '$indent- [ ] $bare';
    }).join('\n');
    final caret = start + out.length;
    _replace(start, end, out, selStart: caret, selEnd: caret);
  }

  /// Ticks / unticks the tick box on the line starting at [lineStart].
  /// The selection stays where it is (the text keeps its length).
  void toggleCheckAt(int lineStart) {
    final t = text;
    if (lineStart < 0 || lineStart > t.length || (lineStart > 0 && t.codeUnitAt(lineStart - 1) != 0x0A)) return;
    final (ls, le) = _bounds(t, lineStart);
    final m = _checkLineRe.firstMatch(t.substring(ls, le));
    if (m == null) return;
    final i = ls + m[1]!.length + 1 + m[2]!.length + 1; // inside "[ ]"
    value = value.copyWith(text: t.replaceRange(i, i + 1, m[3] == ' ' ? 'x' : ' '));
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

/// The tick box drawn in place of "- [ ]" while writing. Tapping it ticks the
/// item without moving the caret or opening the keyboard.
class _EditorTickBox extends StatelessWidget {
  final bool done;
  final VoidCallback onTap;
  const _EditorTickBox({required this.done, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        checked: done,
        label: done ? 'Done' : 'Not done',
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: SizedBox(
            width: 22,
            height: 24,
            child: Align(alignment: Alignment.centerLeft, child: TickBox(done: done, size: 17)),
          ),
        ),
      );
}

/// The dot drawn in place of "-" / "*" / "+" while writing (hollow when nested).
class _BulletDot extends StatelessWidget {
  final int level;
  const _BulletDot({required this.level});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 12,
        height: 14,
        child: Center(
          child: Container(
            width: 6.5,
            height: 6.5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: level.isOdd ? null : Ng.rust,
              border: level.isOdd ? Border.all(color: Ng.rust, width: 1.5) : null,
            ),
          ),
        ),
      );
}

/// The bar drawn in place of ">" while writing.
class _QuoteBar extends StatelessWidget {
  const _QuoteBar();

  @override
  Widget build(BuildContext context) => Container(
        width: 3,
        height: 20,
        margin: const EdgeInsets.only(left: 2, right: 5),
        decoration: BoxDecoration(color: Ng.rust, borderRadius: BorderRadius.circular(2)),
      );
}

/// The small tag drawn in place of a ``` fence while writing.
class _FenceTag extends StatelessWidget {
  final bool opening;
  const _FenceTag({required this.opening});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0x121A1A1A),
          borderRadius: opening
              ? const BorderRadius.vertical(top: Radius.circular(5))
              : const BorderRadius.vertical(bottom: Radius.circular(5)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Text(opening ? '</> code' : 'end code',
              style: T.mono(size: 10, color: MarkdownEditingController.dimC)),
        ),
      );
}

// ───────────────────────────── reader ─────────────────────────────

enum _B { heading, para, bullet, ordered, code, quote, rule }

class _Block {
  final _B kind;
  final String text;
  final int level;
  final String marker;
  final bool? check; // tick box item: ticked or not (null = no box)
  _Block(this.kind, this.text, {this.level = 0, this.marker = '', this.check});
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
      final marker = ordered ? m.replaceAll(')', '.') : '•';
      final check = l.group(4);
      out.add(_Block(ordered ? _B.ordered : _B.bullet, l.group(5)!,
          marker: marker,
          level: (l.group(1)!.length / 2).floor(),
          check: check?.toLowerCase().contains('x')));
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
          final done = b.check == true;
          final itemStyle = done
              ? base.copyWith(
                  color: c.pencil, decoration: TextDecoration.lineThrough, decorationColor: c.pencil)
              : base;
          children.add(Padding(
            padding: EdgeInsets.only(left: 4.0 + b.level * 18),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              b.check == null
                  ? SizedBox(
                      width: 24,
                      child: Text(b.marker,
                          strutStyle: strut, style: base.copyWith(color: link, fontWeight: FontWeight.w700)),
                    )
                  : SizedBox(
                      width: widget.fontSize + 12,
                      height: widget.fontSize * 1.7,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Semantics(
                          checked: done,
                          child: TickBox(
                            done: done,
                            size: widget.fontSize + 2,
                            color: widget.textColor,
                            accent: link,
                            fill: const Color(0x00000000),
                          ),
                        ),
                      ),
                    ),
              Expanded(child: Text.rich(TextSpan(children: spans(b.text, itemStyle)), strutStyle: strut)),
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
