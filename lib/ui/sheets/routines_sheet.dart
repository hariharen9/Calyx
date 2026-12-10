import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/routine.dart';
import '../screens/screen_exports.dart';

/// Browse, apply, and create reusable Checklist Packs & Day-Block Routines.
class RoutinesSheet extends ConsumerStatefulWidget {
  const RoutinesSheet({super.key, this.targetDate});

  final String? targetDate;

  @override
  ConsumerState<RoutinesSheet> createState() => _RoutinesSheetState();
}

class _RoutinesSheetState extends ConsumerState<RoutinesSheet> {
  late String _date;
  bool _creating = false;
  final TextEditingController _titleCtl = TextEditingController();
  final TextEditingController _stepCtl = TextEditingController();
  final List<RoutineStep> _steps = <RoutineStep>[];
  RoutineKind _kind = RoutineKind.checklist;

  @override
  void initState() {
    super.initState();
    _date = widget.targetDate ?? ymd(ref.read(clockProvider).now());
  }

  @override
  void dispose() {
    _titleCtl.dispose();
    _stepCtl.dispose();
    super.dispose();
  }

  void _addStep() {
    final v = _stepCtl.text.trim();
    if (v.isEmpty) return;
    setState(() {
      _steps.add(
        RoutineStep(
          title: v,
          type: _kind == RoutineKind.daypack ? ItemType.event : ItemType.task,
          start: _kind == RoutineKind.daypack ? '09:00' : null,
        ),
      );
      _stepCtl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final actions = ref.read(appActionsProvider);
    final today = ref.watch(todayProvider);
    final saved = routinesOrEmpty(ref.watch(routinesProvider));
    final all = <Routine>[...saved, ...kStarterRoutines];

    if (_creating) {
      return SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 14),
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
                    children: <Widget>[
                      IconBtn(icon: 'chevL', label: 'Back', onTap: () => setState(() => _creating = false)),
                      const SizedBox(width: 8),
                      Text('New routine', style: context.tx.shead.copyWith(color: t.text)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SegControl(
                    options: const <SegOption>[
                      SegOption('checklist', 'Checklist pack'),
                      SegOption('daypack', 'Day blocks'),
                    ],
                    value: _kind.name,
                    onChanged: (v) => setState(() => _kind = RoutineKind.values.firstWhere((e) => e.name == v)),
                  ),
                  const SizedBox(height: 12),
                  Fld(label: 'Title', child: Inp(controller: _titleCtl, placeholder: 'e.g. Sunday Reset, Trip Packing')),
                  const SectionHead('Steps', margin: EdgeInsets.fromLTRB(4, 8, 4, 8)),
                  SurfaceCard(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: <Widget>[
                          for (var i = 0; i < _steps.length; i++)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      _steps[i].title,
                                      style: context.tx.body(14, weight: FontWeight.w600, color: t.text),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () => setState(() => _steps.removeAt(i)),
                                    child: CalyxIcon('x', size: 15, color: t.muted),
                                  ),
                                ],
                              ),
                            ),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Inp(
                                  controller: _stepCtl,
                                  placeholder: 'Add step...',
                                  onSubmitted: (_) => _addStep(),
                                ),
                              ),
                              const SizedBox(width: 8),
                              AddButton(label: 'Add', icon: 'plus', onTap: _addStep),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  CalyxButton(
                    label: 'Save routine',
                    icon: 'check',
                    onTap: () async {
                      final title = _titleCtl.text.trim();
                      if (title.isEmpty || _steps.isEmpty) {
                        actions.toast('Add a title and at least one step');
                        return;
                      }
                      await actions.saveRoutine(
                        Routine(
                          id: newId(),
                          title: title,
                          kind: _kind,
                          icon: _kind == RoutineKind.daypack ? 'cal' : 'tasks',
                          steps: List<RoutineStep>.of(_steps),
                        ),
                      );
                      if (mounted) {
                        setState(() {
                          _creating = false;
                          _titleCtl.clear();
                          _steps.clear();
                        });
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final tmrw = addKey(today, 1);
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 14),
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
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('Routines & packs', style: context.tx.shead.copyWith(color: t.text)),
                          const SizedBox(height: 2),
                          Text('Drop reusable checklists or day blocks onto any date', style: context.tx.sheadSmall),
                        ],
                      ),
                    ),
                    AddButton(label: 'New', icon: 'plus', onTap: () => setState(() => _creating = true)),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: <Widget>[
                    CalyxChip(
                      label: 'Today',
                      selected: _date == today,
                      onTap: () => setState(() => _date = today),
                    ),
                    CalyxChip(
                      label: 'Tomorrow',
                      selected: _date == tmrw,
                      onTap: () => setState(() => _date = tmrw),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                for (final r in all) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SurfaceCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: CalyxTokens.mixTransparent(t.ck(r.k), 16),
                              borderRadius: BorderRadius.circular(t.rMd),
                            ),
                            alignment: Alignment.center,
                            child: CalyxIcon(r.icon, size: 20, color: t.ck(r.k)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(r.title, style: context.tx.body(14.5, weight: FontWeight.w700, color: t.text)),
                                const SizedBox(height: 2),
                                Text(
                                  '${r.steps.length} ${r.kind == RoutineKind.daypack ? 'blocks' : 'steps'}',
                                  style: context.tx.body(12, color: t.muted),
                                ),
                              ],
                            ),
                          ),
                          AddButton(
                            label: 'Apply',
                            icon: 'plus',
                            onTap: () async {
                              await actions.applyRoutine(r, date: _date);
                              if (context.mounted) ref.read(navProvider.notifier).closeSheet();
                            },
                          ),
                        ],
                      ),
                    ),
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
