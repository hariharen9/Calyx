import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/nlp/parse_nl.dart';
import '../../core/nlp/try_math.dart';
import '../../data/models/note_page.dart';
import '../../data/models/routine.dart';
import '../../state/focus_controller.dart';
import '../screens/screen_exports.dart';
import 'command_actions.dart';

class CmdAction {
  CmdAction({
    required this.key,
    this.section,
    required this.icon,
    required this.title,
    this.sub,
    this.chips,
    this.run,
  });

  final String key;
  final String? section;
  final String icon;
  final String title;
  final String? sub;
  final List<String>? chips;
  final VoidCallback? run;
}

const List<String> kExamples = <String>[
  'dentist next tue 4pm',
  'lunch @cafe 12:30 for 45m',
  'pay rent fri !high',
  'standup every weekday 9:30',
  'remind me in 20m to stretch',
  'countdown to dec 25',
  '9am ist in new york',
  'log haircut',
];

/// `.layer.cmdl` — command bar with the input, the math card, previews,
/// matches and example chips. The panel is clamped to the space between the
/// status bar and the keyboard, so it never runs off the screen.
class CommandBar extends ConsumerStatefulWidget {
  const CommandBar({super.key});

  @override
  ConsumerState<CommandBar> createState() => _CommandBarState();
}

