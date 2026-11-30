import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Sketch icons copied from the NotesGo design: 1.8px round strokes,
/// slightly uneven paths on a 24pt grid. `{c}` = colour, `{f}` = fill.
class NgIcons {
  NgIcons._();

  static String _s(String body, {double sw = 1.8, bool cap = true, bool join = true}) =>
      '<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg" fill="{f}" stroke="{c}" stroke-width="$sw"'
      '${cap ? ' stroke-linecap="round"' : ''}${join ? ' stroke-linejoin="round"' : ''}>$body</svg>';

  static final menu = _s('<path d="M4 7.2c5-.6 11-.4 16 .2M4 12.3c4.8.3 10.5-.2 16 .1M4 17.2c6-.4 10-.1 15 .3"/>', sw: 1.9, join: false);
  static const _cloud = '<path d="M7 18.2c-2.8 0-4.3-2-4-4.2.3-2 2-3.3 4-3.2.4-3 3-5 6-4.7 2.7.3 4.6 2.4 4.8 5 2.2.1 3.7 1.8 3.5 3.8-.2 1.9-1.7 3.3-3.7 3.3z"/>';
  static final cloud = _s(_cloud);
  static final cloudOk = _s('$_cloud<path d="M9.2 13.6l2 2 3.8-4"/>');
  static final cloudOff = _s('$_cloud<path d="M4 4.5l16 15"/>');
  static final search = _s('<path d="M10.5 4.2c3.6-.2 6.3 2.6 6.2 6-.1 3.5-2.9 6.1-6.3 6-3.4-.1-6-2.9-5.9-6.2.1-3.2 2.7-5.7 6-5.8zM15.3 15.6l4.6 4.5"/>', sw: 1.9, join: false);
  static final grid = _s('<path d="M4.2 4.4l6.4-.2.1 6.4-6.6.1zM13.4 4.1l6.5.3-.2 6.3-6.3-.1zM4 13.5l6.6.1-.2 6.4-6.3-.2zM13.5 13.3l6.3.2.1 6.4-6.5-.1z"/>', cap: false);
  static final list = _s('<path d="M8.5 6.2c4-.3 8-.1 11.5.2M8.5 12c4 .2 8 0 11.5.1M8.5 17.8c4-.2 8 .1 11.5-.1M4.3 6.2h.2M4.3 12h.2M4.3 17.8h.2"/>', join: false);
  static final pin = _s('<path d="M9 3.6c2 .3 4 .2 6 0l-.6 5.4 3 3.3c-4 .4-8 .4-12 0l3-3.3zM12 12.4v8"/>', sw: 1.9);
  static final star = _s('<path d="M12 3.5l2.5 5.3 5.7.6-4.3 3.9 1.3 5.7L12 16.1 6.9 19l1.2-5.7-4.3-3.9 5.8-.6z"/>', cap: false);
  static final globe = _s('<path d="M12 3.6c4.7-.1 8.4 3.8 8.3 8.5-.1 4.6-3.9 8.2-8.5 8.1-4.5-.1-8.1-3.9-8-8.4.1-4.5 3.7-8.1 8.2-8.2zM3.9 12c5.2.4 10.8.3 16.3-.1M12 3.7c-2.6 2.6-3.3 12.6 0 16.4M12 3.7c2.8 2.8 3.3 12.4 0 16.4"/>', join: false);
  static const _lock = 'M6 11.2c4-.4 8-.3 12 .1l-.3 8.5c-3.8.3-7.7.2-11.5-.1zM8.6 11V8.3c.2-4.4 6.7-4.6 6.9 0V11';
  static final lock = _s('<path d="$_lock"/>');
  static final lockKey = _s('<path d="$_lock M12 14.6v2"/>');
  static final pen = _s('<path d="M15.6 4.6l3.8 3.6L9 18.6l-4.6 1.1 1-4.6zM13.4 6.9l3.7 3.5"/>');
  static final folder = _s('<path d="M3.8 6.4c2-.2 4-.2 6-.1l1.6 2c3-.1 6-.1 8.8.1l-.2 10.2c-5.4.3-10.8.2-16.2-.1z"/>', cap: false);
  static final trash = _s('<path d="M4.5 7c5-.2 10-.2 15 .1M9.6 7V4.6c1.6-.2 3.2-.2 4.8 0V7M6.3 7.2l1 12.6c3.2.3 6.2.3 9.4 0l1-12.6M10.2 11v5.6M13.8 11v5.6"/>');
  static final close = _s('<path d="M5.5 5.8c4.2 4 8.6 8.4 12.8 12.6M18.4 5.6c-4.3 4.2-8.5 8.6-12.8 12.8"/>', sw: 2, join: false);
  static final back = _s('<path d="M14.8 5.2c-2.4 2.2-4.7 4.5-7 6.9 2.4 2.3 4.7 4.5 7.1 6.8"/>', sw: 2);
  static final chevron = _s('<path d="M9.2 5.2c2.4 2.2 4.7 4.5 7 6.9-2.4 2.3-4.7 4.5-7.1 6.8"/>', sw: 2);
  static final check = _s('<path d="M5 12.6l4.2 4 9.8-9.8"/>', sw: 2.2);
  static final saving = _s('<path d="M12 4.2v3M12 16.8v3M4.2 12h3M16.8 12h3M6.5 6.5l2 2M15.5 15.5l2 2M6.5 17.5l2-2M15.5 8.5l2-2"/>', sw: 2, join: false);
  static const dots =
      '<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg" fill="{c}"><circle cx="5.5" cy="12.3" r="1.7"/><circle cx="12" cy="11.8" r="1.7"/><circle cx="18.5" cy="12.2" r="1.7"/></svg>';
  static const _eye = 'M2.8 12.2c2.4-4.2 5.6-6.4 9.3-6.4 3.8.1 6.9 2.3 9.2 6.2-2.4 4-5.5 6.2-9.3 6.2-3.7 0-6.8-2.1-9.2-6zM12 9.4c1.6 0 2.7 1.3 2.6 2.8-.1 1.4-1.3 2.5-2.7 2.4-1.5-.1-2.5-1.3-2.5-2.7.1-1.4 1.2-2.5 2.6-2.5z';
  static final eye = _s('<path d="$_eye"/>');
  static final eyeOff = _s('<path d="$_eye"/><path d="M4 4.5l16 15"/>');
  static final link = _s('<path d="M10.2 13.8c1.4 1.5 3.6 1.5 5 .1l3-3c1.4-1.4 1.4-3.6 0-5-1.4-1.3-3.6-1.3-5 .1l-1 1M13.8 10.2c-1.4-1.5-3.6-1.5-5-.1l-3 3c-1.4 1.4-1.4 3.6 0 5 1.4 1.3 3.6 1.3 5-.1l1-1"/>');
  static final share = _s('<path d="M12 3.8v11.5M7.8 7.6c1.4-1.3 2.8-2.6 4.2-3.9 1.4 1.3 2.8 2.6 4.2 3.9M7 11.2H5.2c-.2 3-.2 6 0 8.9 4.5.3 9 .3 13.5 0 .2-2.9.2-5.9 0-8.9H17"/>', sw: 1.9);
  static final bell = _s('<path d="M12 4.2c3.3-.1 5.7 2.4 5.6 5.7v3.4l1.7 2.8c-4.9.5-9.7.5-14.6 0l1.7-2.8V9.9c0-3.2 2.4-5.6 5.6-5.7zM10 18.8c.6 1.5 3.4 1.5 4 0M12 2.6v1.4"/>');
  static final history = _s('<path d="M12 4c4.5-.1 8 3.6 8 8.1-.1 4.4-3.7 7.9-8.1 7.9-4.4-.1-7.9-3.6-7.9-8 0-1.4.4-2.8 1-4M12 7.8V12l3 2M3.5 5.2l1.6 2.9 3-1.3"/>', join: false);

