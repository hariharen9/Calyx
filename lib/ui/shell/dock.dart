import 'dart:math' as math;

import 'package:flutter/services.dart' show TextCapitalization, TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/haptics.dart';
import '../../core/icons/calyx_icon.dart';
import '../../core/nlp/parse_nl.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/token_scope.dart';
import '../../core/time/date_utils.dart';
import '../../core/time/formatters.dart';
import '../../state/clock_providers.dart';
import '../../state/nav_state.dart';
import '../../state/providers.dart';

/// `.dock` — five-tab pill with the sliding spring indicator plus the round
/// FAB. Sizes: 70 px tall, 4 px padding, FAB 66 × 66.
class Dock extends StatelessWidget {
  const Dock({
    super.key,
    required this.tab,
    required this.onTab,
    required this.onFab,
    required this.onHaptic,
  });

  final Tab tab;
  final ValueChanged<Tab> onTab;
  final VoidCallback onFab;
  final VoidCallback onHaptic;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final idx = kTabOrder.indexOf(tab);
    return Row(
      children: <Widget>[
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              const pad = 4.0;
              final width = (constraints.maxWidth - pad * 2) / kTabOrder.length;
              final radius = t.tabsThumbRadius ?? (t.rLg - 4);
              return Container(
                height: 70,
                decoration: BoxDecoration(
                  color: t.navBg,
                  borderRadius: BorderRadius.circular(t.rLg),
                  border: t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null,
                  boxShadow: t.shadows,
                ),
                padding: const EdgeInsets.all(pad),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 500),
                      curve: Motion.spring,
                      left: idx * width,
                      top: 0,
                      bottom: 0,
                      width: width,
                      child: Container(
                        decoration: BoxDecoration(
                          color: t.pillBg,
                          borderRadius: BorderRadius.circular(radius),
                        ),
                      ),
                    ),
                    Row(
                      children: <Widget>[
                        for (final tabItem in kTabOrder)
                          Expanded(
                            child: _TabButton(
                              tab: tabItem,
                              active: tabItem == tab,
                              onTap: () {
                                onHaptic();
                                onTab(tabItem);
                              },
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        _Fab(onTap: onFab, onHaptic: onHaptic),
      ],
    );
  }
}

class _TabButton extends StatefulWidget {
  const _TabButton({required this.tab, required this.active, required this.onTap});
  final Tab tab;
  final bool active;
  final VoidCallback onTap;

  @override
  State<_TabButton> createState() => _TabButtonState();
}

class _TabButtonState extends State<_TabButton> {
  bool _down = false;

  String get _icon => <Tab, String>{
        Tab.home: 'home',
        Tab.cal: 'cal',
        Tab.tasks: 'tasks',
        Tab.track: 'track',
        Tab.pages: 'note',
      }[widget.tab]!;

  String get _label => <Tab, String>{
        Tab.home: 'Home',
        Tab.cal: 'Calendar',
        Tab.tasks: 'Tasks',
        Tab.track: 'Track',
        Tab.pages: 'Pages',
      }[widget.tab]!;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final color = widget.active ? t.pillInk : t.muted;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: Semantics(
        label: _label,
        button: true,
        selected: widget.active,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            AnimatedSlide(
              duration: const Duration(milliseconds: 400),
              curve: Motion.spring,
              offset: Offset(0, widget.active ? -1 / 22 : 0),
              child: AnimatedScale(
                duration: const Duration(milliseconds: 400),
                curve: Motion.spring,
                scale: _down ? .88 : (widget.active ? 1.12 : 1),
                child: CalyxIcon(_icon, size: 22, color: color),
              ),
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(_label, maxLines: 1, style: context.tx.tabLabel.copyWith(fontSize: 10.5, color: color)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Fab extends StatefulWidget {
  const _Fab({required this.onTap, required this.onHaptic});
  final VoidCallback onTap;
  final VoidCallback onHaptic;

  @override
  State<_Fab> createState() => _FabState();
}

class _FabState extends State<_Fab> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final radius = t.rFab < 0 ? 33.0 : t.rFab;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: () {
        widget.onHaptic();
        widget.onTap();
      },
      child: Semantics(
        label: 'Create something',
        button: true,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 300),
          curve: Motion.spring,
          scale: _down ? .9 : 1,
          child: Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              color: t.accent,
              borderRadius: BorderRadius.circular(radius),
              border: t.fabRadiusMode
                  ? Border.all(color: const Color(0x00000000))
                  : (t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null),
              boxShadow: t.fabShadow ?? t.shadows,
            ),
            child: Center(
              child: AnimatedRotation(
                duration: const Duration(milliseconds: 450),
                curve: Motion.spring,
                turns: _down ? .25 : 0,
                child: CalyxIcon('plus', size: 30, color: t.onAccent),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Secondary FAB sitting above the `+` FAB to open the Command Bar.
class CommandFab extends StatefulWidget {
  const CommandFab({super.key, required this.onTap, required this.onHaptic});

  final VoidCallback onTap;
  final VoidCallback onHaptic;

  @override
  State<CommandFab> createState() => _CommandFabState();
}

class _CommandFabState extends State<CommandFab> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final radius = t.rFab < 0 ? 24.0 : (t.rFab * 0.78).clamp(8.0, 24.0);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: () {
        widget.onHaptic();
        widget.onTap();
      },
      child: Semantics(
        label: 'Open command bar',
        button: true,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 300),
          curve: Motion.spring,
          scale: _down ? .9 : 1,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(radius),
              border: t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null,
              boxShadow: t.shadows,
            ),
            child: Center(
              child: CalyxIcon('spark', size: 22, color: t.accent),
            ),
          ),
        ),
      ),
    );
  }
}

