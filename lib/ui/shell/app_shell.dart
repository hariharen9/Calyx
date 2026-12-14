import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'shell_exports.dart';
import 'package:calyx/ui/screens/insights/insights_page.dart';
import 'package:calyx/ui/screens/pages/page_editor.dart';
import 'package:calyx/ui/screens/pages/pages_screen.dart';
import 'package:calyx/data/notifications/alarm_service.dart';
import 'package:calyx/data/notifications/background_handlers.dart';
import 'package:calyx/data/widgets/home_widget_sync.dart';
import 'package:calyx/state/account_providers.dart';
import 'package:calyx/state/focus_controller.dart';
import 'package:calyx/state/scheduler_providers.dart';
import 'focus_pill.dart';
import 'web_sidebar.dart';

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
  String? _lastWidgetHash;
  Timer? _widgetSyncTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HomeWidgetBridge.channel.setMethodCallHandler((call) async {
      if (!mounted) return;
      if (call.method == 'onWidgetAction') {
        final raw = call.arguments;
        if (raw is Map) {
          _handleWidgetAction(
            raw['action']?.toString(),
            id: raw['id']?.toString(),
            date: raw['date']?.toString(),
          );
        }
      } else if (call.method == 'onWidgetToggle') {
        final id = call.arguments?.toString();
        if (id != null && id.isNotEmpty) {
          await ref.read(appActionsProvider).toggleTask(id, showToast: false);
        }
      }
    });
    if (!kIsWeb) {
      final notif = ref.read(notificationServiceProvider);
      notif.onTap = _handleNotificationTap;
      notif.onAction = _handleNotificationAction;
      unawaited(ref.read(floatingOverlayProvider).attachActionHandler(_handleOverlayAction));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncFromWidgets());
  }

  Future<void> _syncFromWidgets() async {
    if (!mounted) return;
    if (!kIsWeb) {
      final launchPayload = ref.read(notificationServiceProvider).takeLaunchPayload();
      if (launchPayload != null) {
        _handleNotificationTap(launchPayload);
      }
    }
    if (!kIsWeb) {
      await ref.read(floatingOverlayProvider).drainPendingActions(_handleOverlayAction);
    }
    final toggles = await HomeWidgetBridge.consumePendingToggles();
    if (toggles.isNotEmpty && mounted) {
      final actions = ref.read(appActionsProvider);
      for (final id in toggles) {
        await actions.toggleTask(id, showToast: false);
      }
    }
    final launch = await HomeWidgetBridge.consumeLaunchAction();
    if (launch != null && mounted) {
      _handleWidgetAction(launch['action'], id: launch['id'], date: launch['date']);
    }
  }

  void _handleNotificationTap(String payload) {
    if (!mounted) return;
    final info = AlertPayload.decode(payload);
    if (info == null) return;
    final actions = ref.read(appActionsProvider);
    switch (info.kind) {
      case 'briefing':
        actions.openBriefing();
      case 'rollover':
        actions.openRollover();
      case 'focus':
        actions.openFocus();
      default:
        actions.openItem(info.itemId, date: info.date);
    }
  }

  Future<void> _handleNotificationAction(String actionId, String? payload) async {
    if (!mounted) return;
    final focusCtl = ref.read(focusControllerProvider.notifier);
    switch (actionId) {
      case 'focus_pause':
        await focusCtl.pause();
      case 'focus_resume':
        await focusCtl.resume();
      case 'focus_finish':
        await focusCtl.complete();
      case 'snooze':
        if (payload != null) await snoozeFromPayload(payload);
      case 'done':
        if (payload != null) {
          final info = AlertPayload.decode(payload);
          if (info != null) {
            await ref.read(appActionsProvider).setItemDone(info.itemId, true);
          }
        }
    }
  }

  final Map<String, Item> _overlayUndoCache = <String, Item>{};

  Future<void> _handleOverlayAction(
    String action,
    String itemId,
    String date,
    String kind,
    int minutes,
  ) async {
    if (!mounted || itemId.isEmpty) return;
    final actions = ref.read(appActionsProvider);
    final existing = actions.item(itemId);
    switch (action) {
      case 'done':
        if (existing != null && !existing.done) {
          _overlayUndoCache[itemId] = existing;
          await actions.toggleTask(itemId, showToast: false);
        }
      case 'undo':
        final prev = _overlayUndoCache.remove(itemId);
        if (prev != null) {
          await actions.saveItem(prev);
        } else if (existing != null && existing.done) {
          await actions.setItemDone(itemId, false);
        }
      case 'tomorrow':
        if (existing != null) {
          final tomorrow = addKey(ymd(ref.read(clockProvider).now()), 1);
          await actions.saveItem(existing.copyWith(date: tomorrow), message: 'Moved to tomorrow');
        }
    }
  }

  void _handleWidgetAction(String? action, {String? id, String? date}) {
    if (action == null || !mounted) return;
    final actions = ref.read(appActionsProvider);
    final navCtl = ref.read(navProvider.notifier);
    switch (action) {
      case 'open_command':
        navCtl.setCommand(true);
      case 'open_compose_task':
        actions.compose(type: ItemType.task, date: date);
      case 'open_compose_event':
        actions.compose(type: ItemType.event, date: date);
      case 'open_tab_tasks':
        navCtl.go(Tab.tasks, force: true);
      case 'open_tab_cal':
        navCtl
          ..setCalView(CalView.month)
          ..go(Tab.cal, force: true);
      case 'open_tab_agenda':
        navCtl
          ..setCalView(CalView.agenda)
          ..go(Tab.cal, force: true);
      case 'open_tab_until':
        actions.goTab(Tab.track, sub: TrackTab.until);
      case 'open_item':
        if (id != null && id.isNotEmpty) actions.openItem(id, date: date);
      case 'open_voice':
        navCtl.openSheet(const SheetRoute(kind: SheetKind.voice, payload: 'quick'));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    ref.read(focusControllerProvider.notifier).resyncNow();
    ref.read(deviceCalendarRefreshProvider.notifier).bump();
    _syncFromWidgets();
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
    _widgetSyncTimer?.cancel();
    HomeWidgetBridge.channel.setMethodCallHandler(null);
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
    final calItems = ref.watch(calendarItemsProvider);
    final countdowns = ref.watch(allCountdownsProvider);
    final today = ref.watch(todayProvider);
    if (!_scheduledOnce && items.value != null) {
      _scheduledOnce = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(schedulerProvider.notifier).rebuildNow());
    }
    if (items.value != null) {
      final snap = buildWidgetSnapshot(
        tokens: t,
        today: today,
        hour: prefs?.hour ?? '24h',
        weekStart: prefs?.week ?? 1,
        items: calItems,
        countdowns: countdowns,
        now: ref.read(clockProvider).now(),
      );
      final encoded = jsonEncode(snap);
      if (encoded != _lastWidgetHash) {
        _lastWidgetHash = encoded;
        _widgetSyncTimer?.cancel();
        _widgetSyncTimer = Timer(const Duration(milliseconds: 120), () {
          if (mounted) HomeWidgetBridge.syncSnapshot(snap);
        });
      }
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
    final isWideWeb = kIsWeb && MediaQuery.sizeOf(context).width >= 760;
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
        case Tab.pages:
          return PagesScreen(navSeq: nav.tabNavSeq);
      }
    }

    Widget pageBody(PageRouteState p) => switch (p.kind) {
          PageKind.settings => const SettingsPage(),
          PageKind.log => LogPage(logId: p.logId ?? ''),
          PageKind.insights => const InsightsPage(),
          PageKind.page => PageEditor(pageId: p.logId ?? ''),
        };

    final Widget baseContent;
    if (isWideWeb) {
      baseContent = Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          WebSidebar(
            activeTab: nav.tab,
            activePage: page?.kind,
            onSelectTab: (t) {
              navCtl.go(t);
              if (view.hasClients) view.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
            },
            onOpenPage: navCtl.openPage,
            onClosePage: navCtl.closePage,
            onNew: () => nav.tab == Tab.pages
                ? actions.openPageTemplates()
                : actions.compose(type: tasksTab ? ItemType.task : null),
            onCommand: () => navCtl.setCommand(true),
          ),
          Expanded(
            child: Stack(
              children: <Widget>[
                if (page != null)
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 960),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
                          child: pageBody(page),
                        ),
                      ),
                    ),
                  )
                else
                  Positioned.fill(
                    child: SingleChildScrollView(
                      controller: view,
                      padding: EdgeInsets.fromLTRB(32, 20, 32, tasksTab ? 104 : 40),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 960),
                          child: screen(),
                        ),
                      ),
                    ),
                  ),
                if (tasksTab && page == null)
                  Positioned(
                    left: 32,
                    right: 32,
                    bottom: 20,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 960),
                        child: QuickAddBar(
                          controller: quick,
                          focusNode: quickFocus,
                          visible: true,
                          onAdd: (raw) {
                            if (raw.trim().isEmpty) return;
                            actions.quickAdd(raw);
                          },
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    } else {
      baseContent = SafeArea(
        bottom: false,
        child: Stack(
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
            Positioned(
              left: 16,
              bottom: (tasksTab ? (quickRaisedByKb ? kb + 72 : 154) : 92) + (quickRaisedByKb ? 0 : bottom),
              child: const FocusPill(),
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
                onFab: () => nav.tab == Tab.pages
                    ? actions.openPageTemplates()
                    : actions.compose(type: tasksTab ? ItemType.task : null),
                onHaptic: () => actions.buzz(Haptics.tapTab),
              ),
            ),
          ],
        ),
      );
    }

    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: Container(
            color: t.bg,
            child: baseContent,
          ),
        ),
        if (page != null && !isWideWeb)
          Positioned.fill(
            child: PageLayer(
              key: ValueKey<int>(page.countKey),
              child: SafeArea(child: pageBody(page)),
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