  // Tab bar icons (with the lighter "second stroke" detail).
  static final tabNotes = _s(
      '<path d="M6.5 3.8c4-.3 8.2-.2 12 .2l-.2 16.2c-4 .2-8 .1-11.9-.2z"/><path d="M7 4.4c3.8-.2 7.6-.1 11.2.3" stroke-width="1" opacity=".45"/><path d="M4.2 6.8c1-.6 2.6-.4 2.9.4M4.2 10.8c1-.6 2.6-.4 2.9.4M4.2 14.8c1-.6 2.6-.4 2.9.4M4.2 18.4c1-.6 2.6-.4 2.9.3M10 8.6c2-.1 4.2 0 6 .1M10 12.2c1.6 0 3.2 0 4.6.1"/>',
      sw: 1.9);
  static final tabSearch = _s(
      '<path d="M10.6 4c3.7-.3 6.6 2.6 6.4 6.2-.2 3.6-3.1 6.2-6.6 6-3.4-.2-6.2-3-6-6.4.2-3.1 2.9-5.6 6.2-5.8z"/><path d="M10.2 4.7c3.3 0 5.9 2.6 5.8 5.8" stroke-width="1" opacity=".45"/><path d="M15.2 15.4c1.6 1.4 3.2 3 4.6 4.6M16.2 14.8c1.4 1.4 2.8 2.9 4 4.3"/><path d="M7.9 9.2c.5-1.3 1.6-2.1 2.9-2.3" stroke-width="1.3"/>',
      sw: 1.9);
  static final tabPublished = _s(
      '<path d="M3.4 11.2c5.6-2.4 11.4-4.8 17.2-7-1.4 5.6-3 11.2-4.8 16.6-1.8-1.8-3.4-3.8-4.8-5.8-2.6-1.2-5-2.4-7.6-3.8z"/><path d="M4.4 11.4c5.2-2.2 10.4-4.4 15.6-6.4" stroke-width="1" opacity=".45"/><path d="M10.9 15c2.6-3.4 5.8-6.6 9.6-10.6M10.9 15l-.4 4 2.4-2.4"/><path d="M2.4 17.6c1.2-.4 2.4-.6 3.6-.6M3.8 20.6c.8-.3 1.6-.4 2.4-.4" stroke-width="1.3"/>',
      sw: 1.9);
  static final tabMe = _s(
      '<path d="M12 3.8c2.4-.1 4.1 1.8 4 4-.1 2.3-1.9 4-4.1 3.9-2.2-.1-3.9-1.9-3.8-4.1.1-2.1 1.8-3.7 3.9-3.8z"/><path d="M11.6 4.5c2-.1 3.6 1.3 3.7 3.3" stroke-width="1" opacity=".45"/><path d="M4.6 20.2c.4-3.9 3.4-6.4 7.4-6.4 3.9.1 6.8 2.6 7.3 6.3"/><path d="M9.4 6.4c1.4-1.1 3.4-1.5 5.3-.6" stroke-width="1.3"/>',
      sw: 1.9);

