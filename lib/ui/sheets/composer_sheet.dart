import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../screens/screen_exports.dart';

enum _CreateTab { event, task, log, countdown }

/// Mutable form state for [ComposerSheet].
class ComposerState {
  ItemType type = ItemType.event;
  String title = '';
  String date;
  String start = '';
  String end = '';
  bool allDay = false;
  String repeat = 'none';
  int customEvery = 1;
  String customUnit = 'week';
  List<int> customDays = <int>[];
  String pri = 'med';
  String alert = '';
  String loc = '';
  String notes = '';
  List<Sub> subs = <Sub>[];
  String emoji = '🎯';
  int target = 14;
  String icon = 'scissors';
  int k = 1;
  String last;
  String? editId;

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
  static const List<String> countdownEmojis = <String>['🎯', '✈️', '🎂', '🎓', '💍', '🎄', '🏖️', '🚀', '🎉'];
  static const List<(int, String)> _weekdayChips = <(int, String)>[
    (1, 'M'),
    (2, 'T'),
    (3, 'W'),
    (4, 'T'),
    (5, 'F'),
    (6, 'S'),
    (0, 'S'),
  ];

  late final ComposerState c;
  final TextEditingController titleCtl = TextEditingController();
  final TextEditingController locCtl = TextEditingController();
  final TextEditingController notesCtl = TextEditingController();
  final TextEditingController targetCtl = TextEditingController();
  final TextEditingController subCtl = TextEditingController();
  final FocusNode titleFocus = FocusNode();
  _CreateTab _tab = _CreateTab.event;
  bool logMode = false;
  int shake = 0;
  bool isEdit = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final today = ymd(ref.read(clockProvider).now());
    final nav = ref.read(navProvider);
    var date = widget.date;
    if (widget.itemId == null && date == null && nav.tab == Tab.cal) date = nav.selected ?? today;
    logMode = widget.mode == 'log' && widget.itemId == null;
    c = ComposerState(today: today, date: date ?? today);
    isEdit = widget.itemId != null;

    final it = ref.read(itemByIdProvider(widget.itemId ?? ''));
    if (it != null) {
      c.type = it.type;
      c.title = it.title;
      c.date = it.date ?? '';
      c.start = it.start ?? '';
      c.end = it.end ?? '';
      c.allDay = it.allDay;
      c.pri = it.pri ?? 'med';
      c.alert = it.alert ?? '';
      c.loc = it.loc ?? '';
      c.notes = it.notes ?? '';
      c.subs = List<Sub>.of(it.subs);
      c.k = it.k == 0 ? 1 : it.k;
      c.editId = it.id;
      _loadRepeat(it.repeat);
    } else if (logMode) {
      _tab = _CreateTab.log;
    } else {
      if (widget.presetType != null) c.type = widget.presetType!;
      _tab = c.type == ItemType.task ? _CreateTab.task : _CreateTab.event;
      if (c.type == ItemType.task && widget.date == null && nav.tab == Tab.tasks && nav.taskTab == TaskTab.anytime) {
        c.date = '';
      }
      if (c.type != ItemType.task) {
        _fillTimes();
      } else {
        c.start = '';
        c.end = '';
      }
    }

    titleCtl.text = c.title;
    locCtl.text = c.loc;
    notesCtl.text = c.notes;
    targetCtl.text = '${c.target}';

