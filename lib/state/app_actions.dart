import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../core/haptics.dart';
import '../core/ids.dart';
import '../core/nlp/parse_nl.dart';
import '../core/recurrence/recurrence.dart';
import '../core/time/date_utils.dart';
import '../core/time/formatters.dart';
import '../core/voice/voice_models.dart';
import '../data/models/countdown.dart';
import '../data/models/item.dart';
import '../data/models/log_models.dart';
import '../data/models/note_page.dart';
import '../data/models/prefs.dart';
import '../data/models/routine.dart';
import '../data/repos/backup_service.dart';
import '../data/repos/data_transfer.dart';
import '../data/repos/demo_seeder.dart';
import '../data/repos/repos.dart';
import 'clock_providers.dart';
import 'focus_controller.dart';
import 'nav_state.dart';
import 'account_providers.dart';
import 'providers.dart';
import 'scheduler_providers.dart';
import 'toast_controller.dart';

/// Every user action from the mock's `ACT` table, routed through the
/// repositories so optimistic writes, Undo toasts and navigation stay
/// consistent across screens, sheets and the command bar.
class AppActions {
  AppActions(this.ref);

  final Ref ref;

  String get today => ymd(ref.read(clockProvider).now());
  List<Item> get items => itemsOrEmpty(ref.read(itemsProvider));
  List<LogDef> get defs => defsOrEmpty(ref.read(logDefsProvider));
  List<LogEntry> get entries => entriesOrEmpty(ref.read(logEntriesProvider));
  List<Countdown> get countdowns => countdownsOrEmpty(ref.read(countdownsProvider));
  List<PageFolder> get folders => foldersOrEmpty(ref.read(foldersProvider));
  List<NotePage> get pages => pagesOrEmpty(ref.read(pagesProvider));

  void buzz(Object? spec) => ref.read(hapticsProvider).buzz(spec);
  void toast(String msg, {Future<void> Function()? undo}) =>
      ref.read(toastProvider.notifier).show(msg, undo: undo);
  NavController get nav => ref.read(navProvider.notifier);

  ItemsRepo get itemsRepo => ref.read(itemsRepoProvider);
  LogsRepo get logsRepo => ref.read(logsRepoProvider);
  CountdownsRepo get cdRepo => ref.read(countdownsRepoProvider);
  FoldersRepo get foldersRepo => ref.read(foldersRepoProvider);
  PagesRepo get pagesRepo => ref.read(pagesRepoProvider);
  DataTransfer get data => ref.read(dataTransferProvider);

  Item? item(String? id) {
    if (id == null) return null;
    for (final i in items) {
      if (i.id == id) return i;
    }
    return null;
  }

  LogDef? def(String? id) {
    if (id == null) return null;
    for (final d in defs) {
      if (d.id == id) return d;
    }
    return null;
  }

