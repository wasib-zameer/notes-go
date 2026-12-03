import 'dart:async';

import 'package:flutter/material.dart';

import '../services/ads/ads_service.dart';
import '../theme/app_theme.dart';
import 'grain.dart';
import 'icons.dart';
import 'wobbly.dart';

/// 44x44 outlined icon button (back, menu, pin, favourite, more…).
class IconBox extends StatelessWidget {
  final String icon;
  final VoidCallback? onTap;
  final String label;
  final Wob variant;
  final double size;
  final double iconSize;
  final Color? bg;
  final Color? fill;
  final Color? iconColor;
  final bool? selected;
  final Widget? child;

  const IconBox({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.variant = Wob.a,
    this.size = 44,
    this.iconSize = 20,
    this.bg,
    this.fill,
    this.iconColor,
    this.selected,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    final fg = iconColor ?? (bg != null ? Ng.ink : c.ink);
    return WobBox(
      variant: variant,
      width: size,
      height: size,
      color: bg ?? Colors.transparent,
      borderColor: c.ink,
      onTap: onTap,
      semanticLabel: label,
      selected: selected,
      alignment: Alignment.center,
      child: child ?? NgIcon(icon, size: iconSize, color: fg, fill: fill),
    );
  }
}

/// Primary action: rust paper, 2px ink border, offset ink shadow, hand label.
class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final double height;
  final double fontSize;
  final Wob variant;
  final Widget? leading;
  final double rotate;
  final EdgeInsetsGeometry padding;
  final Offset shadow;
  final bool expand;
  final bool busy;

  const PrimaryButton({
    super.key,
    required this.label,
    this.onTap,
    this.height = 54,
    this.fontSize = 21,
    this.variant = Wob.a,
    this.leading,
    this.rotate = 0,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
    this.shadow = const Offset(3, 4),
    this.expand = false,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null && !busy ? .55 : 1,
      child: WobBox(
        variant: variant,
        height: height,
        padding: padding,
        color: Ng.rust,
        borderColor: Ng.ink,
        borderWidth: 2,
        shadow: shadow,
        rotate: rotate,
        onTap: busy ? null : onTap,
        semanticLabel: label,
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 8)],
            Flexible(
              child: Text(
                busy ? '…' : label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.hand(context, size: fontSize, color: Ng.note, height: 1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum BtnKind { dark, outline, danger, rust }

/// Secondary buttons: dark ink, outline, danger.
class NgButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final BtnKind kind;
  final double height;
  final Wob variant;
  final double fontSize;
  final FontWeight weight;
  final EdgeInsetsGeometry padding;
  final Widget? leading;

  const NgButton({
    super.key,
    required this.label,
    this.onTap,
    this.kind = BtnKind.outline,
    this.height = 48,
    this.variant = Wob.a,
    this.fontSize = 15,
    this.weight = FontWeight.w500,
    this.padding = const EdgeInsets.symmetric(horizontal: 18),
    this.leading,
  });

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    Color bg;
    Color fg;
    Color border = Ng.ink;
    double bw = 1.5;
    switch (kind) {
      case BtnKind.dark:
        bg = Ng.ink;
        fg = Ng.note;
        break;
      case BtnKind.outline:
        bg = Colors.transparent;
        fg = c.ink;
        border = c.ink;
        break;
      case BtnKind.danger:
        bg = Ng.danger;
        fg = Ng.note;
        bw = 2;
        break;
      case BtnKind.rust:
        bg = Ng.rust;
        fg = Ng.note;
        bw = 2;
        break;
    }
    return Opacity(
      opacity: onTap == null ? .5 : 1,
      child: WobBox(
        variant: variant,
        height: height,
        padding: padding,
        color: bg,
        borderColor: border,
        borderWidth: bw,
        onTap: onTap,
        semanticLabel: label,
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 6)],
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: T.sans(size: fontSize, weight: weight, color: fg)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Filter pill: "All / Private / Public…". Selected = ink fill.
class Pill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final double height;
  final double hPad;
  final Wob variant;
  final bool fixedInk;

  const Pill({
    super.key,
    required this.label,
    required this.selected,
    this.onTap,
    this.height = 36,
    this.hPad = 14,
    this.variant = Wob.a,
    this.fixedInk = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    final ink = c.ink;
    final bg = selected ? (fixedInk ? Ng.ink : c.ink) : Colors.transparent;
    final fg = selected ? (fixedInk ? Ng.note : c.paper) : c.ink;
    return WobBox(
      variant: variant,
      height: height,
      padding: EdgeInsets.symmetric(horizontal: hPad),
      color: bg,
      borderColor: ink,
      onTap: onTap,
      selected: selected,
      semanticLabel: label,
      alignment: Alignment.center,
      child: Text(label, style: T.sans(size: 14, weight: FontWeight.w500, color: fg)),
    );
  }
}

/// Tag chip: dashed kraft outline on chip paper.
class TagChip extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final Wob variant;
  const TagChip(this.text, {super.key, this.onTap, this.variant = Wob.a});

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    return WobBox(
      variant: variant,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      color: c.chip,
      borderColor: c.kraft,
      dashed: true,
      onTap: onTap,
      child: Text(text, style: T.sans(size: 13, color: c.ink)),
    );
  }
}

/// Wobbly on/off switch (46x26).
class NgSwitch extends StatelessWidget {
  final bool value;
  final Color? onColor;
  final Color? ink;
  const NgSwitch({super.key, required this.value, this.onColor, this.ink});

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    final i = ink ?? c.ink;
    return ExcludeSemantics(
      child: WobBox(
        width: 46,
        height: 26,
        borderColor: i,
        color: value ? (onColor ?? c.rust) : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 3),
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: WobBox(variant: Wob.b, width: 18, height: 18, color: i, borderWidth: 0),
      ),
    );
  }
}

/// Round avatar-ish initial on kraft paper.
class Avatar extends StatelessWidget {
  final String name;
  final double size;
  final double fontSize;
  final Color bg;
  final double borderWidth;
  final double rotate;
  final VoidCallback? onTap;
  final String? label;
  const Avatar({
    super.key,
    required this.name,
    this.size = 40,
    this.fontSize = 20,
    this.bg = Ng.kraft,
    this.borderWidth = 1.5,
    this.rotate = 0,
    this.onTap,
    this.label,
  });

