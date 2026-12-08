import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../screens/screen_exports.dart';

/// C is the composer form state (the mock's `C`). It is rebuilt from the
/// repositories whenever the sheet re-renders (`paintSheet()` semantics).
class ComposerState {
  ItemType type = ItemType.event;
  String title = '';
  String date;
  String start = '';
  String end = '';
  String repeat = 'none';
  String pri = 'med';
  String loc = '';
  String notes = '';
  String emoji = '🎯';
  int target = 14;
  String icon = 'scissors';
  int k = 1;
  String last;
  String? editId;
  String? logEditId;

  ComposerState({required String today, String? date, String? mode})
      : date = date ?? today,
        last = today {
    if (mode == 'log') type = ItemType.task;
  }
}

class ComposerSheet extends ConsumerStatefulWidget {
  const ComposerSheet({super.key, this.itemId, this.presetType, this.date, this.mode});

  final String? itemId;
  final ItemType? presetType;
  final String? date;
  final String? mode;

  @override
  ConsumerState<ComposerSheet> createState() => _ComposerSheetState();
}

class _ComposerSheetState extends ConsumerState<ComposerSheet> {
  static const List<String> logIcons = <String>['scissors', 'car', 'dumbbell', 'drop', 'fuel', 'leaf', 'pill', 'book'];

  late final ComposerState c;
  final TextEditingController titleCtl = TextEditingController();
  final TextEditingController locCtl = TextEditingController();
  final TextEditingController notesCtl = TextEditingController();
  final TextEditingController targetCtl = TextEditingController();
  bool logMode = false;
  int shake = 0;
  bool isEdit = false;

  @override
  void initState() {
    super.initState();
    final today = ymd(ref.read(clockProvider).now());
    final nav = ref.read(navProvider);
    final prefs = ref.read(prefsProvider).value;
    var date = widget.date;
    if (widget.itemId == null && date == null && nav.tab == Tab.cal) date = nav.selected ?? today;
    // Log mode is decided first: the log form has no date, time or type.
    logMode = widget.mode == 'log' && widget.itemId == null;
    c = ComposerState(today: today, date: date ?? today);
    isEdit = widget.itemId != null;
    final it = ref.read(itemByIdProvider(widget.itemId ?? ''));
    if (it != null) {
      c.type = it.type;
      c.title = it.title;
      c.date = it.date ?? today;
      c.start = it.start ?? '';
      c.end = it.end ?? '';
      c.repeat = repKey(it.repeat);
      c.pri = it.pri ?? 'med';
      c.loc = it.loc ?? '';
      c.notes = it.notes ?? '';
      c.k = it.k;
      c.editId = it.id;
    } else if (widget.presetType != null) {
      c.type = widget.presetType!;
    }
    titleCtl.text = c.title;
    locCtl.text = c.loc;
    notesCtl.text = c.notes;
    targetCtl.text = '${c.target}';
    if (prefs != null && c.k == 1 && !isEdit) c.k = 1;
    // Only the event/reminder forms need default times.
    if (!isEdit && !logMode) _fillTimes();
    Future<void>.delayed(const Duration(milliseconds: 380), () {
      if (mounted) FocusScope.of(context).requestFocus(FocusNode());
    });
  }

  void _fillTimes() {
    final today = ymd(ref.read(clockProvider).now());
    final now = ref.read(clockProvider).now();
    if (c.type == ItemType.event || c.type == ItemType.reminder) {
      if (c.start.isEmpty) {
        final nm = nowMin(now);
        c.start = c.date == today ? hm((nm + 20).ceil() ~/ 30 * 30) : '09:00';
      }
      if (c.type == ItemType.event && (c.end.isEmpty || minOf(c.end) <= minOf(c.start))) {
        c.end = hm(minOf(c.start) + 60);
      }
    }
  }

  @override
  void dispose() {
    titleCtl.dispose();
    locCtl.dispose();
    notesCtl.dispose();
    targetCtl.dispose();
    super.dispose();
  }

  bool _dateRequired() =>
      c.type == ItemType.event || c.type == ItemType.reminder || c.type == ItemType.birthday;