class _CommandBarState extends ConsumerState<CommandBar> {
  final TextEditingController ctl = TextEditingController();
  final FocusNode focus = FocusNode();
  int sel = 0;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 300), () {
      if (mounted) focus.requestFocus();
    });
  }

  @override
  void dispose() {
    ctl.dispose();
    focus.dispose();
    super.dispose();
  }

  void _close() => ref.read(navProvider.notifier).setCommand(false);

  List<String> _chips(ParsedNL p, String hour, String today) {
    final c = <String>[p.isCountdown ? 'Countdown' : (kTypeLabels[p.type] ?? 'Countdown')];
    if (p.date != null) {
      c.add(dayLabel(p.date!, today: today));
    } else if (p.type == ItemType.task) {
      c.add('Anytime');
    }
    if (p.allDay) {
      c.add('All day');
    } else if (p.start != null && p.type != ItemType.task && !p.isCountdown) {
      c.add(fmtT(p.start, hour: hour) + (p.end != null && p.type == ItemType.event ? ' – ${fmtT(p.end, hour: hour)}' : ''));
    }
    if (p.repeat != null) c.add(repLabel(p.repeat));
    if (p.pri != null) c.add('${const <String, String>{'high': 'High', 'med': 'Medium', 'low': 'Low'}[p.pri]} priority');
    if (p.loc != null && p.loc!.isNotEmpty) c.add('@${p.loc!}');
    if (p.notes != null && p.notes!.isNotEmpty) c.add('Has note');
    return c;
  }

  List<CmdAction> _actions(String q, MathResult? math) {
    final actions = ref.read(appActionsProvider);
    final now = ref.read(clockProvider).now();
    final today = ymd(now);
    final hour = ref.read(prefsProvider).value?.hour ?? '24h';
    final raw = q.trim();
    final low = raw.toLowerCase();
    final out = <CmdAction>[];
    if (raw.isEmpty) {
      out.addAll(<CmdAction>[
        CmdAction(
          key: 'q0',
          section: 'Create',
          icon: 'mic',
          title: 'Voice capture',
          sub: 'Speak a task, event, reminder, alarm or log',
          run: () {
            _close();
            ref.read(navProvider.notifier).openSheet(const SheetRoute(kind: SheetKind.voice));
          },
        ),
        CmdAction(key: 'q1', icon: 'cal', title: 'New event', sub: 'Date, time and repeat', run: () {
          _close();
          actions.compose(type: ItemType.event);
        }),
        CmdAction(key: 'q2', icon: 'tasks', title: 'New task', sub: 'With priority and steps', run: () {
          _close();
          actions.compose(type: ItemType.task);
        }),
        CmdAction(key: 'q3', icon: 'track', title: 'New log', sub: 'Track days since anything', run: () {
          _close();
          actions.newLog();
        }),
        CmdAction(key: 'q4', icon: 'hourglass', title: 'New countdown', sub: 'Days until something big', run: () {
          _close();
          actions.newCountdown();
        }),
        CmdAction(key: 'q5', section: 'Go to', icon: 'settings', title: 'Settings and themes', sub: 'Make it look like a different app', run: () {
          _close();
          actions.openSettings();
        }),
        CmdAction(key: 'q6', icon: 'note', title: 'New page or note', sub: 'Rich minimal Notion-style canvas', run: () {
          _close();
          actions.openPageTemplates();
        }),
      ]);
      return out;
    }
    final pm = RegExp(r'^(?:page|note)\s*(.*)$', caseSensitive: false).firstMatch(raw);
    if (pm != null) {
      final pageTitle = (pm[1] ?? '').trim();
      out.add(CmdAction(
        key: 'create-page-$pageTitle',
        section: 'Pages',
        icon: 'note',
        title: pageTitle.isEmpty ? 'Create a new page' : 'Create page “$pageTitle”',
        sub: pageTitle.isEmpty ? 'Pick blank or from templates' : 'Opens rich Notion-style editor',
        run: () {
          _close();
          if (pageTitle.isEmpty) {
            actions.openPageTemplates();
          } else {
            final tpl = pageTitle.toLowerCase().contains('journal') ? kPageTemplates[1] : kPageTemplates.first;
            actions.createPageFromTemplate(tpl, customTitle: pageTitle);
          }
        },
      ));
    }
    final lm = RegExp(r'^log\s*(.*)$', caseSensitive: false).firstMatch(raw);
    if (lm != null) {
      final needle = lm[1] ?? '';
      final logs = ref
          .read(logsWithStatsProvider)
          .where((l) => needle.isEmpty || l.def.name.toLowerCase().contains(needle.toLowerCase()))
          .take(4);
      for (final l in logs) {
        out.add(CmdAction(
          key: 'log${l.def.id}',
          section: 'Log it',
          icon: l.def.icon,
          title: 'Log ${l.def.name.toLowerCase()} now',
          sub: 'Last ${l.stats.since} ${l.stats.since == 1 ? 'day' : 'days'} ago',
          run: () {
            _close();
            actions.logNow(l.def.id);
          },
        ));
      }
    }
    final fm = RegExp(r'^(?:focus|pomodoro|deep work)(?:\s+(\d+)\s*m(?:in)?)?(?:\s+(?:on\s+)?(.+))?$', caseSensitive: false).firstMatch(raw);
    if (fm != null) {
      final mins = int.tryParse(fm[1] ?? '') ?? (ref.read(prefsProvider).value?.focusDefaultMinutes ?? 25);
      final title = (fm[2] ?? '').trim();
      out.add(CmdAction(
        key: 'focus-cmd',
        section: 'Focus',
        icon: 'clock',
        title: title.isEmpty ? 'Start ${mins}m focus session' : 'Focus ${mins}m on "$title"',
        sub: 'Live timer & timeline block',
        run: () {
          _close();
          ref.read(focusControllerProvider.notifier).start(
                title: title.isEmpty ? 'Deep focus' : title[0].toUpperCase() + title.substring(1),
                minutes: mins.clamp(5, 180),
              );
          actions.openFocus(title: title.isEmpty ? 'Deep focus' : title, minutes: mins.clamp(5, 180));
        },
      ));
    }
    final rm = RegExp(r'^(?:apply|routine)\s*(.*)$', caseSensitive: false).firstMatch(raw);
    if (rm != null) {
      final needle = (rm[1] ?? '').trim().toLowerCase();
      final allRoutines = <Routine>[...routinesOrEmpty(ref.read(routinesProvider)), ...kStarterRoutines];
      for (final r in allRoutines.where((r) => needle.isEmpty || r.title.toLowerCase().contains(needle)).take(4)) {
        out.add(CmdAction(
          key: 'routine-${r.id}',
          section: 'Routines',
          icon: r.icon,
          title: 'Apply "${r.title}"',
          sub: '${r.steps.length} ${r.kind == RoutineKind.daypack ? 'blocks' : 'steps'} · Today',
          run: () {
            _close();
            actions.applyRoutine(r, date: today);
          },
        ));
      }
    }
    if ('briefing'.contains(low) || 'morning'.contains(low)) {
      out.add(CmdAction(
        key: 'nav-briefing',
        section: 'Rituals',
        icon: 'spark',
        title: 'Open Morning briefing',
        sub: 'Today’s schedule, birthdays & due logs',
        run: () {
          _close();
          actions.openBriefing();
        },
      ));
    }
    if ('rollover'.contains(low) || 'evening'.contains(low)) {
      out.add(CmdAction(
        key: 'nav-rollover',
        section: 'Rituals',
        icon: 'clock',
        title: 'Open Evening rollover',
        sub: 'Wrap up or move remaining tasks',
        run: () {
          _close();
          actions.openRollover();
        },
      ));
    }
    if ('insights'.contains(low) || 'rhythm'.contains(low) || 'stats'.contains(low)) {
      out.add(CmdAction(
        key: 'nav-insights',
        section: 'Insights',
        icon: 'track',
        title: 'Open Life rhythm insights',
        sub: 'Streaks, focus hours & spend analytics',
        run: () {
          _close();
          actions.openInsights();
        },
      ));
    }
    final p = parseNL(raw, now);
    // Power-user shortcuts: theme switching & quick navigation.
    final tm = RegExp(r'^theme\s+([a-z]*)$', caseSensitive: false).firstMatch(raw);
    if (tm != null) {
      final needle = (tm[1] ?? '').toLowerCase();
      for (final id in kThemeIds) {
        if (needle.isEmpty || id.startsWith(needle)) {
          final tk = themeById(id);
          out.add(CmdAction(
            key: 'theme-$id',
            section: 'Theme',
            icon: 'spark',
            title: 'Switch to ${tk.name}',
            sub: 'Change app appearance',
            run: () {
              _close();
              actions.buzz(Haptics.tapSmall);
              actions.setTheme(id);
            },
          ));
        }
      }
    }
    const navShortcuts = <String, ({String title, String icon, Tab? tab, bool settings})>{
      'home': (title: 'Go to Home', icon: 'home', tab: Tab.home, settings: false),
      'calendar': (title: 'Go to Calendar', icon: 'cal', tab: Tab.cal, settings: false),
      'tasks': (title: 'Go to Tasks', icon: 'tasks', tab: Tab.tasks, settings: false),
      'track': (title: 'Go to Track', icon: 'track', tab: Tab.track, settings: false),
      'pages': (title: 'Go to Pages', icon: 'note', tab: Tab.pages, settings: false),
      'notes': (title: 'Go to Pages', icon: 'note', tab: Tab.pages, settings: false),
      'settings': (title: 'Open Settings and themes', icon: 'settings', tab: null, settings: true),
    };
    for (final e in navShortcuts.entries) {
      if (low == e.key || low == 'go ${e.key}' || low == 'open ${e.key}') {
        out.add(CmdAction(
          key: 'nav-${e.key}',
          section: 'Go to',
          icon: e.value.icon,
          title: e.value.title,
          run: () {
            _close();
            if (e.value.settings) {
              actions.openSettings();
            } else if (e.value.tab != null) {
              actions.goTab(e.value.tab!);
            }
          },
        ));
      }
    }
    if (lm == null && math == null && tm == null) {
      if (p.pure) {
        out.add(CmdAction(
          key: 'jump',
          section: 'Jump',
          icon: 'cal',
          title: 'Go to ${longDate(p.date!)}',
          sub: 'Open in calendar',
          run: () {
            _close();
            ref.read(navProvider.notifier)
              ..setSelected(p.date!)
              ..setCal(pd(p.date!).year, pd(p.date!).month)
              ..setCalView(CalView.month)
              ..go(Tab.cal, force: true);
          },
        ));
      } else if (p.valid) {
        out.add(CmdAction(
          key: 'create:${p.type?.name}:${p.title}',
          section: 'Create',
          icon: kTypeIcons[p.type] ?? 'hourglass',
          title: p.title,
          chips: _chips(p, hour, today),
          run: () => commandCommit(ref, p, today),
        ));
      } else {
        out.add(CmdAction(
          key: 'hint',
          section: 'Create',
          icon: 'spark',
          title: 'Add a title',
          sub: 'For example: “Dentist fri 4pm”',
        ));
      }
    }
    final found = <CmdAction>[];
    for (final i in itemsOrEmpty(ref.watch(itemsProvider)).where((i) => i.title.toLowerCase().contains(low)).take(5)) {
      final d = actions.nextDate(i);
      found.add(CmdAction(
        key: 'it${i.id}',
        icon: kTypeIcons[i.type] ?? 'cal',
        title: i.title,
        sub: '${kTypeLabels[i.type]} · ${d != null ? dayLabel(d, today: today) : 'Anytime'}${i.start != null ? ' · ${fmtT(i.start, hour: hour)}' : ''}',
        run: () {
          _close();
          actions.openItem(i.id, date: d ?? today);
        },
      ));
    }
    if (lm == null) {
      for (final l in ref.read(logsWithStatsProvider).where((l) => l.def.name.toLowerCase().contains(low))) {
        found.add(CmdAction(key: 'lg${l.def.id}', icon: l.def.icon, title: l.def.name, sub: 'Days since log', run: () {
          _close();
          actions.openLog(l.def.id);
        }));
      }
    }
    for (final c in countdownsOrEmpty(ref.watch(countdownsProvider)).where((c) => c.title.toLowerCase().contains(low))) {
      found.add(CmdAction(
        key: 'cd${c.id}',
        icon: 'hourglass',
        title: c.title,
        sub: 'Countdown · ${diffD(today, c.date)} days',
        run: () {
          _close();
          actions.openCountdown(c.id);
        },
      ));
    }
    for (final pg in pagesOrEmpty(ref.watch(pagesProvider)).where(
      (pg) =>
          pg.title.toLowerCase().contains(low) ||
          pg.tags.any((t) => t.toLowerCase().contains(low)) ||
          pg.blocks.any((b) => b.text.toLowerCase().contains(low)),
    )) {
      found.add(CmdAction(
        key: 'pg${pg.id}',
        icon: 'note',
        title: pg.title.isEmpty ? 'Untitled page' : '${pg.emoji} ${pg.title}',
        sub: 'Page · ${pg.style.label} · ${pg.plainSnippet}',
        run: () {
          _close();
          actions.openPageEditor(pg.id);
        },
      ));
    }
    for (var i = 0; i < found.length && i < 6; i++) {
      final f = found[i];
      out.add(CmdAction(
        key: f.key,
        section: i == 0 ? 'Matches' : null,
        icon: f.icon,
        title: f.title,
        sub: f.sub,
        chips: f.chips,
        run: f.run,
      ));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final q = ctl.text;
    final now = ref.watch(clockProvider).now();
    final hour = ref.watch(prefsProvider).value?.hour ?? '24h';
    final math = q.trim().isEmpty ? null : tryMath(q.trim(), now, hour: hour);
    final acts = _actions(q, math);
    sel = sel.clamp(0, acts.isEmpty ? 0 : acts.length - 1);
    final reduce = ref.watch(reduceMotionProvider) || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);

    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final size = MediaQuery.sizeOf(context);
    final screen = size.height;
    final isWideWeb = kIsWeb && size.width >= 760;
    final top = isWideWeb ? 64.0 : MediaQuery.paddingOf(context).top + 10;
    // Leave room for the keyboard and never exceed the screen.
    final maxHeight = (screen - top - keyboard - 16).clamp(220.0, screen).toDouble();

    return Stack(
      children: <Widget>[
        Positioned.fill(child: GestureDetector(onTap: _close, child: ColoredBox(color: t.backdrop))),
        Positioned(
          left: 12,
          right: 12,
          top: top,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isWideWeb ? 620 : double.infinity,
                maxHeight: maxHeight,
              ),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: 1),
              duration: reduce ? Duration.zero : const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              builder: (context, v, child) => Transform.translate(
                offset: Offset(0, -18 * (1 - v)),
                child: Transform.scale(scale: .96 + .04 * v, child: Opacity(opacity: v.clamp(0, 1), child: child)),
              ),
              // Disabling selection in the panel also stops Android's floating
              // copy/paste toolbar from appearing over it.
              child: SelectionContainer.disabled(
                child: Container(
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(t.rLg),
                    border: t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null,
                    boxShadow: const <BoxShadow>[
                      BoxShadow(color: Color.fromRGBO(0, 0, 0, .45), offset: Offset(0, 24), blurRadius: 60, spreadRadius: -16),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      _inputRow(t, acts),
                      Flexible(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(8),
                          child: CmdResults(
                            math: math,
                            acts: acts,
                            sel: sel,
                            onPick: (i) => setState(() => sel = i),
                            onRun: (a) => a.run?.call(),
                            onMathTap: (m) {
                              if (m.date != null) {
                                _close();
                                ref.read(navProvider.notifier)
                                  ..setSelected(m.date!)
                                  ..setCal(pd(m.date!).year, pd(m.date!).month)
                                  ..setCalView(CalView.month)
                                  ..go(Tab.cal, force: true);
                              } else {
                                Clipboard.setData(ClipboardData(text: m.big));
                                ref.read(appActionsProvider).toast('Copied ${m.big}');
                              }
                            },
                            query: q,
                            onExample: (ex) {
                              ctl.value = TextEditingValue(
                                text: ex,
                                selection: TextSelection.collapsed(offset: ex.length),
                              );
                              setState(() => sel = 0);
                              focus.requestFocus();
                            },
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(border: Border(top: BorderSide(color: t.hair))),
                        child: Row(
                          children: <Widget>[
                            const CmdKey('↵'),
                            Text('select', style: context.tx.cfoot),
                            const SizedBox(width: 14),
                            const CmdKey('↑↓'),
                            Text('move', style: context.tx.cfoot),
                            const SizedBox(width: 14),
                            const CmdKey('esc'),
                            Text('close', style: context.tx.cfoot),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        ),
      ],
    );
  }

  Widget _inputRow(CalyxTokens t, List<CmdAction> acts) {
    final textStyle = context.tx.cmdInput.copyWith(color: t.text, height: 1.25);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: t.hair))),
      child: Row(
        children: <Widget>[
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => focus.requestFocus(),
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: t.surface2,
                  borderRadius: BorderRadius.circular(t.rMd),
                  border: Border.all(
                    color: focus.hasFocus ? t.accent.withValues(alpha: 0.55) : t.hair,
                    width: 1.2,
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    CalyxIcon('spark', size: 19, color: t.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Stack(
                        alignment: Alignment.centerLeft,
                        children: <Widget>[
                          if (ctl.text.isEmpty)
                            IgnorePointer(
                              child: Text(
                                'Ask or create anything...',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textStyle.copyWith(color: t.muted),
                              ),
                            ),
                          EditableText(
                            controller: ctl,
                            focusNode: focus,
                            style: textStyle,
                            cursorColor: t.accent,
                            cursorWidth: 2,
                            cursorRadius: const Radius.circular(1),
                            backgroundCursorColor: t.muted,
                            selectionColor: t.accentSoft,
                            maxLines: 1,
                            keyboardType: TextInputType.text,
                            textInputAction: TextInputAction.go,
                            textCapitalization: TextCapitalization.sentences,
                            onChanged: (_) => setState(() => sel = 0),
                            onSubmitted: (_) {
                              if (acts.isNotEmpty) acts[sel].run?.call();
                            },
                          ),
                        ],
                      ),
                    ),
                    if (ctl.text.isNotEmpty) ...<Widget>[
                      const SizedBox(width: 6),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          ctl.clear();
                          setState(() => sel = 0);
                          focus.requestFocus();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                          child: Text('Clear', style: context.tx.body(12.5, weight: FontWeight.w600, color: t.muted)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              _close();
              ref.read(navProvider.notifier).openSheet(const SheetRoute(kind: SheetKind.voice));
            },
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: t.accentSoft, shape: BoxShape.circle),
              child: Center(child: CalyxIcon('mic', size: 18, color: t.accent)),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _close,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: t.surface2, shape: BoxShape.circle),
              child: Center(child: CalyxIcon('x', size: 16, color: t.muted)),
            ),
          ),
        ],
      ),
    );
  }
}

