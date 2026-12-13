import '../core/ids.dart';
import '../core/time/date_utils.dart';
import '../core/voice/voice_engine.dart';
import '../core/voice/voice_models.dart';
import '../data/models/countdown.dart';
import '../data/models/item.dart';
import '../data/models/log_models.dart';
import '../data/models/note_page.dart';
import '../data/models/prefs.dart';
import 'app_actions.dart';
import 'focus_controller.dart';
import 'nav_state.dart';
import 'providers.dart';

/// Everything voice can change, applied through the repositories so optimistic
/// writes, Undo toasts and navigation stay consistent. Every change records an
/// inverse so one Undo reverses the whole utterance in reverse order.
extension VoiceCommit on AppActions {
  /// Applies one or more understood voice drafts atomically enough for the UI.
  /// [editedTitle] renames a single create exactly as the user edited it, and
  /// [editedDraft] replaces the single draft with the card's edited fields.
  Future<bool> voiceCommit(
    List<VoiceDraft> drafts, {
    String? editedTitle,
    VoiceDraft? editedDraft,
  }) async {
    final valid = drafts.where((d) => d.valid).toList();
    if (valid.isEmpty) return false;
    final single = valid.length == 1;
    final effective = <VoiceDraft>[
      for (var i = 0; i < valid.length; i++) if (single && editedDraft != null) editedDraft else valid[i],
    ];
    final undos = <Future<void> Function()>[];
    var applied = 0;
    final todayKey = today;

    await guard(() async {
      for (final d in effective) {
        var changed = false;
        switch (d.intent) {
          case VoiceIntent.countdown:
            final title = _voiceTitle(d, single, editedTitle);
            if (title.isEmpty) break;
            final id = newId();
            final emoji = d.icon != null && d.icon!.runes.length <= 2 ? d.icon! : VoiceLexicon.emojiFor(title);
            await cdRepo.upsert(Countdown(
              id: id,
              title: title,
              date: d.date ?? todayKey,
              emoji: emoji,
              created: todayKey,
            ));
            undos.add(() => cdRepo.softDelete(id));
            changed = true;
          case VoiceIntent.event:
          case VoiceIntent.task:
          case VoiceIntent.reminder:
          case VoiceIntent.alarm:
          case VoiceIntent.birthday:
            final type = d.intent.itemType;
            if (type == null) break;
            final title = _voiceTitle(d, single, editedTitle);
            if (title.isEmpty) break;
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
              loc: _clean(d.loc),
              notes: _clean(d.notes),
              repeat: d.repeat,
              pri: d.pri,
              alert: d.intent == VoiceIntent.alarm ? 'loud' : d.alert,
              subs: _subsFrom(d.notes),
            );
            await itemsRepo.upsert(item);
            undos.add(() => itemsRepo.softDelete(id));
            changed = true;
          case VoiceIntent.logEntry:
            if (d.logId == null) break;
            final entryId = newId();
            await logsRepo.addEntry(LogEntry(
              id: entryId,
              logId: d.logId!,
              d: d.date ?? todayKey,
              cost: d.cost ?? 0,
              note: _clean(d.notes) ?? '',
            ));
            undos.add(() => logsRepo.deleteEntryForced(entryId));
            changed = true;
          case VoiceIntent.logCreate:
            final title = _voiceTitle(d, single, editedTitle);
            if (title.isEmpty) break;
            final logId = newId();
            final entryId = newId();
            await logsRepo.upsertDef(LogDef(
              id: logId,
              name: title,
              icon: d.icon ?? 'track',
              target: d.logTarget ?? 30,
              k: 1 + defs.length % 5,
            ));
            await logsRepo.addEntry(LogEntry(
              id: entryId,
              logId: logId,
              d: d.date ?? todayKey,
              cost: d.cost ?? 0,
              note: _clean(d.notes) ?? '',
            ));
            undos.add(() async {
              await logsRepo.deleteEntryForced(entryId);
              await logsRepo.deleteDef(logId);
            });
            changed = true;
          case VoiceIntent.completeTask:
          case VoiceIntent.reopenTask:
            if (d.targetId == null) break;
            final done = d.intent == VoiceIntent.completeTask;
            await itemsRepo.setDone(d.targetId!, done);
            undos.add(() => itemsRepo.setDone(d.targetId!, !done));
            changed = true;
          case VoiceIntent.addSubtask:
            final target = item(d.targetId);
            final step = (editedDraft != null ? editedDraft.title : d.subtask ?? d.title).trim();
            if (target == null || step.isEmpty) break;
            final before = target.subs;
            await itemsRepo.setSubs(target.id, <Sub>[...target.subs, Sub(t: step)]);
            undos.add(() => itemsRepo.setSubs(target.id, before));
            changed = true;
          case VoiceIntent.deleteItem:
            if (d.targetId == null) break;
            final target = item(d.targetId);
            if (target == null) break;
            await itemsRepo.softDelete(target.id);
            undos.add(() => itemsRepo.restore(target.id));
            changed = true;
          case VoiceIntent.createPage:
            final title = _voiceTitle(d, single, editedTitle);
            final page = kPageTemplates.first.instantiate(
              customTitle: title.isEmpty ? (d.pageTitle ?? d.title) : title,
            );
            await pagesRepo.upsert(page);
            undos.add(() => pagesRepo.softDelete(page.id));
            changed = true;
          case VoiceIntent.focus:
            final ctl = ref.read(focusControllerProvider.notifier);
            final prefs = ref.read(prefsProvider).value ?? const Prefs();
            final minutes = (d.focusMinutes ?? prefs.focusDefaultMinutes).clamp(1, 180);
            final title = _voiceTitle(d, single, editedTitle);
            await ctl.start(
              title: title.isEmpty ? (d.focusTitle ?? d.title) : title,
              minutes: minutes,
              timer: d.isTimer,
            );
            final sessionId = ref.read(focusControllerProvider).session?.id;
            undos.add(() async {
              if (sessionId != null) await ctl.discard(sessionId);
            });
            changed = true;
          case VoiceIntent.navigate:
            break;
          case VoiceIntent.undo:
          case VoiceIntent.cancel:
          case VoiceIntent.unknown:
            break;
        }
        if (changed) applied++;
      }
    });

