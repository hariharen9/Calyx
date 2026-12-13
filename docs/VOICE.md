# VOICE.md — voice capture architecture

Voice input is a first-class capture surface in Calyx, not a dictation field. A
sentence can create an event, task, reminder, loud alarm, birthday, countdown,
log entry, tracker, page, focus session or plain timer, add a step to a task,
complete/reopen/delete an item, open a screen, or do several of those at once.

## Entry points

| Surface | Wiring |
| --- | --- |
| Home command pill | mic button → `SheetRoute(kind: SheetKind.voice)` |
| Command bar | mic button + “Voice capture” quick action |
| Settings → Voice → Speak | `VoiceSection` |
| Home-screen widget `Calyx · Voice` | `VoiceWidgetProvider` → `CALYX_WIDGET_ACTION=open_voice` → `AppShell._handleWidgetAction` → voice sheet with `quick: true` |

The sheet starts listening immediately. `speech_to_text` (or the optional
Whisper bundle) owns the microphone and permission request; Calyx only receives
transcripts.

## Layers

```
lib/core/voice/
├─ voice_engine.dart    library root: intent scoring, type inference, rivals,
│                       fuzzy tracker/item ranking, review fields
├─ voice_commands.dart  part: complete/reopen/delete/add-step, follow-ups,
│                       navigation, focus & timer, pages
├─ voice_create.dart    part: event/task/reminder/alarm/birthday/countdown, logs
├─ voice_duration.dart  part: spans ("in 5 min", "from 3 to 5", "until 6"),
│                       durations, time stripping
├─ voice_fields.dart    part: priority/location/subtask extraction, title
│                       scaffolding and cleanup
├─ voice_lexicon.dart   part: bundled cues, verbs, nouns, icons, navigation map
├─ voice_numbers.dart   part: number words, clock phrases, meridiem
├─ voice_models.dart    VoiceIntent, VoiceDraft, VoiceField, VoiceOption,
│                       VoiceAnalysis
└─ voice_text.dart      part: normalization, titles, costs, fuzzy similarity,
                        multi-capture splitting

lib/data/voice/speech_service.dart   injectable OS recognizer wrapper
lib/state/voice_providers.dart       voiceSpeechProvider, voiceEngineProvider
lib/state/voice_commit.dart          VoiceCommit extension on AppActions:
                                     writes + per-draft undo
lib/ui/sheets/voice_sheet.dart       live capture + review + commit state machine
lib/ui/sheets/voice_draft_card.dart  editable title, detail chips, alternatives
lib/ui/sheets/voice_field_sheet.dart inline editor for date/time/priority/etc.
lib/ui/widgets/voice_orb.dart        animated sound halo + thinking arc
```

`voice_engine.dart` is the only public file; the others are `part` files so the
engine is extended without exposing internals, and every file stays under 500
lines.

## Normalization

`normalizeSpoken` lowercases, removes wake words (`hey calyx`), filler (`um`,
`uh`), trailing politeness (`…please`), expands contractions, protects decimals
and clock colons, then rewrites spoken numbers and times:

- `four thirty` → `4:30`, `four oh five` → `4:05`
- `quarter past six` → `6:15`, `half past six` → `6:30`, `quarter to seven` → `6:45`
- `in twenty five minutes` → `in 25 minutes`
- `half an hour` → `30 minutes`
- `seven in the evening` → `7 pm`
- `tonight at eight` → `tonight at 8 pm`

## Intent scoring

Every signal adds to a per-intent score instead of short-circuiting on the first
keyword match. The best score wins; the runners-up become one-tap **“Also could
be”** chips. Confidence is the winning score minus a small penalty per rival, so
an ambiguous sentence never looks more certain than it is.

| Signal | Intent |
| --- | --- |
| fuzzy task match for `mark … done` / `i finished …` | complete |
| fuzzy done-task match for `reopen` / `uncheck` | reopen |
| fuzzy item match for `delete` / `cancel my …` | delete |
| `add a step X to Y` with a matching task | add step |
| `alarm`, `wake me` (not after `remind me`) | loud reminder |
| leading `remind me`, `alert me`, `notify me`, `remember to` | reminder |
| `countdown`, `days until`, `how long until` | countdown |
| `birthday`, `bday` (outside an alarm) | birthday |
| leading `log` / `track` / `record` or past-tense trackers | log entry / tracker |
| `open …` + a destination | navigation |
| event nouns, `schedule`/`book`, all-day, explicit ranges | event |
| imperative verbs, `i need to`, a dated action | task |
| a time with no action noun | reminder |
| `focus`, `pomodoro`, `deep work`, `timer` | focus / timer |

