import 'dart:math' as math;

import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

import '../../core/icons/calyx_icon.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/token_scope.dart';
import '../../state/nav_state.dart';

/// `.dock` — four-tab pill with the sliding spring indicator plus the round
/// FAB. Sizes: 66 px tall, 6 px padding, FAB 66 × 66.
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
              const pad = 6.0;
              final width = (constraints.maxWidth - pad * 2) / 4;
              final radius = t.tabsThumbRadius ?? (t.rLg - 6);
              return Container(
                height: 66,
                decoration: BoxDecoration(
                  color: t.navBg,
                  borderRadius: BorderRadius.circular(t.rLg),
                  border: t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null,
                  boxShadow: t.shadows,
                ),
                padding: const EdgeInsets.all(pad),
                child: Stack(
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
      }[widget.tab]!;

  String get _label => <Tab, String>{
        Tab.home: 'Home',
        Tab.cal: 'Calendar',
        Tab.tasks: 'Tasks',
        Tab.track: 'Track',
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
            const SizedBox(height: 3),
            Text(_label, style: context.tx.tabLabel.copyWith(color: color)),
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

/// `.qa` — quick-add bar shown on the Tasks tab, above the dock.
class QuickAddBar extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final t = context.t;
    final radius = t.cmdPillRadius == 18 ? 18.0 : t.rPill;
    return AnimatedSlide(
      duration: const Duration(milliseconds: 450),
      curve: Motion.spring,
      offset: visible ? Offset.zero : const Offset(0, 24 / 50),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 250),
        opacity: visible ? 1 : 0,
        child: IgnorePointer(
          ignoring: !visible,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(radius),
              border: t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null,
              boxShadow: t.shadows,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: EditableText(
                      controller: controller,
                      focusNode: focusNode,
                      style: context.tx.body(15, weight: FontWeight.w500, color: t.text),
                      cursorColor: t.accent,
                      cursorWidth: 2,
                      backgroundCursorColor: t.muted,
                      selectionColor: t.accentSoft,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (v) {
                        onAdd(v);
                        controller.clear();
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _QaSend(
                  onTap: () {
                    onAdd(controller.text);
                    controller.clear();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QaSend extends StatelessWidget {
  const _QaSend({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final radius = t.cmdPillRadius == 18 ? 13.0 : t.rPill;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: t.accent, borderRadius: BorderRadius.circular(radius)),
        child: Center(child: CalyxIcon('plus', size: 20, color: t.onAccent)),
      ),
    );
  }
}

/// `.qa` placeholder text from the mock's `#qain`.
const String kQuickAddPlaceholder = 'Add a task, like “renew passport fri !high”';

/// Rotating plus glyph used by the FAB entrance (kept for animations that
/// need the raw angle).
double fabTurn(bool down) => down ? math.pi / 2 : 0;
