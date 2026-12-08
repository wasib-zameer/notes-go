import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/shell/shell_view.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/export.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/icons.dart';
import '../../../../core/widgets/wobbly.dart';
import '../../../../core/services/firebase/sync_status_provider.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../auth/presentation/viewmodels/profile_viewmodel.dart';
import '../../../notes/data/reminders_controller.dart';
import '../../../notes/presentation/viewmodels/notes_viewmodel.dart';
import '../../../notes/presentation/views/trash_view.dart';
import '../../../notes/presentation/widgets/reminder_labels.dart';
import '../../../pro/presentation/views/pro_view.dart';
import '../../../pro/pro_provider.dart';
import '../../../publishing/data/public_links.dart';
import '../../../publishing/presentation/views/author_view.dart';
import '../viewmodels/settings_viewmodel.dart';
import 'themes_view.dart';

class SettingsView extends ConsumerWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inset = MediaQuery.of(context).padding.bottom;
    final set = ref.watch(settingsViewModelProvider);
    final vm = ref.read(settingsViewModelProvider.notifier);
    final p = ref.watch(profileViewModelProvider).value;
    final email = ref.watch(authStateProvider).value?.email ?? '';
    final s = ref.watch(syncStatusProvider);
    final allNotes = ref.watch(notesViewModelProvider);
    return Builder(
      builder: (context) {
        final c = NgTheme.colors(context);
        final notes = allNotes.active;
        final publicCount = notes.where((n) => n.isPublished).length;

        String syncTitle, syncSub;
        if (!s.connected) {
          syncTitle = 'You’re offline';
          syncSub = s.pending > 0
              ? '${s.pending} changes saved on this phone, waiting to sync'
              : 'Your notes are saved on this phone';
        } else if (s.pending > 0) {
          syncTitle = 'Syncing…';
          syncSub = 'Sending ${s.pending} ${s.pending == 1 ? 'change' : 'changes'}';
        } else {
          syncTitle = 'Everything is synced';
          syncSub = set.keepOffline ? 'Up to date · ${notes.length} notes on this phone' : 'Up to date';
        }

        return TabPage(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
              child: HandTitle('Me & settings', size: 32, height: 1),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(20, 10, 20, 110 + inset),
                children: [
                  // Profile card
                  WobBox(
                    variant: Wob.b,
                    rotate: -.5,
                    padding: const EdgeInsets.all(16),
                    color: Ng.kraft,
                    child: Row(children: [
                      Avatar(name: p?.name ?? '', size: 58, fontSize: 30, bg: Ng.note),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p?.name ?? '', style: T.hand(context, size: 24, color: Ng.ink, height: 1)),
                          const SizedBox(height: 2),
                          Text('@${p?.username ?? ''} · ${notes.length} notes · $publicCount public',
                              style: T.sans(size: 13, color: Ng.ink)),
                        ]),
                      ),
                      IconBox(
                        icon: NgIcons.pen.replaceAll('stroke-width="1.8"', 'stroke-width="1.9"'),
                        label: 'Edit profile',
                        bg: Ng.note,
                        iconSize: 18,
                        iconColor: Ng.ink,
                        onTap: () => _editProfile(context, ref),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  WobBox(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    borderColor: c.rust,
                    dashed: true,
                    alignment: Alignment.center,
                    onTap: () => Navigator.of(context)
                        .push(instantRoute(AuthorView(username: p?.username ?? ''))),
                    semanticLabel: 'View my public page',
                    child: Text(
                      'View my public page · ${PublicLinks.profileLink(p?.username ?? '')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.sans(size: 14, weight: FontWeight.w700, color: c.rust),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const _ProCard(), // watches proProvider
                  const SizedBox(height: 18),

                  _section(context, 'Sync & offline', Wob.a, [
                    _Row(
                      leading: NgIcon(
                        s.connected ? NgIcons.cloudOk : NgIcons.cloudOff,
                        size: 22,
                        color: c.ink,
                      ),
                      title: syncTitle,
                      sub: syncSub,
                      bold: true,
                      trailing: NgButton(
                        label: 'Sync now',
                        variant: Wob.b,
                        height: 38,
                        fontSize: 13,
                        weight: FontWeight.w700,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        onTap: () {
                          ref.read(syncStatusProvider.notifier).syncNow();
                          showToast(context, s.connected ? 'Syncing your notes…' : 'Will sync when you’re back online');
                        },
                      ),
                    ),
                    _Row(
                      title: 'Keep all notes on this phone',
                      sub: 'Read and write without a connection',
                      trailing: NgSwitch(value: set.keepOffline),
                      onTap: () {
                        final next = !set.keepOffline;
                        vm.setKeepOffline(next);
                        showToast(context, next ? 'All notes saved on this phone' : 'Notes will load from the cloud');
                      },
                    ),
                  ]),
                  const SizedBox(height: 18),

                  _section(context, 'Look & feel', Wob.b, [
                    _Row(
                      leading: WobBox(
                        variant: Wob.b,
                        width: 40,
                        height: 40,
                        color: const Color(0xFFFFF3C4),
                        rotate: -4,
                        alignment: Alignment.center,
                        child: NgIcon(NgIcons.star, size: 22, color: Ng.ink, fill: Ng.kraft),
                      ),
                      title: 'Themes & style',
                      sub: 'App theme, fonts, note cards, papers and your public page',
                      bold: true,
                      trailing: NgIcon(NgIcons.chevron, size: 18, color: c.ink),
                      onTap: () => Navigator.of(context).push(instantRoute<void>(const ThemesView())),
                    ),
                    _Row(
                      title: 'Dark mode',
                      sub: 'Notes stay on light paper, the desk goes dark',
                      trailing: NgSwitch(value: set.dark),
                      onTap: vm.toggleDark,
                    ),
                    _Row(
                      title: 'Bigger text & buttons',
                      sub: 'Use larger sizes across the app',
                      trailing: NgSwitch(value: set.largeLayout),
                      onTap: vm.toggleLargeLayout,
                    ),
                  ]),
                  const SizedBox(height: 18),

                  _section(context, 'Notes', Wob.a, [
                    _Row(
                      title: 'New notes start',
                      sub: 'Always private until you publish',
                      trailing: WobBox(
                        variant: Wob.b,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        color: c.ink,
                        borderWidth: 0,
                        child: Text('Private', style: T.sans(size: 13, weight: FontWeight.w700, color: c.paper)),
                      ),
                    ),
                    _Row(
                      title: 'Note colours',
                      sub: set.defaultPaper.isEmpty ? 'Each new note gets the next paper' : 'New notes start on your chosen paper',
                      onTap: () => Navigator.of(context).push(instantRoute<void>(const ThemesView())),
                      trailing: ExcludeSemantics(
                        child: SizedBox(
                          width: 18 * 4 - 6 * 3 + 6,
                          height: 26,
                          child: Stack(clipBehavior: Clip.none, children: [
                            for (var i = 0; i < 4; i++)
                              Positioned(
                                left: i * 12.0,
                                top: 2,
                                child: WobBox(
                                  variant: i.isEven ? Wob.a : Wob.b,
                                  width: 18,
                                  height: 22,
                                  color: Ng.papers[i + 1].color,
                                  rotate: const [-6.0, 4.0, -3.0, 5.0][i],
                                ),
                              ),
                          ]),
                        ),
                      ),
                    ),
                    _Row(
                      title: 'Trash',
                      trailing: Text(
                        '${allNotes.trashed.length} ${allNotes.trashed.length == 1 ? 'note' : 'notes'} · emptied after 30 days',
                        style: T.sans(size: 13, color: c.pencil),
                      ),
                      onTap: () => Navigator.of(context).push(instantRoute(const TrashView())),
                    ),
                  ]),
                  const SizedBox(height: 18),

                  const _ReminderSettings(),
                  const SizedBox(height: 18),

                  _section(context, 'Account', Wob.b, [
                    _Row(
                      title: 'Export all notes',
                      trailing: Text('Markdown · .zip', style: T.sans(size: 13, color: c.pencil)),
                      onTap: () async {
                        showToast(context, 'Preparing notesgo-export.zip…');
                        try {
                          await exportAll(allNotes.active);
                        } catch (_) {
                          if (context.mounted) showToast(context, 'Couldn’t export right now');
                        }
                      },
                    ),
                    _Row(
                      title: 'Signed in with Google',
                      trailing: Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.sans(size: 13, color: c.pencil),
                      ),
                    ),
                    if (kDebugMode)
                      Consumer(builder: (context, ref, _) {
                        final on = ref.watch(entitlementProvider.select((e) => e.debug));
                        return _Row(
                          title: 'Debug: pretend Pro',
                          sub: 'Only in debug builds — to test Pro features',
                          trailing: NgSwitch(value: on),
                          onTap: () => ref.read(entitlementProvider.notifier).setDebug(!on),
                        );
                      }),
                    _Row(title: 'Log out', onTap: () => ref.read(profileViewModelProvider.notifier).signOut()),
                    _Row(
                      title: 'Delete account',
                      color: c.danger,
                      onTap: () => _deleteAccount(context, ref),
                    ),
                  ]),
                  const SizedBox(height: 22),
                  _section(context, 'About', Wob.a, [
                    _Row(title: 'Privacy Policy', onTap: () => _open(kPrivacyUrl)),
                    _Row(title: 'Terms of Use', onTap: () => _open(kTermsUrl)),
                    _Row(
                      title: 'Contact & feedback',
                      trailing: Text(kSupportEmail,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: T.sans(size: 13, color: c.pencil)),
                      onTap: () => _open('mailto:$kSupportEmail?subject=NotesGo%20feedback'),
                    ),
                  ]),
                  const SizedBox(height: 18),
                  Text('NotesGo $kAppVersion · made with paper & patience',
                      textAlign: TextAlign.center, style: T.sans(size: 12, color: c.pencil)),
                ],
              ),
            ),
          ]),
        );
      },
    );
  }

  static Future<void> _open(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  Widget _section(BuildContext context, String title, Wob v, List<Widget> rows) =>
      settingsSection(context, title, v, rows);

  Future<void> _editProfile(BuildContext context, WidgetRef ref) async {
    final profileVm = ref.read(profileViewModelProvider.notifier);
    final p = ref.read(profileViewModelProvider).value;
    if (p == null) return;
    final name = TextEditingController(text: p.name);
    final bio = TextEditingController(text: p.bio);
    final ok = await showPaperSheet<bool>(context, builder: (ctx) {
      final c = NgTheme.colors(ctx);
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          HandTitle('Edit profile', size: 28),
          const SizedBox(height: 6),
          Text('Shown on your public page at ${PublicLinks.profileLink(p.username)}',
              style: T.sans(size: 13, color: c.pencil)),
          const SizedBox(height: 14),
          NgField(label: 'Your name', controller: name),
          const SizedBox(height: 12),
          NgField(
            label: 'Bio',
            controller: bio,
            maxLines: 4,
            variant: Wob.a,
            hint: 'Notes on habits, books and small ideas…',
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(flex: 10, child: NgButton(label: 'Cancel', height: 50, onTap: () => Navigator.pop(ctx, false))),
            const SizedBox(width: 10),
            Expanded(
              flex: 13,
              child: PrimaryButton(
                label: 'Save',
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
    if (ok == true) {
      profileVm.updateProfile(name: name.text, bio: bio.text);
      if (context.mounted) showToast(context, 'Profile saved');
    }
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final count = ref.read(notesViewModelProvider).all.length;
    final un = ref.read(profileViewModelProvider).value?.username ?? '';
    final ok = await confirmDialog(
      context,
      title: 'Delete your account?',
      body: 'All $count notes, your public page and every shared link will be removed. '
          'Export your notes first if you want a copy.',
      okLabel: 'Delete account',
      typeToConfirm: un.isEmpty ? null : un,
    );
    if (!ok || !context.mounted) return;
    showToast(context, 'Deleting your account…');
    final err = await ref.read(profileViewModelProvider.notifier).deleteAccount();
    if (err != null && context.mounted) showToast(context, err, duration: const Duration(seconds: 4));
  }
}

/// One settings row (min 52pt), optional leading icon, sub-text and trailing.
class _Row extends StatelessWidget {
  final String title;
  final String? sub;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool bold;
  final Color? color;
  const _Row({required this.title, this.sub, this.leading, this.trailing, this.onTap, this.bold = false, this.color});

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    final row = Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(children: [
        if (leading != null) ...[leading!, const SizedBox(width: 12)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title,
                style: T.sans(
                    size: 15, weight: bold ? FontWeight.w700 : FontWeight.w500, color: color ?? c.ink)),
            if (sub != null) Text(sub!, style: T.sans(size: 13, color: c.pencil)),
          ]),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 12),
          Flexible(child: Align(alignment: Alignment.centerRight, widthFactor: 1, child: trailing!)),
        ],
      ]),
    );
    if (onTap == null) return row;
    return Tap(onTap: onTap, label: title, child: row);
  }
}

