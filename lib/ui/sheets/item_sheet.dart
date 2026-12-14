import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/note_page.dart';
import '../screens/screen_exports.dart';

/// Detail and quick-action sheet for any item: metadata rows, inline task step
/// check/add/reorder/delete, Complete / Reopen, Edit, and Delete.
class ItemSheet extends ConsumerWidget {
  const ItemSheet({super.key, required this.itemId});

  final String itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(itemByIdProvider(itemId)) ?? ref.watch(mirroredEventByIdProvider(itemId));
    if (item == null) return const SizedBox.shrink();
    final mirrored = isMirroredItem(item);
    final actions = ref.read(appActionsProvider);
    final t = context.t;
    final nav = ref.watch(navProvider);
    final hour = ref.watch(prefsProvider).value?.hour ?? '24h';
    final prefs = ref.watch(prefsProvider).value;
    final date = nav.sheet?.date ?? item.date ?? ymd(ref.watch(clockProvider).now());
    final isTask = item.type == ItemType.task;
    final linkedPages = mirrored ? const <NotePage>[] : ref.watch(pagesLinkedToItemProvider(item.id));
    final color = colOf(item, t.ck, t.hi, t.md, t.lo);
    final rows = <(String, String)>[];
    if (isTask) {
      rows.add(('Due', item.date != null ? longDate(item.date!) : 'No due date'));
      if (item.start != null && item.start!.isNotEmpty) {
        rows.add(('Remind at', fmtT(item.start, hour: hour)));
        final loud = item.alert == 'loud' || (item.alert == null && (prefs?.alarm ?? 'standard') == 'loud');
        rows.add(('Alert', loud ? 'Loud alarm' : 'Standard notification'));
      }
      rows.add(('Priority', const <String, String>{'high': 'High', 'med': 'Medium', 'low': 'Low'}[item.pri ?? 'med'] ?? 'Medium'));
    } else if (item.type == ItemType.event) {
      rows.add(('Date', longDate(date)));
      if (item.allDay) {
        rows.add(('Time', 'All day'));
      } else {
        rows.add(('Time', '${fmtT(item.start, hour: hour)} – ${fmtT(endOf(item), hour: hour)} (${dur(minOf(endOf(item)) - minOf(item.start ?? '00:00'))})'));
      }
    } else if (item.type == ItemType.reminder) {
      rows.add(('Date', longDate(date)));
      rows.add(('Time', fmtT(item.start, hour: hour)));
      final loud = item.alert == 'loud' || (item.alert == null && (prefs?.alarm ?? 'standard') == 'loud');
      rows.add(('Alert', loud ? 'Loud alarm' : 'Standard notification'));
    } else {
      rows.add(('Date', longDate(date)));
    }
    if (item.repeat != null) rows.add(('Repeats', repLabel(item.repeat)));
    if (item.loc != null && item.loc!.isNotEmpty) rows.add(('Where', item.loc!));
    if (item.notes != null && item.notes!.isNotEmpty) rows.add(('Notes', item.notes!));
    final subs = item.subs;
    final doneSubs = subs.where((s) => s.d).length;
    final typeIcon = kTypeIcons[item.type] ?? 'cal';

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
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: CalyxTokens.mixTransparent(color, 16),
                        borderRadius: BorderRadius.circular(t.rMd),
                      ),
                      alignment: Alignment.center,
                      child: CalyxIcon(typeIcon, size: 22, color: color),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            item.title,
                            style: context.tx.shead.copyWith(
                              color: isTask && item.done ? t.muted : t.text,
                              decoration: isTask && item.done ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: <Widget>[
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: CalyxTokens.mixTransparent(color, 14),
                                  borderRadius: BorderRadius.circular(t.rPill),
                                ),
                                child: Text(
                                  kTypeLabels[item.type] ?? '',
                                  style: context.tx.body(11.5, weight: FontWeight.w700, color: color),
                                ),
                              ),
                              if (mirrored)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: t.accentSoft,
                                    borderRadius: BorderRadius.circular(t.rPill),
                                  ),
                                  child: Text(
                                    'Device calendar · Read-only',
                                    style: context.tx.body(11.5, weight: FontWeight.w700, color: t.accent),
                                  ),
                                ),
                              if (isTask && item.done)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: t.accentSoft,
                                    borderRadius: BorderRadius.circular(t.rPill),
                                  ),
                                  child: Text(
                                    'Completed',
                                    style: context.tx.body(11.5, weight: FontWeight.w700, color: t.accent),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SurfaceCard(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                  child: Column(
                    children: <Widget>[
                      for (var i = 0; i < rows.length; i++)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            border: i > 0 ? Border(top: BorderSide(color: t.hair)) : null,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Expanded(child: Text(rows[i].$1, style: context.tx.mrow.copyWith(color: t.muted))),
                              Flexible(
                                flex: 2,
                                child: Text(
                                  rows[i].$2,
                                  textAlign: TextAlign.right,
                                  style: context.tx.mrow.copyWith(color: t.text),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                if (isTask) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 16, 6, 8),
                    child: Row(
                      children: <Widget>[
                        const Expanded(child: SectionHead('Steps', margin: EdgeInsets.zero)),
                        if (subs.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: doneSubs == subs.length ? t.accentSoft : t.surface2,
                              borderRadius: BorderRadius.circular(t.rPill),
                            ),
                            child: Text(
                              '$doneSubs/${subs.length}',
                              style: context.tx.body(
                                11.5,
                                weight: FontWeight.w700,
                                color: doneSubs == subs.length ? t.accent : t.muted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SurfaceCard(
                    child: Column(
                      children: <Widget>[
                        if (subs.length > 1 && Overlay.maybeOf(context) != null)
                          ReorderableList(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: subs.length,
                            onReorderItem: (oldIndex, newIndex) {
                              actions.moveSub(item.id, oldIndex, newIndex);
                            },
                            proxyDecorator: (child, index, animation) => DecoratedBox(
                              decoration: BoxDecoration(
                                color: t.surface,
                                borderRadius: BorderRadius.circular(t.rMd),
                                boxShadow: const <BoxShadow>[
                                  BoxShadow(color: Color.fromRGBO(0, 0, 0, .14), offset: Offset(0, 8), blurRadius: 20),
                                ],
                              ),
                              child: child,
                            ),
                            itemBuilder: (context, i) => ReorderableDelayedDragStartListener(
                              key: ValueKey<String>('sub-${item.id}-$i-${subs[i].t}'),
                              index: i,
                              child: _SubRow(item: item, index: i, total: subs.length),
                            ),
                          )
                        else
                          for (var i = 0; i < subs.length; i++)
                            _SubRow(item: item, index: i, total: subs.length),
                        _AddSubRow(itemId: item.id),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (mirrored)
                  CalyxButton(
                    label: 'Copy to Calyx',
                    icon: 'plus',
                    onTap: () => actions.saveItem(
                      Item(
                        id: newId(),
                        type: item.type,
                        title: item.title,
                        date: item.date,
                        start: item.start,
                        end: item.end,
                        allDay: item.allDay,
                        loc: item.loc,
                        notes: item.notes,
                        k: item.k,
                      ),
                      message: 'Copied to Calyx',
                    ),
                  )
                else ...<Widget>[
                  Row(
                    children: <Widget>[
                      if (isTask) ...<Widget>[
                        Expanded(
                          child: CalyxButton(
                            label: item.done ? 'Reopen' : 'Done',
                            onTap: () {
                              ref.read(navProvider.notifier).closeSheet();
                              actions.setItemDone(item.id, !item.done);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (!item.done) ...<Widget>[
                          Expanded(
                            child: CalyxButton(
                              label: 'Focus',
                              kind: BtnKind.secondary,
                              icon: 'clock',
                              onTap: () {
                                ref.read(navProvider.notifier).closeSheet();
                                actions.openFocus(itemId: item.id, title: item.title);
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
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
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final pg in linkedPages)
                        CalyxChip(
                          label: '${pg.emoji} ${pg.title.isEmpty ? 'Untitled' : pg.title}',
                          selected: true,
                          onTap: () {
                            ref.read(navProvider.notifier).closeSheet();
                            actions.openPageEditor(pg.id);
                          },
                        ),
                      CalyxChip(
                        label: '+ Attach page',
                        selected: false,
                        onTap: () => actions.openPageTemplates(linkedItemId: item.id),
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SubRow extends ConsumerWidget {
  const _SubRow({required this.item, required this.index, required this.total});
  final Item item;
  final int index;
  final int total;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final sub = item.subs[index];
    final actions = ref.read(appActionsProvider);
    return Container(
      decoration: BoxDecoration(
        border: index > 0 ? Border(top: BorderSide(color: t.hair)) : null,
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      child: Row(
        children: <Widget>[
          CheckBox(checked: sub.d, size: 22, onTap: () => actions.toggleSub(item.id, index)),
          const SizedBox(width: 12),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => actions.toggleSub(item.id, index),
              child: Text(
                sub.t,
                style: context.tx.taskTitle.copyWith(
                  color: sub.d ? t.muted : t.text,
                  decoration: sub.d ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
          ),
          if (total > 1) ...<Widget>[
            if (index > 0)
              _StepIconBtn(
                icon: 'chevU',
                label: 'Move step up',
                color: t.muted,
                onTap: () => actions.moveSub(item.id, index, index - 1),
              ),
            if (index < total - 1)
              _StepIconBtn(
                icon: 'chevD',
                label: 'Move step down',
                color: t.muted,
                onTap: () => actions.moveSub(item.id, index, index + 1),
              ),
          ],
          _StepIconBtn(
            icon: 'x',
            label: 'Remove step',
            color: t.muted,
            onTap: () => actions.removeSub(item.id, index),
          ),
        ],
      ),
    );
  }
}

class _StepIconBtn extends StatelessWidget {
  const _StepIconBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: CalyxIcon(icon, size: 14, color: color),
        ),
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

  void _submit() {
    final v = ctl.text.trim();
    if (v.isEmpty) return;
    ref.read(appActionsProvider).addSub(widget.itemId, v);
    ctl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Inp(
              controller: ctl,
              placeholder: 'Add a step...',
              onSubmitted: (_) => _submit(),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _submit,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: t.accentSoft,
                borderRadius: BorderRadius.circular(t.rSm),
              ),
              alignment: Alignment.center,
              child: CalyxIcon('plus', size: 16, color: t.accent),
            ),
          ),
        ],
      ),
    );
  }
}