  static String initial(String name) {
    final t = name.trim();
    return t.isEmpty ? '?' : String.fromCharCode(t.runes.first).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    return WobBox(
      width: size,
      height: size,
      color: bg,
      borderColor: bg == Ng.kraft || bg == Ng.note ? Ng.ink : c.ink,
      borderWidth: borderWidth,
      rotate: rotate,
      alignment: Alignment.center,
      onTap: onTap,
      semanticLabel: label,
      child: Text(initial(name), style: T.handAlways(size: fontSize, color: Ng.ink, height: 1)),
    );
  }
}

/// Labelled wobbly text field.
class NgField extends StatelessWidget {
  final String label;
  final Widget? labelExtra;
  final TextEditingController controller;
  final String? hint;
  final Wob variant;
  final Widget? prefix;
  final Widget? suffix;
  final bool obscure;
  final ValueChanged<String>? onChanged;
  final TextInputType? keyboard;
  final int maxLines;
  final bool autofocus;
  final double height;
  final Color? fill;

  const NgField({
    super.key,
    required this.label,
    required this.controller,
    this.labelExtra,
    this.hint,
    this.variant = Wob.b,
    this.prefix,
    this.suffix,
    this.obscure = false,
    this.onChanged,
    this.keyboard,
    this.maxLines = 1,
    this.autofocus = false,
    this.height = 48,
    this.fill,
  });

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    final multi = maxLines > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [
          Text(label, style: T.sans(size: 13, weight: FontWeight.w700, color: c.ink)),
          if (labelExtra != null) labelExtra!,
        ]),
        const SizedBox(height: 5),
        WobBox(
          variant: variant,
          height: multi ? null : height,
          color: fill ?? c.note,
          borderColor: c.ink,
          padding: EdgeInsets.only(left: prefix == null ? 14 : 14, right: suffix == null ? 14 : 0),
          child: Row(
            crossAxisAlignment: multi ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: [
              if (prefix != null) prefix!,
              Expanded(
                child: TextField(
                  controller: controller,
                  obscureText: obscure,
                  onChanged: onChanged,
                  autofocus: autofocus,
                  keyboardType: keyboard,
                  maxLines: maxLines,
                  minLines: multi ? 3 : 1,
                  cursorColor: c.rust,
                  style: T.sans(size: 15, color: c.ink),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    hintText: hint,
                    hintStyle: T.sans(size: 15, color: c.pencil),
                    contentPadding: EdgeInsets.symmetric(vertical: multi ? 12 : 0),
                  ),
                ),
              ),
              if (suffix != null) suffix!,
            ],
          ),
        ),
      ],
    );
  }
}

/// Section heading in hand lettering.
class HandTitle extends StatelessWidget {
  final String text;
  final double size;
  final Color? color;
  final double height;
  final TextAlign? align;
  const HandTitle(this.text, {super.key, this.size = 22, this.color, this.height = 1.08, this.align});
  @override
  Widget build(BuildContext context) => Text(
        text,
        textAlign: align,
        style: T.hand(context, size: size, color: color ?? NgTheme.colors(context).ink, height: height),
      );
}