/// A titled settings card with dashed separators between rows.
Widget settingsSection(BuildContext context, String title, Wob v, List<Widget> rows) {
  final c = NgTheme.colors(context);

  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    HandTitle(title, size: 21),
    const SizedBox(height: 6),
    WobBox(
      variant: v,
      color: c.note,
      borderColor: c.ink,
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) DashedLine(color: c.sand),
          rows[i],
        ],
      ]),
    ),
  ]);
}

/// Reminders: permission status, exact times and the default times used
/// by "Later today" / "Tomorrow".
class _ReminderSettings extends ConsumerStatefulWidget {
  const _ReminderSettings();
  @override
  ConsumerState<_ReminderSettings> createState() => _ReminderSettingsState();
}

class _ReminderSettingsState extends ConsumerState<_ReminderSettings> with WidgetsBindingObserver {
  bool? allowed;
  bool exact = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Coming back from the phone's settings screen.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final reminders = ref.read(remindersControllerProvider);
    final a = await reminders.notificationsAllowed();
    final e = await reminders.canUseExactTimes();
    if (mounted) {
      setState(() {
        allowed = a;
        exact = e;
      });
    }
  }

  Future<void> _pickTime(bool morningSlot) async {
    final s = ref.read(settingsViewModelProvider);
    // Read before the picker: this screen may be gone when it closes.
    final vm = ref.read(settingsViewModelProvider.notifier);
    final initial = morningSlot ? morningTime(s) : eveningTime(s);
    final t = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: morningSlot ? '“Tomorrow” reminders at' : '“Later today” reminders at',
    );
    if (t == null) return;
    if (morningSlot) {
      vm.setMorningMin(t.hour * 60 + t.minute);
    } else {
      vm.setEveningMin(t.hour * 60 + t.minute);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    final s = ref.watch(settingsViewModelProvider);
    final h24 = MediaQuery.of(context).alwaysUse24HourFormat;
    final phone = RemindersController.supported;
    final android = phone && Theme.of(context).platform == TargetPlatform.android;
    return settingsSection(context, 'Reminders', Wob.b, [
      if (phone)
        _Row(
          leading: NgIcon(NgIcons.bell, size: 22, color: c.ink),
          title: 'Notifications',
          sub: allowed == null
              ? 'Checking…'
              : allowed!
                  ? 'On — reminders will ring on this phone'
                  : 'Off — tap to allow reminder notifications',
          bold: true,
          onTap: allowed == true
              ? null
              : () async {
                  await ref.read(remindersControllerProvider).askPermission();
                  if (mounted) _refresh();
                },
        )
      else
        _Row(
          leading: NgIcon(NgIcons.bell, size: 22, color: c.ink),
          title: 'Notifications',
          sub: 'Reminders ring on the NotesGo phone app',
          bold: true,
        ),
      if (android)
        _Row(
          title: 'Exact times',
          sub: exact ? 'Reminders ring right on time' : 'May arrive a few minutes late — tap to allow',
          trailing: NgSwitch(value: exact),
          onTap: exact
              ? null
              : () async {
                  await ref.read(remindersControllerProvider).askExactTimes();
                  if (mounted) _refresh();
                },
        ),
      _Row(
        title: '“Tomorrow” time',
        sub: 'Used by the quick reminder picks',
        trailing: Text(clockLabel(s.morningMin ~/ 60, s.morningMin % 60, h24: h24),
            style: T.sans(size: 14, weight: FontWeight.w700, color: c.rust)),
        onTap: () => _pickTime(true),
      ),
      _Row(
        title: '“Later today” time',
        trailing: Text(clockLabel(s.eveningMin ~/ 60, s.eveningMin % 60, h24: h24),
            style: T.sans(size: 14, weight: FontWeight.w700, color: c.rust)),
        onTap: () => _pickTime(false),
      ),
      if (android)
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
          child: Text(
            'Reminders late on Xiaomi, Oppo, Vivo or Samsung? Turn off battery optimisation for NotesGo in your phone’s settings.',
            style: T.sans(size: 12, height: 1.45, color: c.pencil),
          ),
        ),
    ]);
  }
}