class CmdKey extends StatelessWidget {
  const CmdKey(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: t.surface2, borderRadius: BorderRadius.circular(5)),
      child: Text(label, style: context.tx.num(10.5, weight: FontWeight.w700, color: t.muted)),
    );
  }
}

class CmdResults extends StatelessWidget {
  const CmdResults({
    super.key,
    required this.math,
    required this.acts,
    required this.sel,
    required this.onPick,
    required this.onRun,
    required this.onMathTap,
    required this.query,
    required this.onExample,
  });

  final MathResult? math;
  final List<CmdAction> acts;
  final int sel;
  final ValueChanged<int> onPick;
  final ValueChanged<CmdAction> onRun;
  final ValueChanged<MathResult> onMathTap;
  final String query;
  final ValueChanged<String> onExample;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final children = <Widget>[];
    if (math != null) {
      children.add(
        Press(
          onTap: () => onMathTap(math!),
          child: Container(
            margin: const EdgeInsets.fromLTRB(2, 4, 2, 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: t.accentSoft, borderRadius: BorderRadius.circular(t.rMd)),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(math!.big, style: context.tx.mathBig),
                      Text(math!.small, style: context.tx.mathSmall),
                    ],
                  ),
                ),
                Text(
                  math!.date != null ? 'Open' : 'Copy',
                  style: context.tx.body(12, weight: FontWeight.w700, color: t.accent),
                ),
              ],
            ),
          ),
        ),
      );
    }
    String? last;
    for (var i = 0; i < acts.length; i++) {
      final a = acts[i];
      if (a.section != null && a.section != last) {
        children.add(Padding(padding: const EdgeInsets.fromLTRB(10, 10, 10, 6), child: Text(a.section!, style: context.tx.csec)));
        last = a.section;
      }
      children.add(CmdRow(action: a, selected: i == sel, onTap: () {
        onPick(i);
        onRun(a);
      }));
    }
    if (query.trim().isEmpty) {
      children.add(Padding(padding: const EdgeInsets.fromLTRB(10, 10, 10, 6), child: Text('Try typing', style: context.tx.csec)));
      children.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 2, 10, 10),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final ex in kExamples)
                Press(
                  onTap: () => onExample(ex),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(color: t.surface2, borderRadius: BorderRadius.circular(t.rPill)),
                    child: Text(ex, style: context.tx.ex.copyWith(color: t.text)),
                  ),
                ),
            ],
          ),
        ),
      );
    } else if (acts.isEmpty && math == null) {
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Text(
            'No matches. Keep typing a date or time to create something.',
            style: context.tx.empty,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }
}