/// "Notes" + rust "Go" logotype.
class Logo extends StatelessWidget {
  final double size;
  const Logo({super.key, this.size = 30});
  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    return Text.rich(
      TextSpan(children: [
        const TextSpan(text: 'Notes'),
        TextSpan(text: 'Go', style: TextStyle(color: c.rust)),
      ]),
      style: T.handAlways(size: size, color: c.ink, height: 1).copyWith(letterSpacing: .3),
    );
  }
}

// ───────────────────────────── Toasts ─────────────────────────────

class _ToastEntry {
  OverlayEntry? entry;
  Timer? timer;
}

final _toast = _ToastEntry();

/// Ink toast on a slight tilt. Set [top] or [bottom]. An optional action
/// (e.g. Undo) turns it into the wide snackbar variant.
void showToast(
  BuildContext context,
  String message, {
  double? top,
  double? bottom = 104,
  String? actionLabel,
  VoidCallback? onAction,
  Duration? duration,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  _toast.timer?.cancel();
  _toast.entry?.remove();
  _toast.entry = null;

  final pad = MediaQuery.of(context).padding;
  // Stay above the banner ad when it's showing.
  final lift = top == null ? AdsService.I.liftFor(context) : 0.0;
  late OverlayEntry entry;
  void close() {
    _toast.timer?.cancel();
    if (_toast.entry == entry) {
      entry.remove();
      _toast.entry = null;
    }
  }

  final wide = actionLabel != null;
  entry = OverlayEntry(builder: (ctx) {
    final body = wide
        ? WobBox(
            color: Ng.ink,
            borderWidth: 0,
            padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
            child: Row(children: [
              Expanded(child: Text(message, style: T.sans(size: 14, color: Ng.note))),
              WobBox(
                variant: Wob.b,
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                borderColor: Ng.note,
                alignment: Alignment.center,
                onTap: () {
                  close();
                  onAction?.call();
                },
                child: Text(actionLabel, style: T.sans(size: 15, weight: FontWeight.w700, color: Ng.note)),
              ),
            ]),
          )
        : WobBox(
            color: Ng.ink,
            borderWidth: 0,
            rotate: -1,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Text(message, style: T.sans(size: 14, color: Ng.note)),
          );
    return Positioned(
      left: wide ? 16 : 0,
      right: wide ? 16 : 0,
      top: top == null ? null : top + pad.top,
      bottom: top != null ? null : (bottom ?? 104) + pad.bottom + lift,
      child: Semantics(
        liveRegion: true,
        child: Material(
          type: MaterialType.transparency,
          child: wide ? body : Center(child: body),
        ),
      ),
    );
  });
  _toast.entry = entry;
  overlay.insert(entry);
  _toast.timer = Timer(duration ?? Duration(milliseconds: wide ? 3200 : 1800), close);
}

// ───────────────────────────── Sheets & dialogs ─────────────────────────────

/// Bottom sheet on grained paper with a 2px ink top edge. No animation.
Future<T?> showPaperSheet<T>(BuildContext context, {required WidgetBuilder builder, String label = 'Close'}) {
  final c = NgTheme.colors(context);
  final theme = NgTheme.of(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: label,
    barrierColor: c.scrim,
    transitionDuration: Duration.zero,
    pageBuilder: (ctx, a1, a2) {
      return NgTheme(
        c: theme.c,
        dark: theme.dark,
        grain: theme.grain,
        handTitles: theme.handTitles,
        titleFont: theme.titleFont,
        cardStyle: theme.cardStyle,
        child: Builder(builder: (ctx) {
          final mq = MediaQuery.of(ctx);
          return Align(
            alignment: Alignment.bottomCenter,
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 560, maxHeight: mq.size.height * .92),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.paper,
                      borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(26), topRight: Radius.circular(22)),
                      border: const Border(top: BorderSide(color: Ng.ink, width: 2)),
                    ),
                    child: ClipRRect(
                      borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(26), topRight: Radius.circular(22)),
                      child: Desk(
                        child: SafeArea(
                          top: false,
                          child: SingleChildScrollView(child: builder(ctx)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      );
    },
  );
}

/// Tilted paper confirmation dialog with tape. Returns true on confirm.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String body,
  required String okLabel,
  String cancelLabel = 'Cancel',
  bool danger = true,
  String? typeToConfirm,
}) async {
  final theme = NgTheme.of(context);
  final res = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: cancelLabel,
    barrierColor: const Color(0x6B1A1A1A), // .42
    transitionDuration: Duration.zero,
    pageBuilder: (ctx, a1, a2) => NgTheme(
      c: theme.c,
      dark: theme.dark,
      grain: theme.grain,
      handTitles: theme.handTitles,
      titleFont: theme.titleFont,
      cardStyle: theme.cardStyle,
      child: _ConfirmCard(
        title: title,
        body: body,
        okLabel: okLabel,
        cancelLabel: cancelLabel,
        danger: danger,
        typeToConfirm: typeToConfirm,
      ),
    ),
  );
  return res ?? false;
}

class _ConfirmCard extends StatefulWidget {
  final String title, body, okLabel, cancelLabel;
  final bool danger;
  final String? typeToConfirm;
  const _ConfirmCard({
    required this.title,
    required this.body,
    required this.okLabel,
    required this.cancelLabel,
    required this.danger,
    this.typeToConfirm,
  });
  @override
  State<_ConfirmCard> createState() => _ConfirmCardState();
}

class _ConfirmCardState extends State<_ConfirmCard> {
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  bool get _blocked =>
      widget.typeToConfirm != null && _typed.text.trim().toLowerCase() != widget.typeToConfirm!.toLowerCase();

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Tilt(
                deg: -.8,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      decoration: const ShapeDecoration(
                        color: Ng.note,
                        shape: WobblyBorder(width: 2),
                        shadows: [BoxShadow(color: Ng.ink, offset: Offset(4, 5))],
                      ),
                      child: ClipPath(
                        clipper: const ShapeBorderClipper(shape: WobblyBorder(width: 2)),
                        child: NgTheme(
                          c: NgPalette.light,
                          dark: false,
                          grain: NgTheme.of(context).grain,
                          handTitles: NgTheme.of(context).handTitles,
                          titleFont: NgTheme.of(context).titleFont,
                          cardStyle: NgTheme.of(context).cardStyle,
                          child: Desk(
                            color: Ng.note,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Builder(
                                      builder: (ctx) => Text(widget.title,
                                          style: T.hand(ctx, size: 29, color: Ng.ink, height: 1.05))),
                                  const SizedBox(height: 12),
                                  Text(widget.body, style: T.sans(size: 15, height: 1.55, color: Ng.body)),
                                  if (widget.typeToConfirm != null) ...[
                                    const SizedBox(height: 12),
                                    NgField(
                                      label: 'Type ${widget.typeToConfirm} to confirm',
                                      controller: _typed,
                                      fill: Ng.paper,
                                      height: 46,
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ],
                                  const SizedBox(height: 18),
                                  Row(children: [
                                    Expanded(
                                      flex: 10,
                                      child: NgButton(
                                        label: widget.cancelLabel,
                                        variant: Wob.b,
                                        height: 50,
                                        padding: const EdgeInsets.symmetric(horizontal: 8),
                                        onTap: () => Navigator.of(context).pop(false),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      flex: 12,
                                      child: NgButton(
                                        label: widget.okLabel,
                                        kind: widget.danger ? BtnKind.danger : BtnKind.rust,
                                        height: 50,
                                        weight: FontWeight.w700,
                                        padding: const EdgeInsets.symmetric(horizontal: 8),
                                        onTap: _blocked ? null : () => Navigator.of(context).pop(true),
                                      ),
                                    ),
                                  ]),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const Positioned(
                      top: -10,
                      left: 0,
                      right: 0,
                      child: Center(child: Tape(width: 68, height: 20, color: Color(0xCCC4A77D))),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Simple one-field prompt in the paper sheet style (tags, folders, links).
Future<String?> promptText(
  BuildContext context, {
  required String title,
  required String label,
  String initial = '',
  String? hint,
  String okLabel = 'Save',
  TextInputType? keyboard,
}) {
  final ctrl = TextEditingController(text: initial);
  return showPaperSheet<String>(
    context,
    builder: (ctx) {
      final c = NgTheme.colors(ctx);
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: T.hand(ctx, size: 26, color: c.ink)),
            const SizedBox(height: 14),
            NgField(label: label, controller: ctrl, hint: hint, autofocus: true, keyboard: keyboard),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(flex: 10, child: NgButton(label: 'Cancel', height: 50, onTap: () => Navigator.pop(ctx))),
              const SizedBox(width: 10),
              Expanded(
                flex: 13,
                child: PrimaryButton(
                  label: okLabel,
                  height: 50,
                  variant: Wob.b,
                  shadow: const Offset(3, 3),
                  expand: true,
                  onTap: () => Navigator.pop(ctx, ctrl.text.trim()),
                ),
              ),
            ]),
          ],
        ),
      );
    },
  );
}
