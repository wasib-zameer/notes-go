import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/text.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/grain.dart';
import '../../../../core/widgets/icons.dart';
import '../../../../core/widgets/wobbly.dart';
import '../../data/models/note.dart';
import '../viewmodels/trash_viewmodel.dart';
import '../widgets/note_cards.dart';

class TrashView extends ConsumerWidget {
  const TrashView({super.key});

  Future<void> _actions(BuildContext context, WidgetRef ref, Note n) async {
    final vm = ref.read(trashViewModelProvider.notifier);
    final res = await showPaperSheet<String>(context, builder: (ctx) {
      final c = NgTheme.colors(ctx);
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
                  Text(label, style: T.sans(size: 15, weight: FontWeight.w500, color: color ?? c.ink)),
                ]),
              ),
            ),
          );
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: HandTitle(n.displayTitle, size: 24),
          ),
          row(NgIcons.history, 'Restore note', 'restore'),
          row(NgIcons.trash, 'Delete forever', 'delete', color: c.danger),
        ]),
      );
    });
    if (!context.mounted || res == null) return;
    if (res == 'restore') {
      vm.restore(n);
      showToast(context, 'Restored to your notes');
    } else if (res == 'delete') {
      final ok = await confirmDialog(
        context,
        title: 'Delete forever?',
        body: '“${n.displayTitle}” will be gone for good. This can’t be undone.',
        okLabel: 'Delete forever',
      );
      if (ok) {
        vm.deleteForever(n);
        if (context.mounted) showToast(context, 'Deleted forever');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(trashViewModelProvider);
    return Scaffold(
      body: Desk(
        child: SafeArea(
          child: Builder(
            builder: (context) {
              final c = NgTheme.colors(context);
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                  child: Row(children: [
                    IconBox(icon: NgIcons.back, label: 'Back to notes', onTap: () => Navigator.pop(context)),
                    const SizedBox(width: 10),
                    Expanded(child: HandTitle('Trash', size: 30, height: 1)),
                    if (items.isNotEmpty)
                      NgButton(
                        label: 'Empty trash',
                        variant: Wob.b,
                        height: 40,
                        fontSize: 14,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        onTap: () async {
                          final ok = await confirmDialog(
                            context,
                            title: 'Empty trash for good?',
                            body: '${items.length} ${items.length == 1 ? 'note' : 'notes'} will be deleted forever. '
                                'This can’t be undone.',
                            okLabel: 'Delete forever',
                          );
                          if (ok) {
                            ref.read(trashViewModelProvider.notifier).emptyTrash();
                            if (context.mounted) showToast(context, 'Trash emptied', bottom: 40);
                          }
                        },
                      ),
                  ]),
                ),
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 90),
                            child: EmptyState(
                              a: const Color(0xFFDFE9F3),
                              b: const Color(0xFFFFFEF0),
                              icon: NgIcons.trash,
                              title: 'Trash is empty',
                              body: 'Deleted notes wait here for 30 days before they’re gone for good.',
                            ),
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
                          children: [
                            Text('Tap a note to restore it or delete it forever.',
                                style: T.sans(size: 13, color: c.pencil)),
                            const SizedBox(height: 12),
                            for (var i = 0; i < items.length; i++) ...[
                              if (i > 0) const SizedBox(height: 10),
                              ListNoteRow(
                                note: items[i],
                                index: i,
                                meta: 'Deleted ${relTime(items[i].trashedAt)} · ${TrashViewModel.daysLeft(items[i])} days left',
                                trailing: NgIcon(NgIcons.history, size: 18, color: c.ink),
                                onTap: () => _actions(context, ref, items[i]),
                              ),
                            ],
                          ],
                        ),
                ),
              ]);
            },
          ),
        ),
      ),
    );
  }
}
