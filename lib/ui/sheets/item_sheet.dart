import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../screens/screen_exports.dart';

/// Read-only detail for any item (`.itemHtml`): rows, task steps, Edit / Done
/// / Delete.
class ItemSheet extends ConsumerWidget {
  const ItemSheet({super.key, required this.itemId});

  final String itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(itemByIdProvider(itemId));
    if (item == null) return const SizedBox.shrink();
    final actions = ref.read(appActionsProvider);
    final t = context.t;
    final nav = ref.watch(navProvider);
    final hour = ref.watch(prefsProvider).value?.hour ?? '24h';
    final prefs = ref.watch(prefsProvider).value;
    final date = nav.sheet?.date ?? item.date ?? ymd(ref.watch(clockProvider).now());
    final isTask = item.type == ItemType.task;
    final color = colOf(item, t.ck, t.hi, t.md, t.lo);
    final rows = <(String, String)>[];
    if (isTask) {
      rows.add(('Due', item.date != null ? longDate(item.date!) : 'No due date'));
      rows.add(('Priority', const <String, String>{'high': 'High', 'med': 'Medium', 'low': 'Low'}[item.pri ?? 'med'] ?? 'Medium'));
    } else if (item.type == ItemType.event) {
      rows.add(('Date', longDate(date)));
      rows.add(('Time', '${fmtT(item.start, hour: hour)} – ${fmtT(endOf(item), hour: hour)} (${dur(minOf(endOf(item)) - minOf(item.start ?? '00:00'))})'));
    } else if (item.type == ItemType.reminder) {
      rows.add(('Date', longDate(date)));
      rows.add(('Time', fmtT(item.start, hour: hour)));
      rows.add(('Alert', (prefs?.alarm ?? 'standard') == 'loud' ? 'Loud alarm' : 'Standard notification'));
    } else {
      rows.add(('Date', longDate(date)));
    }
    if (item.repeat != null) rows.add(('Repeats', repLabel(item.repeat)));
    if (item.loc != null && item.loc!.isNotEmpty) rows.add(('Where', item.loc!));
    if (item.notes != null && item.notes!.isNotEmpty) rows.add(('Notes', item.notes!));
    final subs = item.subs;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const GrabHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Container(width: 6, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(item.title, style: context.tx.shead.copyWith(color: t.text)),
                            const SizedBox(height: 4),
                            Text(
                              '${kTypeLabels[item.type]}${isTask && item.done ? ' · Completed' : ''}',
                              style: context.tx.sheadSmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SurfaceCard(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                  child: Column(
                    children: <Widget>[
                      for (final row in rows)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(border: Border(top: BorderSide(color: t.hair))),
                          child: Row(
                            children: <Widget>[
                              Expanded(child: Text(row.$1, style: context.tx.mrow.copyWith(color: t.muted))),
                              Flexible(
                                flex: 2,
                                child: Text(row.$2, textAlign: TextAlign.right, style: context.tx.mrow.copyWith(color: t.text)),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                if (isTask) ...<Widget>[
                  const SectionHead('Steps', margin: EdgeInsets.fromLTRB(6, 16, 6, 8)),
                  SurfaceCard(
                    child: Column(
                      children: <Widget>[
                        for (var i = 0; i < subs.length; i++) _SubRow(item: item, index: i),
                        _AddSubRow(itemId: item.id),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    if (isTask) ...<Widget>[
                      Expanded(
                        child: CalyxButton(
                          label: item.done ? 'Reopen task' : 'Mark as done',
                          onTap: () {
                            ref.read(navProvider.notifier).closeSheet();
                            actions.setItemDone(item.id, !item.done);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: CalyxButton(
                        label: 'Edit',
                        kind: BtnKind.secondary,
                        icon: 'edit',
                        onTap: () => actions.editItem(item),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                CalyxButton(
                  label: 'Delete${item.repeat != null ? ' series' : ''}',
                  kind: BtnKind.danger,
                  small: true,
                  icon: 'trash',
                  onTap: () => actions.deleteItem(item.id),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SubRow extends ConsumerWidget {
  const _SubRow({required this.item, required this.index});
  final Item item;
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final sub = item.subs[index];
    final actions = ref.read(appActionsProvider);
    return Container(
      decoration: BoxDecoration(border: Border(top: BorderSide(color: index == 0 ? const Color(0x00000000) : t.hair))),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      child: Row(
        children: <Widget>[
          CheckBox(checked: sub.d, onTap: () => actions.toggleSub(item.id, index)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              sub.t,
              style: context.tx.taskTitle.copyWith(
                color: sub.d ? t.muted : t.text,
                decoration: sub.d ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddSubRow extends ConsumerStatefulWidget {
  const _AddSubRow({required this.itemId});
  final String itemId;

  @override
  ConsumerState<_AddSubRow> createState() => _AddSubRowState();
}

class _AddSubRowState extends ConsumerState<_AddSubRow> {
  final TextEditingController ctl = TextEditingController();

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
      child: Inp(
        controller: ctl,
        placeholder: 'Add a step and press enter',
        onSubmitted: (v) {
          ref.read(appActionsProvider).addSub(widget.itemId, v);
          ctl.clear();
        },
      ),
    );
  }
}