  Future<void> _save() async {
    final actions = ref.read(appActionsProvider);
    final title = titleCtl.text.trim();
    if (title.isEmpty) {
      setState(() => shake++);
      actions.buzz(Haptics.titleShake);
      return;
    }
    if (_dateRequired() && (c.date.isEmpty)) {
      actions.toast('Pick a date first');
      return;
    }
    _fillTimes();
    final rep = kRepeatPresets[c.repeat];
    final hour = ref.read(prefsProvider).value?.hour ?? '24h';
    if (logMode) {
      actions.buzz(Haptics.save);
      await actions.saveLog(
        title: title,
        icon: c.icon,
        target: int.tryParse(targetCtl.text) ?? 14,
        last: c.last,
      );
      return;
    }
    if (c.editId != null) {
      final it = ref.read(itemByIdProvider(c.editId!));
      if (it == null) {
        ref.read(navProvider.notifier).closeSheet();
        return;
      }
      late Item saved;
      switch (c.type) {
        case ItemType.event:
          saved = it.copyWith(
            title: title,
            date: c.date,
            start: c.start,
            end: c.end,
            loc: locCtl.text,
            notes: notesCtl.text,
            k: c.k,
            repeat: rep,
          );
        case ItemType.reminder:
          saved = it.copyWith(title: title, date: c.date, start: c.start, k: c.k, repeat: rep);
        case ItemType.birthday:
          saved = it.copyWith(title: title, date: c.date);
        case ItemType.task:
          saved = it.copyWith(
            title: title,
            date: c.date.isEmpty ? null : c.date,
            pri: c.pri,
            notes: notesCtl.text,
          );
      }
      await actions.saveItem(saved, message: 'Changes saved');
      _syncCalTab();
      return;
    }
    final id = newId();
    final Item item;
    final String msg;
    switch (c.type) {
      case ItemType.event:
        item = Item(
          id: id,
          type: ItemType.event,
          title: title,
          date: c.date,
          start: c.start,
          end: c.end,
          k: c.k,
          repeat: rep,
          loc: locCtl.text.isEmpty ? null : locCtl.text,
          notes: notesCtl.text.isEmpty ? null : notesCtl.text,
        );
        msg = 'Event added';
      case ItemType.reminder:
        item = Item(
          id: id,
          type: ItemType.reminder,
          title: title,
          date: c.date,
          start: c.start,
          k: c.k,
          repeat: rep,
        );
        msg = 'Reminder set';
      case ItemType.birthday:
        item = Item(
          id: id,
          type: ItemType.birthday,
          title: title,
          date: c.date,
          allDay: true,
          k: c.k,
          repeat: rep,
        );
        msg = 'Birthday added';
      case ItemType.task:
        item = Item(
          id: id,
          type: ItemType.task,
          title: title,
          date: c.date.isEmpty ? null : c.date,
          pri: c.pri,
          notes: notesCtl.text.isEmpty ? null : notesCtl.text,
          subs: const <Sub>[],
        );
        msg = 'Task added';
    }
    await actions.saveItem(item, message: msg);
    _syncCalTab();
    if (hour.isEmpty) return;
  }