  Countdown? countdown(String? id) {
    if (id == null) return null;
    for (final c in countdowns) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<void> guard(Future<void> Function() write) async {
    try {
      await write();
      // Every successful write can move an alert (PLAN.md 6.2) and is queued
      // for sync when it is on (debounced, no-op otherwise).
      rebuildNotifications();
      try {
        ref.read(accountProvider.notifier).requestPush();
      } on Object {
        // Sync is optional; a failure here must never break a local write.
      }
    } catch (_) {
      toast(Assumptions.dbError);
    }
  }

  // -- voice ----------------------------------------------------------------

  Future<void> Function()? _lastVoiceUndo;

  /// Applies one or more understood voice drafts atomically enough for the UI:
  /// every write goes through the repositories, then a single Undo toast
  /// reverses all of them in order.
  Future<bool> voiceCommit(List<VoiceDraft> drafts, {String? editedTitle}) async {
    final valid = drafts.where((d) => d.valid).toList();
    if (valid.isEmpty) return false;
    final undos = <Future<void> Function()>[];
    var applied = 0;
    final todayKey = today;

    await guard(() async {
      for (final d in valid) {
        switch (d.intent) {
          case VoiceIntent.countdown:
            final title = (valid.length == 1 && editedTitle != null ? editedTitle : d.title).trim();
            if (title.isEmpty) continue;
            final id = newId();
            await cdRepo.upsert(Countdown(
              id: id,
              title: title,
              date: d.date ?? todayKey,
              emoji: '🎯',
              created: todayKey,
            ));
            undos.add(() => cdRepo.softDelete(id));
          case VoiceIntent.event:
          case VoiceIntent.task:
          case VoiceIntent.reminder:
          case VoiceIntent.alarm:
          case VoiceIntent.birthday:
            final type = d.intent.itemType;
            if (type == null) continue;
            final title = (valid.length == 1 && editedTitle != null ? editedTitle : d.title).trim();
            if (title.isEmpty) continue;
            final id = newId();
            final item = Item(
              id: id,
              type: type,
              title: title,
              date: d.date,
              start: d.start,
              end: d.end,
              allDay: d.allDay,
              k: 1 + (items.length + applied) % 5,
              loc: d.loc,
              notes: d.notes,
              repeat: d.repeat,
              pri: d.pri,
              alert: d.alert,
            );
            await itemsRepo.upsert(item);
            undos.add(() => itemsRepo.softDelete(id));
          case VoiceIntent.logEntry:
            if (d.logId == null) continue;
            final entryId = newId();
            await logsRepo.addEntry(LogEntry(
              id: entryId,
              logId: d.logId!,
              d: d.date ?? todayKey,
              cost: d.cost ?? 0,
              note: '',
            ));
            undos.add(() => logsRepo.deleteEntryForced(entryId));
          case VoiceIntent.logCreate:
            final logId = newId();
            final entryId = newId();
            await logsRepo.upsertDef(LogDef(
              id: logId,
              name: d.logName ?? d.title,
              icon: d.icon ?? 'track',
              target: d.logTarget ?? 30,
              k: 1 + defs.length % 5,
            ));
            await logsRepo.addEntry(LogEntry(
              id: entryId,
              logId: logId,
              d: d.date ?? todayKey,
              cost: d.cost ?? 0,
              note: '',
            ));
            undos.add(() async {
              await logsRepo.deleteEntryForced(entryId);
              await logsRepo.deleteDef(logId);
            });
          case VoiceIntent.completeTask:
          case VoiceIntent.reopenTask:
            if (d.targetId == null) continue;
            final done = d.intent == VoiceIntent.completeTask;
            await itemsRepo.setDone(d.targetId!, done);
            undos.add(() => itemsRepo.setDone(d.targetId!, !done));
          case VoiceIntent.deleteItem:
            if (d.targetId == null) continue;
            await itemsRepo.softDelete(d.targetId!);
            undos.add(() => itemsRepo.restore(d.targetId!));
          case VoiceIntent.createPage:
            final page = kPageTemplates.first.instantiate(
              customTitle: d.pageTitle ?? d.title,
            );
            await pagesRepo.upsert(page);
            undos.add(() => pagesRepo.softDelete(page.id));
          case VoiceIntent.focus:
            await ref.read(focusControllerProvider.notifier).start(
                  title: d.focusTitle ?? d.title,
                  minutes: d.focusMinutes ?? (ref.read(prefsProvider).value?.focusDefaultMinutes ?? 25),
                );
            undos.add(() => ref.read(focusControllerProvider.notifier).cancel());
          case VoiceIntent.navigate:
            break;
          case VoiceIntent.undo:
          case VoiceIntent.cancel:
          case VoiceIntent.unknown:
            break;
        }
        applied++;
      }
    });

    if (applied == 0) return false;

    // Navigation commands route after the write pass; everything else stays on
    // the current screen while the result toast shows.
    for (final d in valid) {
      if (d.intent == VoiceIntent.navigate) _applyVoiceNavigation(d.navTarget);
    }

    final createdTask = valid.where((d) => d.intent == VoiceIntent.task).toList();
    if (createdTask.isNotEmpty) {
      final dates = createdTask.map((d) => d.date).whereType<String>().toList()..sort();
      final last = dates.isEmpty ? null : dates.last;
      if (last == null) {
        nav.setTaskTab(TaskTab.anytime);
      } else if (last.compareTo(todayKey) <= 0) {
        nav.setTaskTab(TaskTab.today);
      } else {
        nav.setTaskTab(TaskTab.upcoming);
      }
    }
    final dated = valid
        .where((d) => !d.intent.isTaskCommand && d.intent != VoiceIntent.navigate && d.date != null && d.date!.isNotEmpty)
        .toList();
    if (dated.isNotEmpty) {
      final k = dated.last.date!;
      final parsed = pd(k);
      nav
        ..setSelected(k)
        ..setCal(parsed.year, parsed.month);
    }

    final summary = valid.length == 1 ? _voiceMessage(valid.first) : _voiceMultiMessage(valid);
    Future<void> undo() async {
      _lastVoiceUndo = null;
      await guard(() async {
        for (final u in undos.reversed) {
          await u();
        }
      });
    }

    _lastVoiceUndo = undo;
    buzz(const <int>[8, 22, 12]);
    toast(summary, undo: undo);
    return true;
  }

  /// Spoken "undo" after a voice capture.
  Future<void> undoLastVoice() async {
    final undo = _lastVoiceUndo;
    if (undo == null) {
      toast('Nothing to undo yet');
      return;
    }
    await undo();
    toast('Undone');
  }

  String _voiceMessage(VoiceDraft d) => switch (d.intent) {
        VoiceIntent.event => 'Event added',
        VoiceIntent.task => 'Task added',
        VoiceIntent.reminder => 'Reminder set',
        VoiceIntent.alarm => 'Alarm set',
        VoiceIntent.birthday => 'Birthday added',
        VoiceIntent.countdown => 'Countdown started',
        VoiceIntent.logEntry => '${d.title} logged',
        VoiceIntent.logCreate => 'Now tracking ${d.logName ?? d.title}',
        VoiceIntent.completeTask => '${d.targetTitle ?? d.title} completed',
        VoiceIntent.reopenTask => '${d.targetTitle ?? d.title} reopened',
        VoiceIntent.deleteItem => 'Deleted ${d.targetTitle ?? d.title}',
        VoiceIntent.createPage => 'Page created',
        VoiceIntent.focus => 'Focus started',
        VoiceIntent.navigate => 'Opened ${d.title}',
        VoiceIntent.undo => 'Undone',
        VoiceIntent.cancel => 'Cancelled',
        VoiceIntent.unknown => 'Added',
      };

  String _voiceMultiMessage(List<VoiceDraft> drafts) {
    final creates = drafts.where((d) => d.intent.isCreate).length;
    if (creates == drafts.length) return 'Added ${drafts.length} things';
    return 'Done · ${drafts.length} changes';
  }

  void _applyVoiceNavigation(String? target) {
    if (target == null) return;
    nav.closeSheet();
    switch (target) {
      case 'home':
        nav.go(Tab.home, force: true);
      case 'calendar':
        nav
          ..setCalView(CalView.month)
          ..setSelected(today)
          ..go(Tab.cal, force: true);
        final d = pd(today);
        nav.setCal(d.year, d.month);
      case 'tasks':
        nav.go(Tab.tasks, force: true);
      case 'track':
        nav.go(Tab.track, force: true);
      case 'pages':
        nav.go(Tab.pages, force: true);
      case 'settings':
        openSettings();
      case 'insights':
        openInsights();
      case 'routines':
        openRoutines(date: today);
      case 'briefing':
        openBriefing();
      case 'rollover':
        openRollover();
      case 'focus':
        openFocus();
    }
  }

  // -- items ---------------------------------------------------------------
  Future<void> toggleTask(String id, {bool showToast = true}) => guard(() async {
        final t = item(id);
        if (t == null) return;
        final done = !t.done;
        buzz(done ? const <int>[10, 30, 10] : Haptics.tapTab);
        await itemsRepo.setDone(id, done);
        if (done && showToast) {
          toast('Task completed', undo: () => guard(() => itemsRepo.setDone(id, false)));
        }
      });

  Future<void> setItemDone(String id, bool done) => guard(() async {
        buzz(Haptics.toggle);
        await itemsRepo.setDone(id, done);
        toast(
          done ? 'Task completed' : 'Task reopened',
          undo: () => guard(() => itemsRepo.setDone(id, !done)),
        );
      });

  Future<void> toggleSub(String itemId, int index) => guard(() async {
        final t = item(itemId);
        if (t == null || index >= t.subs.length) return;
        buzz(10);
        final subs = List<Sub>.of(t.subs);
        subs[index] = subs[index].copyWith(d: !subs[index].d);
        await itemsRepo.setSubs(itemId, subs);
      });

  Future<void> addSub(String itemId, String text) => guard(() async {
        final t = item(itemId);
        final v = text.trim();
        if (t == null || v.isEmpty) return;
        buzz(Haptics.tapSmall);
        await itemsRepo.setSubs(itemId, <Sub>[...t.subs, Sub(t: v)]);
      });

  Future<void> removeSub(String itemId, int index) => guard(() async {
        final t = item(itemId);
        if (t == null || index < 0 || index >= t.subs.length) return;
        buzz(Haptics.tapSmall);
        final subs = List<Sub>.of(t.subs)..removeAt(index);
        await itemsRepo.setSubs(itemId, subs);
      });

  Future<void> moveSub(String itemId, int from, int to) => guard(() async {
        final t = item(itemId);
        if (t == null || from < 0 || to < 0 || from >= t.subs.length || to >= t.subs.length || from == to) return;
        buzz(Haptics.tapSmall);
        final subs = List<Sub>.of(t.subs);
        final moved = subs.removeAt(from);
        subs.insert(to, moved);
        await itemsRepo.setSubs(itemId, subs);
      });

  Future<void> deleteItem(String id, {String? title}) async {
    final it = item(id);
    if (it == null) return;
    nav.closeSheet();
    await guard(() async {
      buzz(Haptics.delete);
      await itemsRepo.softDelete(id);
      toast('Deleted “${title ?? it.title}”', undo: () => guard(() => itemsRepo.restore(id)));
    });
  }

  /// Composer save: writes, closes the sheet, toasts with Undo.
  Future<void> saveItem(Item it, {String message = 'Task added'}) => guard(() async {
        await itemsRepo.upsert(it);
        buzz(Haptics.save);
        nav.closeSheet();
        toast(message, undo: () => guard(() => itemsRepo.softDelete(it.id)));
      });

  /// Command-bar and quick-add inserts (no sheet to close).
  Future<void> addItem(Item it, {String message = 'Task added'}) => guard(() async {
        await itemsRepo.upsert(it);
        toast(message, undo: () => guard(() => itemsRepo.softDelete(it.id)));
      });

  // -- logs ----------------------------------------------------------------
  List<LogEntry> _entriesFor(String id) =>
      entries.where((e) => e.logId == id).toList()..sort((a, b) => b.d.compareTo(a.d));

  Future<void> logNow(String id) async {
    final l = def(id);
    if (l == null) return;
    final last = _entriesFor(id).firstOrNull;
    final e = LogEntry(
      id: newId(),
      logId: id,
      d: today,
      cost: last?.cost ?? 0,
      note: last?.note ?? '',
    );
    buzz(Haptics.logNow);
    await guard(() async {
      await logsRepo.addEntry(e);
      toast('${l.name} logged', undo: () => guard(() => logsRepo.deleteEntryForced(e.id)));
    });
  }

  Future<void> backdate(String id, String date) async {
    final l = def(id);
    if (l == null) return;
    final last = _entriesFor(id).firstOrNull;
    final e = LogEntry(
      id: newId(),
      logId: id,
      d: date,
      cost: last?.cost ?? 0,
      note: last?.note ?? '',
    );
    await guard(() async {
      await logsRepo.addEntry(e);
      buzz(Haptics.toggle);
      nav.closeSheet();
      toast('Entry added', undo: () => guard(() => logsRepo.deleteEntryForced(e.id)));
    });
  }

  Future<void> deleteEntry(String logId, String entryId) async {
    if (entries.where((e) => e.logId == logId).length < 2) {
      toast(Assumptions.lastEntry);
      return;
    }
    await guard(() async {
      buzz(Haptics.toggle);
      await logsRepo.deleteEntry(entryId);
      toast('Entry deleted', undo: () => guard(() => logsRepo.restoreEntry(entryId)));
    });
  }

  Future<void> updateEntry(LogEntry e) => guard(() async {
        await logsRepo.updateEntry(e);
        toast('Entry updated');
      });

  Future<void> changeTarget(String id, int delta) => guard(() async {
        final l = def(id);
        if (l == null) return;
        buzz(Haptics.tapSmall);
        await logsRepo.upsertDef(l.copyWith(target: math.max(1, l.target + delta)));
      });

  Future<void> renameLog(String id, String name) => guard(() async {
        final l = def(id);
        final v = name.trim();
        if (l == null || v.isEmpty) return;
        await logsRepo.renameDef(id, v);
        toast('Log renamed');
      });

  Future<void> resetLog(String id) => guard(() async {
        final old = entries.where((e) => e.logId == id).map((e) => e.id).toList();
        await logsRepo.resetLog(id);
        toast('Log history cleared', undo: () async {
          for (final e in old) {
            await guard(() => logsRepo.restoreEntry(e));
          }
        });
      });

  Future<void> deleteLog(String id) async {
    final l = def(id);
    if (l == null) return;
    final removed = entries.where((e) => e.logId == id).map((e) => e.id).toList();
    nav.closeSheet();
    nav.closePage();
    await guard(() async {
      await logsRepo.deleteDef(id);
      toast('Deleted ${l.name}', undo: () async {
        await guard(() => logsRepo.restoreDef(id));
        for (final e in removed) {
          await guard(() => logsRepo.restoreEntry(e));
        }
      });
    });
  }

  Future<void> saveLog({
    required String title,
    required String icon,
    required int target,
    required String last,
    String? editId,
  }) async {
    if (editId != null) {
      final l = def(editId);
      if (l == null) return;
      await guard(() async {
        await logsRepo.upsertDef(l.copyWith(name: title, icon: icon, target: target < 1 ? 1 : target));
        nav.closeSheet();
        toast('Changes saved');
      });
      return;
    }
    final id = newId();
    await guard(() async {
      final k = defs.length % 5 + 1;
      await logsRepo.upsertDef(LogDef(id: id, name: title, icon: icon, target: target < 1 ? 1 : target, k: k));
      await logsRepo.addEntry(LogEntry(id: newId(), logId: id, d: last.isEmpty ? today : last));
      buzz(Haptics.save);
      nav.setTrackTab(TrackTab.since);
      nav.closeSheet();
      toast('Now tracking $title', undo: () => guard(() => logsRepo.deleteDef(id)));
    });
  }

  // -- countdowns ----------------------------------------------------------
  Future<void> saveCountdown(Countdown c, {bool isNew = false}) => guard(() async {
        await cdRepo.upsert(c);
        nav.closeSheet();
        if (isNew) {
          buzz(Haptics.save);
          nav.setTrackTab(TrackTab.until);
          toast('Countdown started', undo: () => guard(() => cdRepo.softDelete(c.id)));
        } else {
          toast('Changes saved');
        }
      });

  Future<void> deleteCountdown(String id) async {
    final c = countdown(id);
    if (c == null) return;
    nav.closeSheet();
    await guard(() async {
      buzz(Haptics.delete);
      await cdRepo.softDelete(id);
      toast('Deleted ${c.title}', undo: () => guard(() => cdRepo.restore(id)));
    });
  }

  // -- navigation ----------------------------------------------------------
  void openItem(String id, {String? date}) {
    buzz(Haptics.tapTab);
    nav.openSheet(SheetRoute(kind: SheetKind.item, id: id, date: date ?? today));
  }

  void openLog(String id) {
    buzz(Haptics.tapTab);
    nav.openPage(PageKind.log, logId: id);
  }

  void openSettings() {
    buzz(Haptics.tapTab);
    nav.openPage(PageKind.settings);
  }

  void compose({ItemType? type, String? date}) {
    nav.openSheet(SheetRoute(kind: SheetKind.composer, presetType: type, date: date));
  }

  void editItem(Item it) => nav.openSheet(SheetRoute(kind: SheetKind.composer, id: it.id));

  void openCountdown(String id) => nav.openSheet(SheetRoute(kind: SheetKind.countdown, id: id));

  void newCountdown() => nav.openSheet(const SheetRoute(kind: SheetKind.countdown, payload: 'create'));

  void openLogMenu(String id) => nav.openSheet(SheetRoute(kind: SheetKind.logMenu, id: id));

  void backdateSheet(String id) => nav.openSheet(SheetRoute(kind: SheetKind.backdate, id: id));

  void menuForEntry(String logId, String entryId) =>
      nav.openSheet(SheetRoute(kind: SheetKind.logMenu, id: logId, payload: entryId));

  void goTab(Tab tab, {TrackTab? sub}) {
    buzz(Haptics.tapTab);
    if (sub != null) nav.setTrackTab(sub);
    nav.go(tab);
  }

  String? nextDate(Item it) => nextOcc(it, today: today);

  String itemSub(Item it) {
    final d = nextDate(it);
    final hour = ref.read(prefsProvider).value?.hour ?? '24h';
    final parts = <String>[
      kTypeLabels[it.type] ?? '',
      if (d != null) dayLabel(d, today: today) else 'Anytime',
      if (it.start != null) fmtT(it.start, hour: hour),
    ];
    return parts.join(' · ');
  }

  // -- preferences -----------------------------------------------------------
  Future<void> setPrefer(Prefs Function(Prefs) f) async {
    try {
      await ref.read(prefsRepoProvider).update(f);
    } catch (_) {
      toast(Assumptions.dbError);
    }
  }

  Future<void> setTheme(String id) => setPrefer((p) => p.copyWith(theme: id));

  /// Re-plans notifications after the reminder style or snooze changed.
  /// Debounced by the scheduler (500 ms).
  void rebuildNotifications() => ref.read(schedulerProvider.notifier).rebuild();

  void markSeen() => setPrefer((p) => p.copyWith(seen: true));

  // -- Settings > Your data --------------------------------------------------
  BackupData _snapshot() => data.snapshot(
        items: items,
        logs: defs,
        entries: entries,
        countdowns: countdowns,
        folders: folders,
        pages: pages,
      );

  /// Exports everything to a JSON file through the share sheet.
  Future<void> exportBackup() async {
    try {
      await data.exportBackup(
        _snapshot(),
        ref.read(prefsProvider).value ?? const Prefs(),
        ref.read(clockProvider).now(),
      );
      toast('Backup exported');
    } catch (_) {
      toast("Couldn't export the backup. Try again.");
    }
  }

  /// Picks a backup and asks for confirmation before replacing everything.
  Future<void> importBackup() async {
    try {
      final raw = await data.pickBackup();
      if (raw == null) return;
      final parsed = data.parseBackup(raw);
      final prefs = data.prefsFrom(raw);
      nav.openSheet(SheetRoute(
        kind: SheetKind.confirm,
        payload: <String, Object?>{'kind': 'import', 'data': parsed, 'prefs': prefs},
      ));
    } on BackupFormatError catch (e) {
      toast("That file isn't a valid backup (${e.field})");
    } catch (_) {
      toast("Couldn't read that file. Try again.");
    }
  }

  Future<void> exportIcs() async {
    try {
      await data.exportIcs(items, ref.read(clockProvider).now());
      toast('Calendar exported as .ics');
    } catch (_) {
      toast("Couldn't export the calendar. Try again.");
    }
  }

  Future<void> importIcs() async {
    try {
      final raw = await data.pickIcs();
      if (raw == null) return;
      final imported = data.parseIcs(raw);
      if (imported.isEmpty) {
        toast('No events or tasks found in that file');
        return;
      }
      await guard(() async {
        for (final it in imported) {
          await itemsRepo.upsert(it);
        }
        toast('${imported.length} ${imported.length == 1 ? 'item' : 'items'} imported');
      });
    } catch (_) {
      toast("Couldn't read that file. Try again.");
    }
  }

  /// Applies a confirmed backup import in one transaction (Undo restores the
  /// previous data).
  Future<void> applyImport(BackupData data, Prefs prefs) async {
    final itemsSnapshot = items;
    final defsSnapshot = defs;
    final entriesSnapshot = entries;
    final cdsSnapshot = countdowns;
    final foldersSnapshot = folders;
    final pagesSnapshot = pages;
    final prefsSnapshot = ref.read(prefsRepoProvider).current;
    await guard(() async {
      await itemsRepo.replaceAll(data.items);
      await logsRepo.replaceAll(data.logs, data.entries);
      await cdRepo.replaceAll(data.countdowns);
      await foldersRepo.replaceAll(data.folders);
      await pagesRepo.replaceAll(data.pages);
      await setPrefer((_) => prefs);
      nav.closeSheet();
      rebuildNotifications();
      toast('Backup imported', undo: () async {
        await guard(() async {
          await itemsRepo.replaceAll(itemsSnapshot);
          await logsRepo.replaceAll(defsSnapshot, entriesSnapshot);
          await cdRepo.replaceAll(cdsSnapshot);
          await foldersRepo.replaceAll(foldersSnapshot);
          await pagesRepo.replaceAll(pagesSnapshot);
          await setPrefer((_) => prefsSnapshot);
          rebuildNotifications();
        });
      });
    });
  }

  void newLog() => nav.openSheet(const SheetRoute(kind: SheetKind.composer, presetType: null, payload: 'log'));

  /// Loads the demo schedule, replacing everything (with Undo).
  Future<void> loadDemo(String today) async {
    final itemsSnapshot = items;
    final defsSnapshot = defs;
    final entriesSnapshot = entries;
    final cdsSnapshot = countdowns;
    final foldersSnapshot = folders;
    final pagesSnapshot = pages;
    final seed = const DemoSeeder().build(today);
    await guard(() async {
      await itemsRepo.replaceAll(seed.items);
      await logsRepo.replaceAll(seed.logs, seed.entries);
      await cdRepo.replaceAll(seed.countdowns);
      await foldersRepo.replaceAll(seed.folders);
      await pagesRepo.replaceAll(seed.pages);
      nav.closeSheet();
      toast('Demo schedule loaded', undo: () async {
        await guard(() async {
          await itemsRepo.replaceAll(itemsSnapshot);
          await logsRepo.replaceAll(defsSnapshot, entriesSnapshot);
          await cdRepo.replaceAll(cdsSnapshot);
          await foldersRepo.replaceAll(foldersSnapshot);
          await pagesRepo.replaceAll(pagesSnapshot);
        });
      });
    });
  }

  /// The mock's "All good" toast when every health check passes, otherwise a
  /// nudge to fix what is blocked.
  void recheckResult(bool allOk) =>
      toast(allOk ? Assumptions.allGood : 'Some alerts are blocked. Fix the items above.');

  /// `quickAdd()` — the Tasks quick-add bar parses the text as a task.
  Future<void> quickAdd(String raw) async {
    final p = parseQuickTask(raw, ref.read(clockProvider).now());
    if (p.title.isEmpty) return;
    final today = this.today;
    final it = Item(
      id: newId(),
      type: ItemType.task,
      title: p.title,
      date: p.date,
      pri: p.pri ?? 'med',
      loc: p.loc,
      notes: p.notes,
      repeat: p.repeat,
    );
    await guard(() => itemsRepo.upsert(it));
    buzz(Haptics.toggle);
    if (p.date != null && p.date!.compareTo(today) <= 0) {
      nav.setTaskTab(TaskTab.today);
    } else if (p.date != null) {
      nav.setTaskTab(TaskTab.upcoming);
    } else {
      nav.setTaskTab(TaskTab.anytime);
    }
    final where = p.date == null ? 'Anytime' : (p.date!.compareTo(today) <= 0 ? 'Today' : 'Upcoming');
    toast('Added to $where', undo: () => guard(() => itemsRepo.softDelete(it.id)));
  }

  void openHealth() => nav.openSheet(const SheetRoute(kind: SheetKind.health));
  void openSignIn() => nav.openSheet(const SheetRoute(kind: SheetKind.signIn));
  void openFocus({String? itemId, String? title, int? minutes}) => nav.openSheet(
        SheetRoute(
          kind: SheetKind.focus,
          id: itemId,
          payload: (title != null || minutes != null)
              ? <String, Object?>{'title': title, 'minutes': minutes}
              : null,
        ),
      );
  void openBriefing() => nav.openSheet(const SheetRoute(kind: SheetKind.briefing));
  void openRollover() => nav.openSheet(const SheetRoute(kind: SheetKind.rollover));
  void openRoutines({String? date}) => nav.openSheet(SheetRoute(kind: SheetKind.routines, date: date));
  void openInsights() => nav.openPage(PageKind.insights);
  void openPageEditor(String pageId) => nav.openPage(PageKind.page, logId: pageId);
  void openPageTemplates({String? folderId, String? linkedItemId}) => nav.openSheet(
        SheetRoute(
          kind: SheetKind.pageTemplates,
          id: linkedItemId,
          payload: folderId,
        ),
      );
  void openFolderEdit({String? folderId}) => nav.openSheet(
        SheetRoute(kind: SheetKind.folderEdit, id: folderId),
      );

  Future<NotePage> createPageFromTemplate(
    PageTemplate template, {
    String? folderId,
    String? customTitle,
    String? linkedItemId,
    bool openEditor = true,
  }) async {
    final created = template.instantiate(
      folderId: folderId,
      customTitle: customTitle,
      linkedItemId: linkedItemId,
    );
    await guard(() => pagesRepo.upsert(created));
    buzz(Haptics.save);
    nav.closeSheet();
    if (openEditor) openPageEditor(created.id);
    return created;
  }

  Future<void> savePage(NotePage page) => guard(() => pagesRepo.upsert(page));

  Future<void> togglePagePin(String id) async {
    NotePage? target;
    for (final p in pages) {
      if (p.id == id) {
        target = p;
        break;
      }
    }
    if (target == null) return;
    buzz(Haptics.tapSmall);
    final next = !target.pinned;
    await guard(() => pagesRepo.upsert(target!.copyWith(pinned: next)));
    toast(next ? 'Pinned page' : 'Unpinned page');
  }

  Future<void> movePageToFolder(String pageId, String? folderId) async {
    NotePage? target;
    for (final p in pages) {
      if (p.id == pageId) {
        target = p;
        break;
      }
    }
    if (target == null) return;
    buzz(Haptics.tapSmall);
    await guard(() => pagesRepo.upsert(
          folderId == null ? target!.copyWith(clearFolder: true) : target!.copyWith(folderId: folderId),
        ));
  }

  Future<void> duplicatePage(String pageId) async {
    NotePage? src;
    for (final p in pages) {
      if (p.id == pageId) {
        src = p;
        break;
      }
    }
    if (src == null) return;
    final copy = src.copyWith(
      id: newId(),
      title: '${src.title.isEmpty ? 'Untitled' : src.title} (copy)',
      pinned: false,
      blocks: src.blocks.map((b) => b.copyWith(id: newId())).toList(),
    );
    await guard(() => pagesRepo.upsert(copy));
    buzz(Haptics.save);
    toast('Page duplicated');
    openPageEditor(copy.id);
  }

  Future<void> deletePage(String id) async {
    NotePage? target;
    for (final p in pages) {
      if (p.id == id) {
        target = p;
        break;
      }
    }
    if (target == null) return;
    if (ref.read(navProvider).page?.logId == id) nav.closePage();
    nav.closeSheet();
    await guard(() async {
      buzz(Haptics.delete);
      await pagesRepo.softDelete(id);
      toast(
        'Deleted “${target!.title.isEmpty ? 'Untitled' : target.title}”',
        undo: () => guard(() => pagesRepo.restore(id)),
      );
    });
  }

  Future<void> saveFolder(PageFolder folder) => guard(() async {
        await foldersRepo.upsert(folder);
        buzz(Haptics.save);
        nav.closeSheet();
      });

  Future<void> deleteFolder(String folderId) => guard(() async {
        buzz(Haptics.delete);
        await pagesRepo.unfileFolder(folderId);
        await foldersRepo.softDelete(folderId);
        nav.closeSheet();
        toast('Folder deleted (pages kept)', undo: () => guard(() => foldersRepo.restore(folderId)));
      });

  Item _withDate(Item it, String? d) => Item(
        id: it.id,
        type: it.type,
        title: it.title,
        date: d,
        start: it.start,
        end: it.end,
        allDay: it.allDay,
        k: it.k,
        loc: it.loc,
        notes: it.notes,
        repeat: it.repeat,
        pri: it.pri,
        done: it.done,
        subs: it.subs,
        updatedAt: it.updatedAt,
      );

  Future<void> rolloverTask(String id, {String? nextDate}) => guard(() async {
        final it = item(id);
        if (it == null) return;
        final prevDate = it.date;
        buzz(Haptics.tapSmall);
        await itemsRepo.upsert(_withDate(it, nextDate));
        final label = nextDate == null ? 'Anytime' : dayLabel(nextDate, today: today, short: true);
        toast(
          'Moved to $label',
          undo: () => guard(() => itemsRepo.upsert(_withDate(it, prevDate))),
        );
      });

  Future<void> reorderTaskBucket(List<String> bucketIds) async {
    if (bucketIds.isEmpty) return;
    buzz(Haptics.tapSmall);
    final current = List<String>.of(ref.read(prefsRepoProvider).current.taskOrder);
    final bucketSet = bucketIds.toSet();
    final filtered = current.where((id) => !bucketSet.contains(id)).toList();
    final updated = <String>[...filtered, ...bucketIds];
    // Cap persisted order list to avoid unbounded growth over years.
    final trimmed = updated.length > 250 ? updated.sublist(updated.length - 250) : updated;
    await setPrefer((p) => p.copyWith(taskOrder: trimmed));
  }

  Future<void> rolloverAllRemaining(List<Item> remaining, String targetDate) => guard(() async {
        if (remaining.isEmpty) return;
        final prev = <String, String?>{for (final it in remaining) it.id: it.date};
        buzz(Haptics.toggle);
        for (final it in remaining) {
          await itemsRepo.upsert(_withDate(it, targetDate));
        }
        final label = dayLabel(targetDate, today: today, short: true);
        toast(
          'Moved ${remaining.length} tasks to $label',
          undo: () => guard(() async {
            for (final it in remaining) {
              await itemsRepo.upsert(_withDate(it, prev[it.id]));
            }
          }),
        );
      });

  Future<void> applyRoutine(
    Routine routine, {
    String? date,
    bool asSingleChecklistTask = true,
  }) =>
      guard(() async {
        final targetDate = date ?? today;
        final createdIds = <String>[];
        if (routine.kind == RoutineKind.checklist && asSingleChecklistTask) {
          final id = newId();
          createdIds.add(id);
          await itemsRepo.upsert(
            Item(
              id: id,
              type: ItemType.task,
              title: routine.title,
              date: targetDate,
              pri: 'med',
              k: routine.k,
              subs: <Sub>[for (final s in routine.steps) Sub(t: s.title)],
            ),
          );
        } else {
          for (final s in routine.steps) {
            final id = newId();
            createdIds.add(id);
            final isEvent = s.type == ItemType.event && s.start != null;
            await itemsRepo.upsert(
              Item(
                id: id,
                type: s.type,
                title: s.title,
                date: targetDate,
                start: isEvent ? s.start : null,
                end: isEvent ? hm(minOf(s.start!) + s.durationMin) : null,
                pri: s.type == ItemType.task ? s.pri : null,
                k: routine.k,
                subs: <Sub>[for (final sub in s.subs) Sub(t: sub)],
              ),
            );
          }
        }
        final nowMs = ref.read(clockProvider).now().millisecondsSinceEpoch;
        if (!routine.id.startsWith('starter-')) {
          await ref.read(routinesRepoProvider).bumpUsage(routine.id, nowMs);
        }
        buzz(Haptics.toggle);
        toast(
          'Applied "${routine.title}"',
          undo: () => guard(() async {
            for (final id in createdIds) {
              await itemsRepo.softDelete(id);
            }
          }),
        );
      });

  Future<void> saveRoutine(Routine routine) => guard(() async {
        await ref.read(routinesRepoProvider).upsert(routine);
        buzz(Haptics.toggle);
        toast('Routine saved');
      });

  Future<void> deleteRoutine(String id) => guard(() async {
        await ref.read(routinesRepoProvider).softDelete(id);
        buzz(Haptics.tapSmall);
        toast('Routine removed');
      });

  /// After a successful sign-in: close the sheet and offer to turn sync on
  /// (PLAN.md 6.8.2). Declining keeps the user signed in with sync off.
  void finishSignIn() {
    nav.closeSheet();
    nav.openSheet(const SheetRoute(kind: SheetKind.confirm, payload: 'enableSync'));
  }

  /// Clears everything with an Undo that restores the in-memory snapshot.
  Future<void> clearAll() async {
    final itemsSnapshot = items;
    final defsSnapshot = defs;
    final entriesSnapshot = entries;
    final cdsSnapshot = countdowns;
    final foldersSnapshot = folders;
    final pagesSnapshot = pages;
    await guard(() async {
      await itemsRepo.replaceAll(const <Item>[]);
      await logsRepo.replaceAll(const <LogDef>[], const <LogEntry>[]);
      await cdRepo.replaceAll(const <Countdown>[]);
      await foldersRepo.replaceAll(const <PageFolder>[]);
      await pagesRepo.replaceAll(const <NotePage>[]);
      nav.closeSheet();
      toast('Everything cleared', undo: () async {
        await guard(() async {
          await itemsRepo.replaceAll(itemsSnapshot);
          await logsRepo.replaceAll(defsSnapshot, entriesSnapshot);
          await cdRepo.replaceAll(cdsSnapshot);
          await foldersRepo.replaceAll(foldersSnapshot);
          await pagesRepo.replaceAll(pagesSnapshot);
        });
      });
    });
  }
}

final appActionsProvider = Provider<AppActions>(AppActions.new);