class CmdRow extends StatelessWidget {
  const CmdRow({super.key, required this.action, required this.selected, required this.onTap});
  final CmdAction action;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        decoration: BoxDecoration(color: selected ? t.accentSoft : null, borderRadius: BorderRadius.circular(t.rMd)),
        child: Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: selected ? t.accent : t.surface2,
                borderRadius: BorderRadius.circular(t.rSm),
              ),
              child: Center(child: CalyxIcon(action.icon, size: 18, color: selected ? t.onAccent : t.accent)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(action.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tx.crowTitle.copyWith(color: t.text)),
                  if (action.sub != null) Text(action.sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tx.crowSub),
                  if (action.chips != null && action.chips!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          for (var i = 0; i < action.chips!.length; i++)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                              decoration: BoxDecoration(
                                color: i == 0 ? t.accent : t.surface2,
                                borderRadius: BorderRadius.circular(t.rPill),
                              ),
                              child: Text(action.chips![i], style: context.tx.cch.copyWith(color: i == 0 ? t.onAccent : t.text)),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            if (selected && action.key != 'hint')
              Container(
                margin: const EdgeInsets.only(left: 8),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(color: t.surface2, borderRadius: BorderRadius.circular(6)),
                child: Text('↵', style: context.tx.num(11, weight: FontWeight.w700, color: t.muted)),
              ),
          ],
        ),
      ),
    );
  }
}
