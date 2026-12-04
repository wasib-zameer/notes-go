import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/icons.dart';
import '../../../../core/widgets/wobbly.dart';
import '../../../settings/presentation/viewmodels/settings_viewmodel.dart';
import '../../data/models/note.dart';
import '../../data/reminders_controller.dart';
import 'reminder_labels.dart';

/// "Remind me" sheet: quick picks, a custom date & time, and repeat.
/// Calls [onChanged] with the changed note so the caller saves it.
Future<void> showReminderSheet(BuildContext context, Note note, ValueChanged<Note> onChanged) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final settings = container.read(settingsViewModelProvider);
  final reminders = container.read(remindersControllerProvider);
  final h24 = MediaQuery.of(context).alwaysUse24HourFormat;
  final now = DateTime.now();
  final morning = morningTime(settings);
  final evening = eveningTime(settings);

  DateTime at(DateTime day, TimeOfDay t) => DateTime(day.year, day.month, day.day, t.hour, t.minute);
  final today = DateTime(now.year, now.month, now.day);

  // Later today = evening time, or in an hour (rounded) once evening has passed.
  var later = at(today, evening);
  var laterTitle = 'Later today';
  if (!later.isAfter(now.add(const Duration(minutes: 30)))) {
    final inHour = now.add(const Duration(hours: 1));
    later = DateTime(inHour.year, inHour.month, inHour.day, inHour.hour, (inHour.minute ~/ 15) * 15);
    if (!later.isAfter(now)) later = later.add(const Duration(minutes: 15));
    laterTitle = 'In an hour';
  }
  final tomorrow = at(today.add(const Duration(days: 1)), morning);
  final toMonday = (DateTime.monday - now.weekday + 7) % 7;
  final nextWeek = at(today.add(Duration(days: toMonday == 0 ? 7 : toMonday)), morning);

  var repeat = note.repeats ? note.reminderRepeat : 'none';

  final result = await showPaperSheet<(DateTime?, String)>(context, label: 'Close reminder', builder: (ctx) {
    return StatefulBuilder(builder: (ctx, setS) {
      final c = NgTheme.colors(ctx);

      Widget tile(String title, String sub, Color paper, Wob v, VoidCallback onTap, {String? icon}) => Expanded(
            child: WobBox(
              variant: v,
              constraints: const BoxConstraints(minHeight: 70),
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
              color: paper,
              onTap: onTap,
              semanticLabel: '$title, $sub',
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  Expanded(child: Text(title, style: T.hand(ctx, size: 19, color: Ng.ink, height: 1.1))),
                  if (icon != null) NgIcon(icon, size: 16, color: Ng.ink),
                ]),
                const SizedBox(height: 4),
                Text(sub, style: T.sans(size: 12, color: Ng.pencil)),
              ]),
            ),
          );

      Future<void> pickCustom() async {
        final base = note.nextReminder() ?? note.reminderTime ?? tomorrow;
        final first = base.isBefore(now) ? tomorrow : base;
        final d = await showDatePicker(
          context: ctx,
          initialDate: first,
          firstDate: today,
          lastDate: DateTime(now.year + 10),
          helpText: 'Remind me on',
        );
        if (d == null || !ctx.mounted) return;
        final t = await showTimePicker(
          context: ctx,
          initialTime: TimeOfDay(hour: first.hour, minute: first.minute),
          helpText: 'At what time?',
        );
        if (t == null || !ctx.mounted) return;
        Navigator.pop(ctx, (at(d, t), repeat));
      }

      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            NgIcon(NgIcons.bell, size: 22, color: c.rust),
            const SizedBox(width: 8),
            Expanded(child: HandTitle('Remind me', size: 26)),
          ]),
          if (note.hasReminder) ...[
            const SizedBox(height: 4),
            Text('Now: ${noteReminderLabel(note, h24: h24)}', style: T.sans(size: 13, color: c.pencil)),
          ],
          const SizedBox(height: 14),
          Row(children: [
            tile(laterTitle, reminderLabel(later, h24: h24), const Color(0xFFFFF3C4), Wob.a,
                () => Navigator.pop(ctx, (later, repeat))),
            const SizedBox(width: 10),
            tile('Tomorrow', reminderLabel(tomorrow, h24: h24), const Color(0xFFE4EEDA), Wob.b,
                () => Navigator.pop(ctx, (tomorrow, repeat))),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            tile('Next week', reminderLabel(nextWeek, h24: h24), const Color(0xFFDFE9F3), Wob.b,
                () => Navigator.pop(ctx, (nextWeek, repeat))),
            const SizedBox(width: 10),
            tile('Pick date & time', 'Any day, any time', const Color(0xFFFBE3D6), Wob.a, pickCustom,
                icon: NgIcons.pen),
          ]),
          const SizedBox(height: 16),
          Text('Repeat', style: T.sans(size: 13, weight: FontWeight.w700, color: c.ink)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final e in repeatLabels.entries)
              Pill(label: e.value, selected: repeat == e.key, hPad: 12, onTap: () => setS(() => repeat = e.key)),
          ]),
          if (note.hasReminder && repeat != (note.repeats ? note.reminderRepeat : 'none')) ...[
            const SizedBox(height: 12),
            NgButton(
              label: 'Keep the same time, change repeat',
              variant: Wob.b,
              height: 44,
              fontSize: 14,
              onTap: () => Navigator.pop(ctx, (note.reminderTime, repeat)),
            ),
          ],
          if (note.hasReminder) ...[
            const SizedBox(height: 12),
            Tap(
              onTap: () => Navigator.pop(ctx, (null, 'none')),
              label: 'Remove reminder',
              child: SizedBox(
                height: 44,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  NgIcon(NgIcons.trash, size: 18, color: c.danger),
                  const SizedBox(width: 8),
                  Text('Remove reminder', style: T.sans(size: 15, weight: FontWeight.w700, color: c.danger)),
                ]),
              ),
            ),
          ],
        ]),
      );
    });
  });

  if (result == null || !context.mounted) return;
  final (picked, rep) = result;
  if (picked == null) {
    onChanged(note.withReminder(null));
    showToast(context, 'Reminder removed', top: 74, bottom: null);
    return;
  }
  if (rep == 'none' && !picked.isAfter(DateTime.now())) {
    showToast(context, 'Pick a time in the future', top: 74, bottom: null);
    return;
  }
  final changed = note.withReminder(picked, repeat: rep);
  onChanged(changed);
  if (!RemindersController.supported) {
    showToast(context, 'Saved — reminders ring on the NotesGo phone app', top: 74, bottom: null);
    return;
  }
  final allowed = await reminders.askPermission();
  if (!context.mounted) return;
  if (allowed && await reminders.shouldOfferExactTimes() && context.mounted) {
    final ok = await confirmDialog(
      context,
      title: 'Ring right on time?',
      body: 'Android can delay reminders by a few minutes to save battery. '
          'Allow “Alarms & reminders” for NotesGo so they ring on the minute.',
      cancelLabel: 'Not now',
      okLabel: 'Allow',
      danger: false,
    );
    if (ok) await reminders.askExactTimes();
    if (!context.mounted) return;
  }
  showToast(
    context,
    allowed
        ? 'Reminder set · ${noteReminderLabel(changed, h24: h24)}'
        : 'Saved, but notifications are off for NotesGo',
    top: 74,
    bottom: null,
  );
}