    if (applied == 0) return false;

    // Navigation commands route after the write pass; everything else stays on
    // the current screen while the result toast shows.
    for (final d in effective) {
      if (d.intent == VoiceIntent.navigate) openFromVoice(d.navTarget);
    }

    final createdTask = effective.where((d) => d.intent == VoiceIntent.task).toList();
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
    final dated = effective
        .where((d) => !d.intent.isItemCommand && d.intent != VoiceIntent.navigate && d.date != null && d.date!.isNotEmpty)
        .toList();
    if (dated.isNotEmpty) {
      final k = dated.last.date!;
      final parsed = pd(k);
      nav
        ..setSelected(k)
        ..setCal(parsed.year, parsed.month);
    }

    final summary = effective.length == 1 ? voiceMessage(effective.first) : _voiceMultiMessage(effective);
    Future<void> undo() async {
      lastVoiceUndo = null;
      await guard(() async {
        for (final u in undos.reversed) {
          await u();
        }
      });
    }

    lastVoiceUndo = undo;
    buzz(const <int>[8, 22, 12]);
    toast(summary, undo: undo);
    return true;
  }

  String _voiceTitle(VoiceDraft d, bool single, String? editedTitle) {
    final raw = single && editedTitle != null ? editedTitle : d.title;
    return raw.trim();
  }

  String? _clean(String? s) {
    final v = s?.trim();
    return v == null || v.isEmpty ? null : v;
  }

  /// Spoken notes can carry "with steps x, y" substeps.
  List<Sub> _subsFrom(String? notes) {
    if (notes == null) return const <Sub>[];
    final m = RegExp(r'steps?\s*:?\s*(.+)$', caseSensitive: false).firstMatch(notes);
    if (m == null) return const <Sub>[];
    return m[1]!
        .split(RegExp(r'\s*(?:,|;| and )\s*'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .map((s) => Sub(t: s[0].toUpperCase() + s.substring(1)))
        .toList();
  }

  /// Spoken "undo" after a voice capture.
  Future<void> undoLastVoice() async {
    final undo = lastVoiceUndo;
    if (undo == null) {
      toast('Nothing to undo yet');
      return;
    }
    await undo();
    toast('Undone');
  }

  String voiceMessage(VoiceDraft d) => switch (d.intent) {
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
        VoiceIntent.addSubtask => 'Step added to ${d.targetTitle ?? d.title}',
        VoiceIntent.createPage => 'Page created',
        VoiceIntent.focus => d.isTimer ? 'Timer started' : 'Focus started',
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
}