  void _syncCalTab() {
    final nav = ref.read(navProvider);
    if (nav.tab != Tab.cal) return;
    final sel = nav.selected;
    if (sel == null) return;
    final d = pd(sel);
    ref.read(navProvider.notifier).setCal(d.year, d.month);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final today = ymd(ref.watch(clockProvider).now());
    final prefs = ref.watch(prefsProvider).value;
    Widget field(String label, Widget child) => Fld(label: label, child: child);
    final type = c.type;
    final placeholder = <String, String>{
      'event': 'Event name',
      'task': 'What needs doing?',
      'reminder': 'Remind me to…',
      'birthday': 'Whose birthday?',
    }[type.name]!;
    final lab = isEdit
        ? 'Save changes'
        : logMode
            ? 'Start tracking'
            : <String, String>{
                'event': 'Add event',
                'task': 'Add task',
                'reminder': 'Add reminder',
                'birthday': 'Add birthday',
              }[type.name]!;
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
                Text(
                  isEdit ? 'Edit ${kTypeLabels[type]!.toLowerCase()}' : (logMode ? 'Start tracking' : 'Create something'),
                  style: context.tx.shead.copyWith(color: t.text),
                ),
                const SizedBox(height: 4),
                Text(isEdit ? 'Change anything, then save' : 'Everything is a time entry', style: context.tx.sheadSmall),
                const SizedBox(height: 14),
                if (!isEdit && !logMode)
                  SegControl(
                    small: true,
                    options: const <SegOption>[
                      SegOption('event', 'Event'),
                      SegOption('task', 'Task'),
                      SegOption('reminder', 'Reminder'),
                      SegOption('birthday', 'Birthday'),
                    ],
                    value: type.name,
                    onChanged: (v) => setState(() {
                      c.type = ItemType.values.firstWhere((x) => x.name == v);
                      if (c.type == ItemType.task && c.date.isEmpty) c.date = today;
                      _fillTimes();
                    }),
                  ),
                field(
                  'Title',
                  Inp(
                    controller: titleCtl,
                    placeholder: logMode ? 'What do you track? e.g. Oil change' : placeholder,
                    shakeKey: shake,
                    onChanged: (v) => c.title = v,
                    onSubmitted: (_) => _save(),
                  ),
                ),
                if (!logMode && (type == ItemType.event || type == ItemType.reminder || type == ItemType.birthday))
                  DateField(label: 'Date', value: c.date, onChanged: (v) => setState(() => c.date = v)),
                // Log mode has no date, time, repeat, location or colour: only
                // name, icon, target interval and the last-done date.
                if (!logMode && type == ItemType.event)
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TimeField(
                          label: 'Starts',
                          value: c.start,
                          onChanged: (v) => setState(() {
                            c.start = v;
                            if (c.end.isEmpty || minOf(c.end) <= minOf(c.start)) c.end = hm(minOf(c.start) + 60);
                          }),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TimeField(
                          label: 'Ends',
                          value: c.end,
                          onChanged: (v) => setState(() => c.end = v.isEmpty ? hm(minOf(c.start) + 60) : v),
                        ),
                      ),
                    ],
                  ),
                if (!logMode && type == ItemType.reminder) TimeField(label: 'Time', value: c.start, onChanged: (v) => setState(() => c.start = v)),
                if (!logMode && type == ItemType.task) ...<Widget>[
                  DateField(label: 'Due date', value: c.date, onChanged: (v) => setState(() => c.date = v)),
                  Padding(
                    padding: const EdgeInsets.only(top: 0, bottom: 14),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final o in const <(String, String)>[
                          ('today', 'Today'),
                          ('tomorrow', 'Tomorrow'),
                          ('week', 'Next week'),
                          ('none', 'Anytime'),
                        ])
                          CalyxChip(
                            label: o.$2,
                            onTap: () => setState(() => c.date = o.$1 == 'today'
                                ? today
                                : o.$1 == 'tomorrow'
                                    ? addKey(today, 1)
                                    : o.$1 == 'week'
                                        ? addKey(today, 7)
                                        : ''),
                          ),
                      ],
                    ),
                  ),
                  field(
                    'Priority',
                    SegControl(
                      small: true,
                      margin: EdgeInsets.zero,
                      options: const <SegOption>[
                        SegOption('low', 'Low'),
                        SegOption('med', 'Medium'),
                        SegOption('high', 'High'),
                      ],
                      value: c.pri,
                      onChanged: (v) => setState(() => c.pri = v),
                    ),
                  ),
                ],
                if (!logMode && (type == ItemType.event || type == ItemType.reminder))
                  field(
                    'Repeat',
                    SelectInp(
                      value: c.repeat,
                      options: const <(String, String)>[
                        ('none', 'Does not repeat'),
                        ('daily', 'Every day'),
                        ('weekdays', 'Weekdays'),
                        ('weekly', 'Every week'),
                        ('monthly', 'Every month'),
                        ('yearly', 'Every year'),
                      ],
                      onChanged: (v) => setState(() => c.repeat = v),
                    ),
                  ),
                if (!logMode && type == ItemType.event)
                  field('Location', Inp(controller: locCtl, placeholder: 'Optional', onChanged: (v) => c.loc = v)),
                if (!logMode && (type == ItemType.event || type == ItemType.reminder))
                  field(
                    'Colour',
                    Row(
                      children: <Widget>[
                        for (var i = 1; i <= 5; i++)
                          Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: GestureDetector(
                              onTap: () => setState(() => c.k = i),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 350),
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: t.ck(i),
                                  shape: BoxShape.circle,
                                  boxShadow: c.k == i
                                      ? <BoxShadow>[
                                          BoxShadow(color: t.bg, spreadRadius: 3),
                                          BoxShadow(color: t.ck(i), spreadRadius: 5),
                                        ]
                                      : null,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (!logMode && (type == ItemType.event || type == ItemType.task))
                  field('Notes', Inp(controller: notesCtl, placeholder: 'Optional', onChanged: (v) => c.notes = v)),
                if (!logMode && prefs != null && type == ItemType.reminder)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(
                      children: <Widget>[
                        CalyxIcon('bell', size: 18, color: t.muted),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Alert: ${prefs.alarm == 'loud' ? 'Loud alarm' : 'Standard notification'}',
                            style: context.tx.srowSmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (logMode) ...<Widget>[
                  field(
                    'Icon',
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final i in logIcons)
                          GestureDetector(
                            onTap: () => setState(() => c.icon = i),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: c.icon == i ? t.accentSoft : t.surface,
                                borderRadius: BorderRadius.circular(t.rMd),
                                border: Border.all(color: t.line, width: t.id == 'editorial' ? 2 : t.bw),
                              ),
                              child: Center(
                                child: CalyxIcon(i, size: 22, color: c.icon == i ? t.accent : t.muted),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: field(
                          'Aim to repeat every (days)',
                          Inp(
                            controller: targetCtl,
                            keyboardType: TextInputType.number,
                            inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DateField(label: 'Last done', value: c.last, onChanged: (v) => setState(() => c.last = v)),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                CalyxButton(label: lab, icon: 'check', onTap: _save),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// TextFieldTapRegion stand-in kept so taps inside sheets never dismiss them.
class ComposerTapRegion extends StatelessWidget {
  const ComposerTapRegion({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