/// `.qa` — enhanced quick-add bar shown on the Tasks tab, above the dock.
class QuickAddBar extends ConsumerStatefulWidget {
  const QuickAddBar({
    super.key,
    required this.controller,
    required this.onAdd,
    required this.focusNode,
    required this.visible,
  });

  final TextEditingController controller;
  final ValueChanged<String> onAdd;
  final FocusNode focusNode;
  final bool visible;

  @override
  ConsumerState<QuickAddBar> createState() => _QuickAddBarState();
}

class _QuickAddBarState extends ConsumerState<QuickAddBar> {
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
    widget.controller.addListener(_onText);
  }

  @override
  void didUpdateWidget(covariant QuickAddBar old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      old.focusNode.removeListener(_onFocus);
      widget.focusNode.addListener(_onFocus);
    }
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onText);
      widget.controller.addListener(_onText);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    widget.controller.removeListener(_onText);
    super.dispose();
  }

  void _onFocus() {
    if (mounted) setState(() => _focused = widget.focusNode.hasFocus);
  }

  void _onText() {
    if (mounted) setState(() {});
  }

  void _submit() {
    final text = widget.controller.text.trim();
    if (text.isEmpty) return;
    widget.onAdd(text);
    widget.controller.clear();
  }

  void _appendToken(String token) {
    ref.read(hapticsProvider).buzz(Haptics.tapSmall);
    final cur = widget.controller.text.trimRight();
    final next = cur.isEmpty ? '$token ' : '$cur $token ';
    widget.controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    widget.focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final radius = t.cmdPillRadius == 18 ? 18.0 : t.rPill;
    final raw = widget.controller.text.trim();
    final hasText = raw.isNotEmpty;
    final now = ref.watch(clockProvider).now();
    final today = ymd(now);
    final parsed = hasText ? parseQuickTask(raw, now) : null;

    final previewChips = <String>[
      if (parsed != null && parsed.valid) ...<String>[
        parsed.date != null ? dayLabel(parsed.date!, today: today, short: true) : 'Anytime',
        if (parsed.pri != null)
          const <String, String>{'high': 'High', 'med': 'Med', 'low': 'Low'}[parsed.pri]!,
        if (parsed.loc != null && parsed.loc!.isNotEmpty) '@${parsed.loc!}',
        if (parsed.notes != null && parsed.notes!.isNotEmpty) 'Note',
      ],
    ];

    return AnimatedSlide(
      duration: const Duration(milliseconds: 450),
      curve: Motion.spring,
      offset: widget.visible ? Offset.zero : const Offset(0, 24 / 50),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 250),
        opacity: widget.visible ? 1 : 0,
        child: IgnorePointer(
          ignoring: !widget.visible,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (_focused || previewChips.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6, left: 2, right: 2),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        for (final chip in previewChips)
                          Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: t.accentSoft,
                              borderRadius: BorderRadius.circular(t.rPill),
                              border: t.bw > 0 ? Border.all(color: t.accent.withValues(alpha: 0.3), width: t.bw) : null,
                            ),
                            child: Text(
                              chip,
                              style: context.tx.body(11.5, weight: FontWeight.w700, color: t.accent),
                            ),
                          ),
                        if (_focused)
                          for (final tok in const <(String, String)>[
                            ('today', 'Today'),
                            ('tomorrow', 'Tomorrow'),
                            ('!high', '!high'),
                            ('!med', '!med'),
                          ])
                            GestureDetector(
                              onTap: () => _appendToken(tok.$1),
                              child: Container(
                                margin: const EdgeInsets.only(right: 6),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: t.surface,
                                  borderRadius: BorderRadius.circular(t.rPill),
                                  border: Border.all(color: t.line, width: t.bw > 0 ? t.bw : 1),
                                ),
                                child: Text(
                                  tok.$2,
                                  style: context.tx.body(11.5, weight: FontWeight.w600, color: t.text),
                                ),
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(radius),
                  border: Border.all(
                    color: _focused ? t.accent : t.line,
                    width: t.id == 'editorial' ? 2 : (t.bw > 0 ? t.bw : 1),
                  ),
                  boxShadow: _focused
                      ? <BoxShadow>[...t.shadows, BoxShadow(color: t.accentSoft, spreadRadius: 2)]
                      : t.shadows,
                ),
                child: Row(
                  children: <Widget>[
                    CalyxIcon('tasks', size: 18, color: (_focused || hasText) ? t.accent : t.muted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 40,
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          children: <Widget>[
                            if (!hasText)
                              IgnorePointer(
                                child: Text(
                                  kQuickAddPlaceholder,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.tx.body(14.5, weight: FontWeight.w500, color: t.muted),
                                ),
                              ),
                            EditableText(
                              controller: widget.controller,
                              focusNode: widget.focusNode,
                              style: context.tx.body(15, weight: FontWeight.w500, color: t.text),
                              cursorColor: t.accent,
                              cursorWidth: 2,
                              backgroundCursorColor: t.muted,
                              selectionColor: t.accentSoft,
                              textInputAction: TextInputAction.done,
                              textCapitalization: TextCapitalization.sentences,
                              onSubmitted: (_) => _submit(),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (hasText) ...<Widget>[
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          ref.read(hapticsProvider).buzz(Haptics.tapSmall);
                          widget.controller.clear();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                          child: CalyxIcon('x', size: 16, color: t.muted),
                        ),
                      ),
                    ],
                    const SizedBox(width: 4),
                    _QaSend(active: hasText, onTap: _submit),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QaSend extends StatelessWidget {
  const _QaSend({required this.active, required this.onTap});
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final radius = t.cmdPillRadius == 18 ? 13.0 : t.rPill;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: active ? t.accent : t.surface2,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Center(
          child: CalyxIcon('plus', size: 20, color: active ? t.onAccent : t.muted),
        ),
      ),
    );
  }
}

/// `.qa` placeholder text from the mock's `#qain`.
const String kQuickAddPlaceholder = 'Add a task, like “renew passport fri !high”';

/// Rotating plus glyph used by the FAB entrance (kept for animations that
/// need the raw angle).
double fabTurn(bool down) => down ? math.pi / 2 : 0;