  /// Paper plane for "It's out in the world!" (64x54).
  static const plane =
      '<svg viewBox="0 0 64 54" xmlns="http://www.w3.org/2000/svg" fill="none" stroke="#8B4513" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M6 30c10-5 25-17 52-25-6 14-14 30-21 42-3-6-6-11-11-15M26 32c6-8 18-18 32-27M26 32l-1 12 7-6"/><path d="M4 44c3-1 6 1 9 0M2 36c2 0 4 1 6 0" stroke="#C4A77D"/></svg>';

  /// Paper + magnifier for empty search (96x80).
  static const searchEmpty =
      '<svg viewBox="0 0 96 80" xmlns="http://www.w3.org/2000/svg" fill="none" stroke="#4A4A4A" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M20 12c14-1 28-1 42 1l-1 54c-14 1-28 1-42-1z" fill="#FFFEF0"/><path d="M29 26c8 0 16 0 24 .5M29 36c6 0 12 0 18 .3"/><path d="M66 40c7-.5 13 5 12.5 12-.5 6-6 11-12.5 10.5-6.5-.4-11-6-10.5-12.3.4-5.9 5-10 10.5-10.2zM75 61l10 10" stroke="#8B4513"/></svg>';
}

String _hex(Color c) {
  final v = c.toARGB32() & 0xFFFFFF;
  return '#${v.toRadixString(16).padLeft(6, '0')}';
}

/// Renders one of [NgIcons] in a colour, optionally filled.
class NgIcon extends StatelessWidget {
  final String svg;
  final double size;
  final Color color;
  final Color? fill;
  final double? width;
  final double? height;
  final String? semanticLabel;

  const NgIcon(
    this.svg, {
    super.key,
    this.size = 20,
    this.color = const Color(0xFF1A1A1A),
    this.fill,
    this.width,
    this.height,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final data = svg
        .replaceAll('{c}', _hex(color))
        .replaceAll('{f}', fill == null ? 'none' : _hex(fill!));
    final pic = SvgPicture.string(
      data,
      width: width ?? size,
      height: height ?? size,
      excludeFromSemantics: semanticLabel == null,
      semanticsLabel: semanticLabel,
    );
    if (color.a < 1) return Opacity(opacity: color.a, child: pic);
    return pic;
  }
}
