import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'shell_exports.dart';
import 'package:calyx/state/account_providers.dart';
import 'package:calyx/state/scheduler_providers.dart';

/// Tabs, overlays, dock host and the Android back stack (PLAN.md 3.A).
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => AppShellState();
}

class AppShellState extends ConsumerState<AppShell> with WidgetsBindingObserver {
  final ScrollController view = ScrollController();
  final TextEditingController quick = TextEditingController();
  final FocusNode quickFocus = FocusNode();
  PageKind? _lastPage;
  bool _scheduledOnce = false;
  String? _zone;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Rebuild on resume and whenever the device time zone changed (PLAN.md 6.5).
    final scheduler = ref.read(schedulerProvider);
    scheduler.currentZone().then((zone) {
      if (zone != _zone) {
        _zone = zone;
        ref.read(schedulerProvider.notifier).rebuildNow();
      }
    });
    ref.read(schedulerProvider.notifier).rebuildNow();
    // Sync on resume, debounced 30 s (PLAN.md 6.8.5).
    ref.read(accountProvider.notifier).requestResumeSync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    view.dispose();
    quick.dispose();
    quickFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final nav = ref.watch(navProvider);
    final prefs = ref.watch(prefsProvider).value;
    final actions = ref.read(appActionsProvider);
    final navCtl = ref.read(navProvider.notifier);
    final page = nav.page;
    // Once the database stream has emitted, plan and schedule every alert.
    final items = ref.watch(itemsProvider);
    if (!_scheduledOnce && items.value != null) {
      _scheduledOnce = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(schedulerProvider.notifier).rebuildNow());
    }
    if (page != null && _lastPage != page.kind) {
      _lastPage = page.kind;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (view.hasClients) view.jumpTo(0);
      });
    }
    if (page == null) _lastPage = null;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final kb = MediaQuery.viewInsetsOf(context).bottom;
    final tasksTab = nav.tab == Tab.tasks;
    final quickRaisedByKb = kb > 0 && tasksTab && page == null && nav.sheet == null && !nav.commandOpen;
    final quickBottom = quickRaisedByKb ? kb + 10 : 92 + bottom;
    final reduce = ref.watch(reduceMotionProvider) || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    Widget screen() {
      switch (nav.tab) {
        case Tab.home:
          return HomeScreen(navSeq: nav.tabNavSeq);
        case Tab.cal:
          return CalendarScreen(navSeq: nav.tabNavSeq);
        case Tab.tasks:
          return TasksScreen(navSeq: nav.tabNavSeq);
        case Tab.track:
          return TrackScreen(navSeq: nav.tabNavSeq);
      }
    }

    final main = Stack(
      children: <Widget>[
        Positioned.fill(
          child: SingleChildScrollView(
            controller: view,
            padding: EdgeInsets.fromLTRB(16, 4, 16, 150 + math.max(bottom, kb)),
            child: screen(),
          ),
        ),
        AnimatedPositioned(
          duration: reduce ? Duration.zero : const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          left: 12,
          right: 12,
          bottom: quickBottom,
          child: QuickAddBar(
            controller: quick,
            focusNode: quickFocus,
            visible: tasksTab,
            onAdd: (raw) {
              if (raw.trim().isEmpty) return;
              actions.quickAdd(raw);
            },
          ),
        ),
        AnimatedPositioned(
          duration: reduce ? Duration.zero : const Duration(milliseconds: 350),
          curve: Motion.spring,
          right: 21,
          bottom: (tasksTab ? (quickRaisedByKb ? kb + 72 : 154) : 90) + (quickRaisedByKb ? 0 : bottom),
          child: CommandFab(
            onTap: () => navCtl.setCommand(true),
            onHaptic: () => actions.buzz(Haptics.tapTab),
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          bottom: 14 + bottom,
          child: Dock(
            tab: nav.tab,
            onTab: (t) {
              navCtl.go(t);
              if (view.hasClients) view.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
            },
            onFab: () => actions.compose(type: tasksTab ? ItemType.task : null),
            onHaptic: () => actions.buzz(Haptics.tapTab),
          ),
        ),
      ],
    );

    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: Container(
            color: t.bg,
            child: SafeArea(bottom: false, child: main),
          ),
        ),
        if (page != null)
          Positioned.fill(
            child: PageLayer(
              key: ValueKey<int>(page.countKey),
              child: SafeArea(
                child: page.kind == PageKind.settings ? const SettingsPage() : LogPage(logId: page.logId ?? ''),
              ),
            ),
          ),
        if (nav.commandOpen) const Positioned.fill(child: CommandBar(key: ValueKey<String>('cmd'))),
        if (nav.sheet != null && page == null) Positioned.fill(child: SheetHost(route: nav.sheet)),
        if (nav.sheet != null && page != null) Positioned.fill(child: SheetHost(route: nav.sheet)),
        ToastHost(
          raised: page == null && tasksTab,
          bottom: (page != null ? 24 : 96) + math.max(bottom, kb),
        ),
        if (prefs != null && !prefs.seen)
          Positioned.fill(
            child: WelcomeScreen(
              themeId: prefs.theme,
              onPick: actions.setTheme,
              onStart: () {
                actions.markSeen();
                navCtl.go(Tab.home, force: true);
                ref.read(notificationServiceProvider).ensurePermission();
              },
            ),
          ),
      ],
    );
  }

  /// Back button: closes the command bar, then the sheet, then the page, then
  /// returns to Home from another tab, then exits.
  bool handleBack() {
    final nav = ref.read(navProvider);
    if (nav.commandOpen) {
      ref.read(navProvider.notifier).setCommand(false);
      return true;
    }
    if (nav.sheet != null) {
      ref.read(navProvider.notifier).closeSheet();
      return true;
    }
    if (nav.page != null) {
      ref.read(navProvider.notifier).closePage();
      return true;
    }
    if (nav.tab != Tab.home) {
      ref.read(navProvider.notifier).go(Tab.home);
      return true;
    }
    return false;
  }
}