/// "Go Pro" invitation, or a thank-you card for Pro users.
class _ProCard extends ConsumerWidget {
  const _ProCard();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pro = ref.watch(proProvider);
    void open() => Navigator.of(context).push(instantRoute<void>(const ProView()));
    if (pro) {
      return WobBox(
        variant: Wob.a,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        color: const Color(0xFFFFF3C4),
        onTap: open,
        semanticLabel: 'NotesGo Pro is on',
        child: Row(children: [
          NgIcon(NgIcons.star, size: 22, color: Ng.ink, fill: Ng.kraft),
          const SizedBox(width: 10),
          Expanded(
            child: Text('NotesGo Pro is on — thank you!',
                style: T.sans(size: 14, weight: FontWeight.w700, color: Ng.ink)),
          ),
          NgIcon(NgIcons.chevron, size: 18, color: Ng.ink),
        ]),
      );
    }
    return WobBox(
      variant: Wob.a,
      rotate: .5,
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      color: Ng.rust,
      borderWidth: 2,
      shadow: const Offset(3, 4),
      onTap: open,
      semanticLabel: 'Get NotesGo Pro',
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Get NotesGo Pro', style: T.hand(context, size: 24, color: Ng.note, height: 1.05)),
            const SizedBox(height: 3),
            Text('More papers, templates, checklists, your own page look — and no ads.',
                style: T.sans(size: 13, height: 1.35, color: const Color(0xFFF6E7D8))),
          ]),
        ),
        const SizedBox(width: 10),
        NgIcon(NgIcons.star, size: 30, color: Ng.ink, fill: Ng.kraft),
      ]),
    );
  }
}