Times and dates are still parsed by the shared `parseNL` grammar, so typed
commands and voice agree. Voice adds the parts speech needs: relative offsets
(`in 5 minutes`), `for 45 minutes` durations, `from 3 to 5` ranges, spoken clock
words, and locations that are never confused with times.

## Alarms vs reminders vs tasks

- `remind me in 5 minutes to cook` → a **reminder** at 14:36 titled “Cook”.
  The offset can also come after the task (`remind me to cook in 5 minutes`).
- A reminder with **no time** stays on the card with “No time heard — pick one
  before saving” and never auto-adds.
- A reminder whose time has passed rolls to tomorrow.
- `Items.alert` stores a per-item `standard` | `loud` override; only reminders can
  be loud, and a spoken alarm is a loud reminder regardless of the global default.
- A bare action plus a clock time (`call mom at 5`) is a reminder so the time is
  not lost (tasks only store a date).

## Timers vs focus

- `set a timer for 10 minutes` or `10 minute timer to stretch` starts a plain
  countdown timer (a `FocusSession` with a `⏱` title) with the hover pill, pause,
  resume and completion alarm.
- `start focus 25 minutes on writing` starts a Deep Focus session.
- Sessions are restored from SQLite after a restart and re-anchored to the wall
  clock, so a timer keeps running while the app is closed.

## Logs, costs and backdating

- Tracker names are matched with token + Levenshtein similarity: `hair cut` →
  **Haircut**, `watered the plants` → **Water plants**.
- `for 25 dollars`, `cost 25`, `spent 40`, `paid 25 bucks` and `$25` are costs,
  only for log intents.
- `yesterday`, `two days ago`, `last week` backdate the entry.
- `log oil change` with no matching tracker creates the tracker with a guessed
  icon and target (car → 60 days, hair → 28, gym → 3, plants → 7).

## Commands with follow-ups

`mark the dishes done then email sam tomorrow` completes the task **and**
schedules the follow-up. The command card lists the follow-up as “Also task…”.

## Multi-capture

`splitUtterances` splits on explicit sequencing (`and then`, `then`, `and also`,
`after that`, `and add`) and on chained imperatives (`buy milk and pay rent`),
but not on shopping lists (`buy milk and eggs`). All drafts commit in one pass
with one Undo toast.

## Review and auto-add

- Every capture opens a **review card**: editable title, type chips, and detail
  chips for date, time, priority, repeat, place and cost. Tapping a chip opens a
  small Calyx-styled editor (relative-day strip, time presets, duration chips,
  priority, repeat).
- Auto-add is **off by default**. When enabled in Settings → Voice, only a
  confident, fully understood single create counts down (2–8 s, default 4 s);
  any edit, any tap, or **Review first** stops it. Reminders, alarms, ambiguous
  captures, multi-captures and commands always wait for a tap.
- Undo reverses every write from the capture in reverse order (including a timer
  or a newly created tracker).

## Privacy

- Android's `SpeechRecognizer` performs recognition; `voiceOnDevice` asks for the
  on-device model and falls back to the network recognizer only if the language
  pack is absent. The optional Whisper model runs fully offline.
- Calyx never records or stores audio. Only the text the user confirms is
  written to SQLite.
- `RECORD_AUDIO`, `INTERNET` and Bluetooth permissions are declared for the
  recognizer; no analytics or third-party speech service is involved.

## Tests

- `test/core/voice_engine_test.dart` — normalization (idempotent), every intent
  class, relative reminders, timers, ranges, locations, follow-ups, subtasks,
  confidence and rivals, multi-capture, corrections.
- `test/data/schedule_planner_test.dart` — per-item loud/standard overrides.
- `test/sheets/voice_sheet_test.dart` — fake microphone → review → DB write;
  auto-add countdown; “Review first”; timers; adding a step.
- `test/data/migration_test.dart` — schema and `alert` round-trip.