    Future<void>.delayed(const Duration(milliseconds: 380), () {
      if (mounted && !isEdit) titleFocus.requestFocus();
    });
  }

  void _loadRepeat(Repeat? rep) {
    if (rep == null) {
      c.repeat = 'none';
      return;
    }
    final preset = repKey(rep);
    if (preset != 'none') {
      c.repeat = preset;
      c.customUnit = rep.unit;
      c.customEvery = rep.every;
      c.customDays = List<int>.of(rep.days);
    } else {
      c.repeat = 'custom';
      c.customUnit = rep.unit;
      c.customEvery = rep.every < 1 ? 1 : rep.every;
      c.customDays = List<int>.of(rep.days);
    }
  }

  Repeat? _buildRepeat() {
    if (c.repeat == 'none') return null;
    if (c.repeat == 'biweekly') return const Repeat(unit: 'week', every: 2);
    if (c.repeat == 'custom') {
      return Repeat(
        unit: c.customUnit,
        every: c.customEvery < 1 ? 1 : c.customEvery,
        days: c.customUnit == 'week' ? List<int>.of(c.customDays) : const <int>[],
      );
    }
    return kRepeatPresets[c.repeat];
  }

  void _fillTimes() {
    final now = ref.read(clockProvider).now();
    final today = ymd(now);
    if (c.type == ItemType.event && !c.allDay) {
      if (c.start.isEmpty) {
        final nm = nowMin(now);
        c.start = c.date == today ? hm(((nm + 20).ceil() ~/ 30 * 30).clamp(0, 23 * 60 + 30)) : '09:00';
      }
      if (c.end.isEmpty || minOf(c.end) <= minOf(c.start)) {
        c.end = hm((minOf(c.start) + 60).clamp(15, 23 * 60 + 55));
      }
    } else if (c.type == ItemType.reminder && c.start.isEmpty) {
      final nm = nowMin(now);
      c.start = c.date == today ? hm(((nm + 20).ceil() ~/ 30 * 30).clamp(0, 23 * 60 + 30)) : '09:00';
    }
  }

  @override
  void dispose() {
    titleCtl.dispose();
    locCtl.dispose();
    notesCtl.dispose();
    targetCtl.dispose();
    subCtl.dispose();
    titleFocus.dispose();
    super.dispose();
  }

  bool get _isLog => logMode || (!isEdit && _tab == _CreateTab.log);
  bool get _isCountdown => !logMode && !isEdit && _tab == _CreateTab.countdown;

  bool _dateRequired() =>
      _isCountdown || c.type == ItemType.event || c.type == ItemType.reminder || c.type == ItemType.birthday;

  Future<void> _save() async {
    if (_saving) return;
    final actions = ref.read(appActionsProvider);
    final title = titleCtl.text.trim();
    if (title.isEmpty) {
      setState(() => shake++);
      actions.buzz(Haptics.titleShake);
      titleFocus.requestFocus();
      return;
    }
    if (!_isLog && _dateRequired() && c.date.isEmpty) {
      actions.toast('Pick a date first');
      return;
    }

    setState(() => _saving = true);
    try {
      final today = ymd(ref.read(clockProvider).now());
      if (_isLog) {
        actions.buzz(Haptics.save);
        await actions.saveLog(
          title: title,
          icon: c.icon,
          target: (int.tryParse(targetCtl.text) ?? 14).clamp(1, 3650),
          last: c.last,
        );
        return;
      }

      if (_isCountdown) {
        actions.buzz(Haptics.save);
        await actions.saveCountdown(
          Countdown(
            id: newId(),
            title: title,
            date: c.date,
            emoji: c.emoji,
            created: today,
          ),
          isNew: true,
        );
        return;
      }

      _fillTimes();
      final rep = _buildRepeat();
      final loc = locCtl.text.trim().isEmpty ? null : locCtl.text.trim();
      final notes = notesCtl.text.trim().isEmpty ? null : notesCtl.text.trim();

      if (c.editId != null) {
        final it = ref.read(itemByIdProvider(c.editId!));
        if (it == null) {
          ref.read(navProvider.notifier).closeSheet();
          return;
        }
        final Item saved;
        switch (c.type) {
          case ItemType.event:
            saved = it.copyWith(
              title: title,
              date: c.date,
              start: c.allDay ? null : c.start,
              end: c.allDay ? null : c.end,
              allDay: c.allDay,
              loc: loc,
              notes: notes,
              k: c.k,
              repeat: rep,
            );
          case ItemType.reminder:
            saved = it.copyWith(
              title: title,
              date: c.date,
              start: c.start,
              alert: c.alert.isEmpty ? null : c.alert,
              loc: loc,
              notes: notes,
              k: c.k,
              repeat: rep,
            );
          case ItemType.birthday:
            saved = it.copyWith(
              title: title,
              date: c.date,
              allDay: true,
              notes: notes,
              k: c.k,
              repeat: kRepeatPresets['yearly'],
            );
          case ItemType.task:
            final taskStart = c.start.isEmpty ? null : c.start;
            final taskDate = c.date.isEmpty ? (rep != null || taskStart != null ? today : null) : c.date;
            saved = it.copyWith(
              title: title,
              date: taskDate,
              start: taskStart,
              alert: taskStart == null || c.alert.isEmpty ? null : c.alert,
              repeat: rep,
              pri: c.pri,
              notes: notes,
              k: c.k,
              subs: c.subs,
            );
        }
        await actions.saveItem(saved, message: 'Changes saved');
        _syncNavAfterSave(saved, today);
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
            start: c.allDay ? null : c.start,
            end: c.allDay ? null : c.end,
            allDay: c.allDay,
            k: c.k,
            repeat: rep,
            loc: loc,
            notes: notes,
          );
          msg = 'Event added';
        case ItemType.reminder:
          item = Item(
            id: id,
            type: ItemType.reminder,
            title: title,
            date: c.date,
            start: c.start,
            alert: c.alert.isEmpty ? null : c.alert,
            k: c.k,
            repeat: rep,
            loc: loc,
            notes: notes,
          );
          msg = c.alert == 'loud' ? 'Alarm set' : 'Reminder set';
        case ItemType.birthday:
          item = Item(
            id: id,
            type: ItemType.birthday,
            title: title,
            date: c.date,
            allDay: true,
            k: c.k,
            repeat: kRepeatPresets['yearly'],
            notes: notes,
          );
          msg = 'Birthday added';
        case ItemType.task:
          final taskStart = c.start.isEmpty ? null : c.start;
          final taskDate = c.date.isEmpty ? (rep != null || taskStart != null ? today : null) : c.date;
          item = Item(
            id: id,
            type: ItemType.task,
            title: title,
            date: taskDate,
            start: taskStart,
            alert: taskStart == null || c.alert.isEmpty ? null : c.alert,
            repeat: rep,
            pri: c.pri,
            k: c.k,
            notes: notes,
            subs: List<Sub>.of(c.subs),
          );
          msg = rep != null ? 'Recurring task added' : 'Task added';
      }
      await actions.saveItem(item, message: msg);
      _syncNavAfterSave(item, today);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _syncNavAfterSave(Item item, String today) {
    final navCtl = ref.read(navProvider.notifier);
    if (item.type == ItemType.task) {
      if (item.date == null) {
        navCtl.setTaskTab(TaskTab.anytime);
      } else if (item.date!.compareTo(today) <= 0) {
        navCtl.setTaskTab(TaskTab.today);
      } else {
        navCtl.setTaskTab(TaskTab.upcoming);
      }
      return;
    }
    if (item.date != null && item.date!.isNotEmpty) {
      final d = pd(item.date!);
      navCtl
        ..setSelected(item.date!)
        ..setCal(d.year, d.month);
    }
  }

  void _addSubtask() {
    final v = subCtl.text.trim();
    if (v.isEmpty) return;
    ref.read(appActionsProvider).buzz(Haptics.tapSmall);
    setState(() {
      c.subs = <Sub>[...c.subs, Sub(t: v)];
      subCtl.clear();
    });
  }

  int _durationMins() {
    if (c.start.isEmpty || c.end.isEmpty) return 60;
    final diff = minOf(c.end) - minOf(c.start);
    return diff > 0 ? diff : 60;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final now = ref.watch(clockProvider).now();
    final today = ymd(now);
    final prefs = ref.watch(prefsProvider).value;
    final hour = prefs?.hour ?? '24h';
    final actions = ref.read(appActionsProvider);

    Widget field(String label, Widget child) => Fld(label: label, child: child);
    final type = c.type;
    final placeholder = _isLog
        ? 'What do you track? e.g. Oil change'
        : _isCountdown
            ? 'What are you counting down to?'
            : <String, String>{
                'event': 'Event name',
                'task': 'What needs doing?',
                'reminder': 'Remind me to…',
                'birthday': 'Whose birthday?',
              }[type.name]!;
    final lab = isEdit
        ? 'Save changes'
        : _isLog
            ? 'Start tracking'
            : _isCountdown
                ? 'Start countdown'
                : <String, String>{
                    'event': 'Add event',
                    'task': 'Add task',
                    'reminder': 'Add reminder',
                    'birthday': 'Add birthday',
                  }[type.name]!;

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
                Text(
                  isEdit
                      ? 'Edit ${kTypeLabels[type]!.toLowerCase()}'
                      : (logMode ? 'Start tracking' : 'Create something'),
                  style: context.tx.shead.copyWith(color: t.text),
                ),
                const SizedBox(height: 4),
                Text(
                  isEdit
                      ? 'Change anything, then save'
                      : (_isLog
                          ? 'Track days since any habit or upkeep'
                          : (_isCountdown ? 'Count days until a milestone' : 'Everything goes where it belongs')),
                  style: context.tx.sheadSmall,
                ),
                const SizedBox(height: 14),
                if (!isEdit && !logMode)
                  SegControl(
                    small: true,
                    options: const <SegOption>[
                      SegOption('event', 'Event'),
                      SegOption('task', 'Task'),
                      SegOption('log', 'Log'),
                      SegOption('countdown', 'Countdown'),
                    ],
                    value: _tab.name,
                    onHaptic: () => actions.buzz(Haptics.tapSmall),
                    onChanged: (v) => setState(() {
                      _tab = _CreateTab.values.firstWhere((x) => x.name == v);
                      if (_tab == _CreateTab.event) {
                        if (c.type == ItemType.task) c.type = ItemType.event;
                        if (c.date.isEmpty) c.date = today;
                        _fillTimes();
                      } else if (_tab == _CreateTab.task) {
                        c.type = ItemType.task;
                        c.start = '';
                        c.end = '';
                      } else if (_tab == _CreateTab.countdown) {
                        if (c.date.isEmpty || c.date == today) c.date = addKey(today, 7);
                      }
                    }),
                  ),
                field(
                  'Title',
                  Inp(
                    controller: titleCtl,
                    focusNode: titleFocus,
                    placeholder: placeholder,
                    shakeKey: shake,
                    onChanged: (v) => c.title = v,
                    onSubmitted: (_) => _save(),
                  ),
                ),
                if (_isLog)
                  _logFields(context, today)
                else if (_isCountdown)
                  _countdownFields(context, today)
                else ...<Widget>[
                  if (!isEdit && _tab == _CreateTab.event) _eventKindChips(context, today),
                  _dateSection(context, today, type),
                  if (type == ItemType.event) _eventTimeSection(context, now, today, hour),
                  if (type == ItemType.reminder) _reminderTimeSection(context, now, today, hour, prefs),
                  if (type == ItemType.task) _taskSection(context, now, today, hour),
                  if (type == ItemType.event || type == ItemType.reminder || type == ItemType.task)
                    _repeatSection(context),
                  if (type == ItemType.event || type == ItemType.reminder)
                    field('Location', Inp(controller: locCtl, placeholder: 'Optional', onChanged: (v) => c.loc = v)),
                  _colourSection(context),
                  field(
                    'Notes',
                    Inp(
                      controller: notesCtl,
                      placeholder: 'Optional',
                      maxLines: 3,
                      onChanged: (v) => c.notes = v,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                CalyxButton(
                  label: _saving ? 'Saving…' : lab,
                  icon: 'check',
                  onTap: _save,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _eventKindChips(BuildContext context, String today) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          for (final kind in const <(ItemType, String)>[
            (ItemType.event, 'Calendar event'),
            (ItemType.reminder, 'Alert / Reminder'),
            (ItemType.birthday, 'Birthday'),
          ])
            _ChoiceChip(
              label: kind.$2,
              active: c.type == kind.$1,
              onTap: () {
                ref.read(appActionsProvider).buzz(Haptics.tapSmall);
                setState(() {
                  c.type = kind.$1;
                  if (c.date.isEmpty) c.date = today;
                  if (kind.$1 == ItemType.birthday) {
                    c.allDay = true;
                    c.repeat = 'yearly';
                    c.k = 4;
                  } else {
                    c.allDay = false;
                    _fillTimes();
                  }
                });
              },
            ),
        ],
      ),
    );
  }

  Widget _countdownFields(BuildContext context, String today) {
    final t = context.t;
    final displayDate = c.date.isEmpty ? 'Pick a date' : '${dayLabel(c.date, today: today)} · ${longDate(c.date)}';
    final inWeek = addKey(today, 7);
    final inMonth = addKey(today, 30);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Fld(
          label: 'Icon',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final e in countdownEmojis)
                GestureDetector(
                  onTap: () {
                    ref.read(appActionsProvider).buzz(Haptics.tapSmall);
                    setState(() => c.emoji = e);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: c.emoji == e ? t.accentSoft : t.surface,
                      borderRadius: BorderRadius.circular(t.rMd),
                      border: Border.all(
                        color: c.emoji == e ? t.accent : t.line,
                        width: t.id == 'editorial' ? 2 : t.bw,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(e, style: const TextStyle(fontSize: 20)),
                  ),
                ),
            ],
          ),
        ),
        DateField(
          label: 'Target date',
          value: c.date.isEmpty ? inWeek : c.date,
          display: displayDate,
          first: today,
          onChanged: (v) => setState(() => c.date = v),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _ChoiceChip(
                label: 'In 7 days',
                active: c.date == inWeek,
                onTap: () => setState(() => c.date = inWeek),
              ),
              _ChoiceChip(
                label: 'In 30 days',
                active: c.date == inMonth,
                onTap: () => setState(() => c.date = inMonth),
              ),
              _ChoiceChip(
                label: 'Pick date',
                active: false,
                color: t.surface2,
                onTap: () async {
                  final k = await Pickers.date(context, initial: c.date.isEmpty ? inWeek : c.date, first: today);
                  if (k != null && mounted) setState(() => c.date = k);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _dateSection(BuildContext context, String today, ItemType type) {
    final t = context.t;
    final label = type == ItemType.task ? 'Due date' : 'Date';
    final displayDate = c.date.isEmpty ? 'Anytime' : '${dayLabel(c.date, today: today)} · ${longDate(c.date)}';
    final tomorrow = addKey(today, 1);
    final nextWeek = addKey(today, 7);
    final chips = <(String, String, String)>[
      ('today', 'Today', today),
      ('tomorrow', 'Tomorrow', tomorrow),
      ('week', 'Next week', nextWeek),
      if (type == ItemType.task) ('none', 'Anytime', ''),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DateField(
          label: label,
          value: c.date.isEmpty ? today : c.date,
          display: displayDate,
          onChanged: (v) => setState(() => c.date = v),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final ch in chips)
                _ChoiceChip(
                  label: ch.$2,
                  active: c.date == ch.$3,
                  onTap: () {
                    ref.read(appActionsProvider).buzz(Haptics.tapSmall);
                    setState(() => c.date = ch.$3);
                  },
                ),
              _ChoiceChip(
                label: 'Pick date',
                active: false,
                color: t.surface2,
                onTap: () async {
                  final k = await Pickers.date(context, initial: c.date.isEmpty ? today : c.date);
                  if (k != null && mounted) setState(() => c.date = k);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _eventTimeSection(BuildContext context, DateTime now, String today, String hour) {
    final durMins = _durationMins();
    final plus15 = hm(((nowMin(now).ceil() + 15) ~/ 5 * 5).clamp(0, 23 * 60 + 55));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('All day', style: context.tx.body(15, weight: FontWeight.w600, color: context.t.text)),
                    Text('No specific start or end time', style: context.tx.srowSmall),
                  ],
                ),
              ),
              Tg(
                on: c.allDay,
                onChanged: (v) {
                  ref.read(appActionsProvider).buzz(Haptics.toggle);
                  setState(() {
                    c.allDay = v;
                    if (!v) _fillTimes();
                  });
                },
              ),
            ],
          ),
        ),
        if (!c.allDay) ...<Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: TimeField(
                  label: 'Starts',
                  value: c.start,
                  display: c.start.isEmpty ? null : fmtT(c.start, hour: hour),
                  onChanged: (v) => setState(() {
                    final prevDur = _durationMins();
                    c.start = v;
                    c.end = hm((minOf(v) + prevDur).clamp(15, 23 * 60 + 59));
                  }),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TimeField(
                  label: 'Ends',
                  value: c.end,
                  display: c.end.isEmpty ? null : fmtT(c.end, hour: hour),
                  onChanged: (v) => setState(() {
                    if (v.isEmpty || minOf(v) <= minOf(c.start)) {
                      c.end = hm((minOf(c.start) + 60).clamp(15, 23 * 60 + 59));
                    } else {
                      c.end = v;
                    }
                  }),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final st in <(String, String)>[
                  if (c.date == today) (plus15, 'In 15m'),
                  ('09:00', fmtT('09:00', hour: hour)),
                  ('14:00', fmtT('14:00', hour: hour)),
                  ('18:00', fmtT('18:00', hour: hour)),
                ])
                  _ChoiceChip(
                    label: st.$2,
                    active: c.start == st.$1,
                    onTap: () {
                      ref.read(appActionsProvider).buzz(Haptics.tapSmall);
                      setState(() {
                        final prevDur = _durationMins();
                        c.start = st.$1;
                        c.end = hm((minOf(st.$1) + prevDur).clamp(15, 23 * 60 + 59));
                      });
                    },
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final d in const <(int, String)>[
                  (15, '15m'),
                  (30, '30m'),
                  (60, '1h'),
                  (120, '2h'),
                  (180, '3h'),
                ])
                  _ChoiceChip(
                    label: d.$2,
                    active: durMins == d.$1,
                    onTap: () {
                      ref.read(appActionsProvider).buzz(Haptics.tapSmall);
                      setState(() {
                        if (c.start.isEmpty) _fillTimes();
                        c.end = hm((minOf(c.start) + d.$1).clamp(15, 23 * 60 + 59));
                      });
                    },
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _reminderTimeSection(BuildContext context, DateTime now, String today, String hour, Prefs? prefs) {
    final t = context.t;
    final nm = nowMin(now).ceil();
    final plus15 = hm((nm + 15).clamp(0, 23 * 60 + 55));
    final plus30 = hm((nm + 30).clamp(0, 23 * 60 + 55));
    final plus60 = hm((nm + 60).clamp(0, 23 * 60 + 55));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TimeField(
          label: 'Time',
          value: c.start,
          display: c.start.isEmpty ? null : fmtT(c.start, hour: hour),
          onChanged: (v) => setState(() => c.start = v),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              if (c.date == today) ...<Widget>[
                _ChoiceChip(
                  label: '+15m',
                  active: c.start == plus15,
                  onTap: () => setState(() => c.start = plus15),
                ),
                _ChoiceChip(
                  label: '+30m',
                  active: c.start == plus30,
                  onTap: () => setState(() => c.start = plus30),
                ),
                _ChoiceChip(
                  label: '+1h',
                  active: c.start == plus60,
                  onTap: () => setState(() => c.start = plus60),
                ),
              ],
              _ChoiceChip(
                label: fmtT('09:00', hour: hour),
                active: c.start == '09:00',
                onTap: () => setState(() => c.start = '09:00'),
              ),
              _ChoiceChip(
                label: fmtT('20:00', hour: hour),
                active: c.start == '20:00',
                onTap: () => setState(() => c.start = '20:00'),
              ),
            ],
          ),
        ),
        Fld(
          label: 'Alert style',
          child: SegControl(
            small: true,
            margin: EdgeInsets.zero,
            options: const <SegOption>[
              SegOption('', 'App default'),
              SegOption('standard', 'Standard'),
              SegOption('loud', 'Loud alarm'),
            ],
            value: c.alert,
            onHaptic: () => ref.read(appActionsProvider).buzz(Haptics.tapSmall),
            onChanged: (v) => setState(() => c.alert = v),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            children: <Widget>[
              CalyxIcon(c.alert == 'loud' ? 'bell' : 'clock', size: 18, color: t.muted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  c.alert == 'loud'
                      ? 'Full-screen alarm with a looping tone'
                      : c.alert == 'standard'
                          ? 'High-priority notification'
                          : 'Uses the style chosen in Settings',
                  style: context.tx.srowSmall,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _taskSection(BuildContext context, DateTime now, String today, String hour) {
    final t = context.t;
    final plus15 = hm((nowMin(now).ceil() + 15).clamp(0, 23 * 60 + 55));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Fld(
          label: 'Remind at',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (c.start.isNotEmpty)
                TimeField(
                  label: 'Time',
                  value: c.start,
                  display: fmtT(c.start, hour: hour),
                  onChanged: (v) => setState(() {
                    c.start = v;
                    if (c.date.isEmpty) c.date = today;
                  }),
                ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  _ChoiceChip(
                    label: 'No time',
                    active: c.start.isEmpty,
                    onTap: () {
                      ref.read(appActionsProvider).buzz(Haptics.tapSmall);
                      setState(() {
                        c.start = '';
                        c.alert = '';
                      });
                    },
                  ),
                  for (final st in <(String, String)>[
                    if (c.date.isEmpty || c.date == today) (plus15, '+15m'),
                    ('09:00', fmtT('09:00', hour: hour)),
                    ('14:00', fmtT('14:00', hour: hour)),
                    ('18:00', fmtT('18:00', hour: hour)),
                  ])
                    _ChoiceChip(
                      label: st.$2,
                      active: c.start == st.$1,
                      onTap: () {
                        ref.read(appActionsProvider).buzz(Haptics.tapSmall);
                        setState(() {
                          c.start = st.$1;
                          if (c.date.isEmpty) c.date = today;
                        });
                      },
                    ),
                ],
              ),
              if (c.start.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                SegControl(
                  small: true,
                  margin: EdgeInsets.zero,
                  options: const <SegOption>[
                    SegOption('', 'App default'),
                    SegOption('standard', 'Standard'),
                    SegOption('loud', 'Loud alarm'),
                  ],
                  value: c.alert,
                  onHaptic: () => ref.read(appActionsProvider).buzz(Haptics.tapSmall),
                  onChanged: (v) => setState(() => c.alert = v),
                ),
              ],
            ],
          ),
        ),
        Fld(
          label: 'Priority',
          child: SegControl(
            small: true,
            margin: EdgeInsets.zero,
            options: const <SegOption>[
              SegOption('low', 'Low'),
              SegOption('med', 'Medium'),
              SegOption('high', 'High'),
            ],
            value: c.pri,
            onHaptic: () => ref.read(appActionsProvider).buzz(Haptics.tapSmall),
            onChanged: (v) => setState(() => c.pri = v),
          ),
        ),
        Fld(
          label: 'Subtasks',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (var i = 0; i < c.subs.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: <Widget>[
                      CheckBox(
                        checked: c.subs[i].d,
                        onTap: () => setState(() {
                          final next = List<Sub>.of(c.subs);
                          next[i] = next[i].copyWith(d: !next[i].d);
                          c.subs = next;
                        }),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          c.subs[i].t,
                          style: context.tx
                              .body(14.5, color: c.subs[i].d ? t.muted : t.text)
                              .copyWith(decoration: c.subs[i].d ? TextDecoration.lineThrough : null),
                        ),
                      ),
                      Press(
                        onTap: () => setState(() {
                          final next = List<Sub>.of(c.subs)..removeAt(i);
                          c.subs = next;
                        }),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: CalyxIcon('x', size: 16, color: t.muted),
                        ),
                      ),
                    ],
                  ),
                ),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Inp(
                      controller: subCtl,
                      placeholder: 'Add a step…',
                      onSubmitted: (_) => _addSubtask(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AddButton(label: 'Add', icon: 'plus', onTap: _addSubtask),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _repeatSection(BuildContext context) {
    final t = context.t;
    return Fld(
      label: 'Repeat',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SelectInp(
            value: c.repeat,
            options: const <(String, String)>[
              ('none', 'Does not repeat'),
              ('daily', 'Every day'),
              ('weekdays', 'Weekdays'),
              ('weekly', 'Every week'),
              ('biweekly', 'Every 2 weeks'),
              ('monthly', 'Every month'),
              ('yearly', 'Every year'),
              ('custom', 'Custom…'),
            ],
            onChanged: (v) => setState(() {
              c.repeat = v;
              if (v == 'custom' && c.customDays.isEmpty && c.date.isNotEmpty) {
                c.customDays = <int>[pd(c.date).weekday % 7];
              }
            }),
          ),
          if (c.repeat == 'custom') ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Text('Every', style: context.tx.body(14, color: t.muted)),
                const SizedBox(width: 10),
                _StepperBtn(
                  icon: 'minus',
                  onTap: () => setState(() => c.customEvery = (c.customEvery - 1).clamp(1, 30)),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text('${c.customEvery}', style: context.tx.body(15, weight: FontWeight.w700, color: t.text)),
                ),
                _StepperBtn(
                  icon: 'plus',
                  onTap: () => setState(() => c.customEvery = (c.customEvery + 1).clamp(1, 30)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SelectInp(
                    height: 40,
                    value: c.customUnit,
                    options: const <(String, String)>[
                      ('day', 'days'),
                      ('week', 'weeks'),
                      ('month', 'months'),
                      ('year', 'years'),
                    ],
                    onChanged: (u) => setState(() => c.customUnit = u),
                  ),
                ),
              ],
            ),
            if (c.customUnit == 'week') ...<Widget>[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  for (final wd in _weekdayChips)
                    Press(
                      onTap: () => setState(() {
                        final days = List<int>.of(c.customDays);
                        if (days.contains(wd.$1)) {
                          if (days.length > 1) days.remove(wd.$1);
                        } else {
                          days.add(wd.$1);
                        }
                        c.customDays = days;
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: c.customDays.contains(wd.$1) ? t.accent : t.surface,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: c.customDays.contains(wd.$1) ? t.accent : t.line,
                            width: t.bw > 0 ? t.bw : 1,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          wd.$2,
                          style: context.tx.body(
                            13,
                            weight: FontWeight.w700,
                            color: c.customDays.contains(wd.$1) ? t.onAccent : t.text,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _colourSection(BuildContext context) {
    final t = context.t;
    return Fld(
      label: 'Colour',
      child: Row(
        children: <Widget>[
          for (var i = 1; i <= 5; i++)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: () {
                  ref.read(appActionsProvider).buzz(Haptics.tapSmall);
                  setState(() => c.k = i);
                },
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
    );
  }

  Widget _logFields(BuildContext context, String today) {
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Fld(
          label: 'Icon',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final i in logIcons)
                GestureDetector(
                  onTap: () {
                    ref.read(appActionsProvider).buzz(Haptics.tapSmall);
                    setState(() => c.icon = i);
                  },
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
              child: Fld(
                label: 'Aim to repeat every (days)',
                child: Inp(
                  controller: targetCtl,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DateField(
                label: 'Last done',
                value: c.last,
                display: dayLabel(c.last, today: today),
                onChanged: (v) => setState(() => c.last = v),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final d in const <int>[7, 14, 30, 90])
                _ChoiceChip(
                  label: 'Every ${d}d',
                  active: targetCtl.text == '$d',
                  onTap: () => setState(() => targetCtl.text = '$d'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({required this.label, required this.active, required this.onTap, this.color});

  final String label;
  final bool active;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Press(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: active ? t.accent : (color ?? t.surface2),
          borderRadius: BorderRadius.circular(t.rPill),
          border: t.bw > 0 ? Border.all(color: active ? t.accent : t.line, width: t.bw) : null,
        ),
        child: Text(
          label,
          style: context.tx.body(
            13,
            weight: FontWeight.w600,
            color: active ? t.onAccent : t.text,
          ),
        ),
      ),
    );
  }
}

class _StepperBtn extends StatelessWidget {
  const _StepperBtn({required this.icon, required this.onTap});

  final String icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Press(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(t.rSm),
          border: Border.all(color: t.line, width: t.bw > 0 ? t.bw : 1),
        ),
        child: Center(child: CalyxIcon(icon, size: 16, color: t.text)),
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
