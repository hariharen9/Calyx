import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/item.dart';

enum Tab { home, cal, tasks, track, pages }

const List<Tab> kTabOrder = <Tab>[Tab.home, Tab.cal, Tab.tasks, Tab.track, Tab.pages];

enum CalView { month, week, agenda }

enum TaskTab { today, upcoming, anytime, done }

enum TrackTab { since, until }

enum AgendaFilter { all, events, tasks, reminders }

enum SheetKind {
  composer,
  item,
  countdown,
  backdate,
  logMenu,
  logCreate,
  confirm,
  health,
  signIn,
  countdownCreate,
  focus,
  briefing,
  rollover,
  routines,
  pageTemplates,
  folderEdit,
  voice,
}

/// What a sheet is showing. Composer/edit forms carry their own screen state.
@immutable
class SheetRoute {
  const SheetRoute({
    required this.kind,
    this.id,
    this.date,
    this.presetType,
    this.countKey,
    this.payload,
  });

  final SheetKind kind;
  final String? id;
  final String? date;
  final ItemType? presetType;

  /// Identity used for entrance animations (`Key` uniqueness).
  final int? countKey;
  final Object? payload;

  SheetRoute withKey(int k) => SheetRoute(
        kind: kind,
        id: id,
        date: date,
        presetType: presetType,
        countKey: k,
        payload: payload,
      );
}

enum PageKind { settings, log, insights, page }

@immutable
class PageRouteState {
  const PageRouteState({required this.kind, this.logId, required this.countKey});
  final PageKind kind;
  final String? logId;
  final int countKey;
}

@immutable
class NavState {
  const NavState({
    this.tab = Tab.home,
    this.calView = CalView.month,
    this.taskTab = TaskTab.today,
    this.trackTab = TrackTab.since,
    this.filter = AgendaFilter.all,
    this.calYear,
    this.calMonth,
    this.selected,
    this.taskSelected,
    this.agendaStart,
    this.agendaDays = 30,
    this.sheet,
    this.page,
    this.commandOpen = false,
    this.settingsOpen = false,
    this.showTaskRepeats = false,
    this.counter = 0,
    this.tabNavSeq = 0,
  });

  final Tab tab;
  final CalView calView;
  final TaskTab taskTab;
  final TrackTab trackTab;
  final AgendaFilter filter;
  final int? calYear;
  final int? calMonth;
  final String? selected;
  final String? taskSelected;
  final String? agendaStart;
  final int agendaDays;
  final SheetRoute? sheet;
  final PageRouteState? page;
  final bool commandOpen;
  final bool settingsOpen; // kept for completeness; page handles settings
  final bool showTaskRepeats; // preview future recurring tasks on Calendar
  final int counter; // monotonically increasing sheet/page key source
  final int tabNavSeq; // increments on tab navigation to replay stagger

  NavState copyWith({
    Tab? tab,
    CalView? calView,
    TaskTab? taskTab,
    TrackTab? trackTab,
    AgendaFilter? filter,
    int? calYear,
    int? calMonth,
    String? selected,
    String? taskSelected,
    String? agendaStart,
    int? agendaDays,
    SheetRoute? Function()? sheet,
    PageRouteState? Function()? page,
    bool? commandOpen,
    bool? settingsOpen,
    bool? showTaskRepeats,
    int? counter,
    int? tabNavSeq,
  }) {
    return NavState(
      tab: tab ?? this.tab,
      calView: calView ?? this.calView,
      taskTab: taskTab ?? this.taskTab,
      trackTab: trackTab ?? this.trackTab,
      filter: filter ?? this.filter,
      calYear: calYear ?? this.calYear,
      calMonth: calMonth ?? this.calMonth,
      selected: selected ?? this.selected,
      taskSelected: taskSelected ?? this.taskSelected,
      agendaStart: agendaStart ?? this.agendaStart,
      agendaDays: agendaDays ?? this.agendaDays,
      sheet: sheet != null ? sheet() : this.sheet,
      page: page != null ? page() : this.page,
      commandOpen: commandOpen ?? this.commandOpen,
      settingsOpen: settingsOpen ?? this.settingsOpen,
      showTaskRepeats: showTaskRepeats ?? this.showTaskRepeats,
      counter: counter ?? this.counter,
      tabNavSeq: tabNavSeq ?? this.tabNavSeq,
    );
  }
}

class NavController extends Notifier<NavState> {
  @override
  NavState build() => const NavState();

  int _next() => state.counter + 1;

  void go(Tab t, {bool force = false}) {
    if (t == state.tab && !force) return;
    state = state.copyWith(tab: t, tabNavSeq: state.tabNavSeq + 1);
  }

  void setCalView(CalView v) => state = state.copyWith(calView: v);
  void setTaskTab(TaskTab v) => state = state.copyWith(taskTab: v);
  void setTrackTab(TrackTab v) => state = state.copyWith(trackTab: v);
  void setFilter(AgendaFilter v) => state = state.copyWith(filter: v);
  void setCal(int y, int m) => state = state.copyWith(calYear: y, calMonth: m);
  void setSelected(String k) => state = state.copyWith(selected: k);
  void setTaskSelected(String k) => state = state.copyWith(taskSelected: k);
  void setAgenda(String start, int days) => state = state.copyWith(agendaStart: start, agendaDays: days);

  void openSheet(SheetRoute r) => state = state.copyWith(sheet: () => r.withKey(_next()), counter: _next());
  void closeSheet() => state = state.copyWith(sheet: () => null, counter: _next());

  void openPage(PageKind kind, {String? logId}) => state = state.copyWith(
        page: () => PageRouteState(kind: kind, logId: logId, countKey: _next()),
        counter: _next(),
      );
  void closePage() => state = state.copyWith(page: () => null, counter: _next());

  void setCommand(bool open) => state = state.copyWith(commandOpen: open);
  void toggleShowTaskRepeats() => state = state.copyWith(showTaskRepeats: !state.showTaskRepeats);
}

final navProvider = NotifierProvider<NavController, NavState>(NavController.new);
