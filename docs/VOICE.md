# VOICE.md — voice capture architecture

Voice input is a first-class capture surface in Calyx, not a dictation field. A
sentence can create an event, task, reminder, loud alarm, birthday, countdown,
log entry, tracker, page, focus session, navigation command, or a batch of
several of those.

## Entry points

| Surface | Wiring |
| --- | --- |
| Home command pill | mic button → `SheetRoute(kind: SheetKind.voice)` |
| Command bar | mic button + “Voice capture” quick action |
| Settings → Voice → Speak | `VoiceSection` |
| Home-screen widget `Calyx · Voice` | `VoiceWidgetProvider` → `CALYX_WIDGET_ACTION=open_voice` → `AppShell._handleWidgetAction` → voice sheet with `quick: true` |

The sheet starts listening immediately. `speech_to_text` owns the microphone
and permission request; Calyx only receives transcripts.

## Layers

```
lib/core/voice/
├─ voice_lexicon.dart   bundled semantic model: cues, verbs, event nouns,
│                       tracker icon/target hints, navigation map
├─ voice_models.dart    VoiceIntent, VoiceDraft, VoiceOption, VoiceAnalysis
├─ voice_text.dart      normalization, spoken times, fuzzy matching, costs,
│                       title cleanup, multi-capture splitting
└─ voice_engine.dart    intent detection, type inference, alarm correction,
                        fuzzy tracker/item selection, alternatives

lib/data/voice/speech_service.dart   injectable OS recognizer wrapper
lib/state/voice_providers.dart       voiceSpeechProvider, voiceEngineProvider
lib/ui/sheets/voice_sheet.dart       live capture + review + commit state machine
lib/ui/sheets/voice_draft_card.dart  confidence card, type chips, alternatives
lib/ui/widgets/voice_orb.dart        animated sound halo + thinking arc
```

## Normalization

`normalizeSpoken` lowercases, removes wake words (`hey calyx`), filler (`um`,
`uh`, `please`), expands contractions, protects decimals and clock colons,
then rewrites spoken numbers and times:

- `four thirty` → `4:30`
- `quarter past six` → `6:15`, `half past six` → `6:30`, `quarter to seven` → `6:45`
- `in twenty minutes` → `in 20 minutes`
- `half an hour` → `30 minutes`
- `seven in the evening` → `7 pm`
- `tonight at eight` → `tonight at 8 pm`

The existing `parseNL` grammar then extracts dates, times, repeats, priority,
location and notes. Voice adds the parts speech needs on top.

## Intent rules

1. `cancel` / `undo` are exact commands.
2. New page, focus and navigation are recognized by explicit markers.
3. `mark … done`, `i finished …`, `check off …` complete a fuzzy-matched open task.
4. `reopen`, `uncheck` reopen a done task; `delete …` tombstones a fuzzy match.
5. `alarm`, `wake me`, `wake me up` → **loud** reminder (`alert: 'loud'`).
6. `remind me`, `reminder`, `alert me`, `notify me` → standard reminder.
7. `countdown`, `days until` and birthday language are explicit.
8. A leading `log` / `track` / `record` always targets a tracker.
9. Past-tense log verbs (`i got`, `watered`, `spent`, `filled`, `took`…) fuzzy-match
   an existing tracker; an explicit unknown tracker is created.
10. Event nouns (`meeting`, `dentist`, `lunch with`, `appointment`, `flight`…)
    become events; action verbs (`buy`, `pay`, `call`, `clean`…) become tasks.
11. An action verb plus a clock time becomes a reminder so the time is not lost
    (tasks only store a date). `buy`/`order`/`pay`-type verbs stay tasks.
12. Otherwise a date → task, a time → reminder, nothing → task.

## Alarms vs reminders

`Items.alert` (schema v4) stores a per-item `standard` | `loud` override. The
planner (`isLoudAlert`) uses it before the global preference:

```dart
item.alert == 'loud' || (item.alert == null && prefs.alarm == 'loud')
```

Only reminders can be loud. A spoken alarm is scheduled through the `alarm`
package, loops `assets/audio/alarm.wav`, uses a full-screen intent, and opens
`AlarmRingScreen`. A spoken reminder stays a normal notification even if the
global default is loud. The composer exposes the same three-way choice
(App default / Standard / Loud alarm), and the item sheet shows it.

## Logs, costs and backdating

- Tracker names are matched with token + Levenshtein similarity, so
  `hair cut` → **Haircut**, `watered the plants` → **Water plants**, and
  `filled up the car` → **Car wash** (or its best match).
- `for 25 dollars`, `cost 25`, `spent 40`, `paid 25 bucks` and `$25` are parsed
  as costs only for log intents.
- `yesterday`, `two days ago`, `last week` backdate the entry.
- `log oil change` with no matching tracker creates the tracker with a guessed
  icon and sensible target (oil → car → 60 days, hair → 28, gym → 3, plants → 7).

## Multi-capture

`splitUtterances` splits on explicit sequencing (`and then`, `then`, `and also`,
`also`, `plus`, `and add`) and on chained imperatives (`buy milk and pay rent`),
but not on shopping lists (`buy milk and eggs`). All drafts are committed in one
pass with one Undo toast.

## Review and auto-add

- A high-confidence single capture auto-adds after a 1-second animated
  countdown; **Review first** cancels it.
- Low confidence, multiple captures, fuzzy command matches, or an invalid draft
  stay on the review card.
- The title is editable, type chips reinterpret Event/Task/Reminder/Alarm/
  Birthday/Countdown, and alternate trackers or items appear as one-tap chips.
- Undo reverses every write from the capture in reverse order.
- Settings → Voice can turn auto-add off and prefer on-device recognition.

## Privacy

- Android's `SpeechRecognizer` performs recognition. `voiceOnDevice` asks for
  the on-device model; Android falls back to the network recognizer if the
  language pack is absent.
- Calyx never records or stores audio. Only the final text the user confirms is
  written to SQLite.
- `RECORD_AUDIO`, `INTERNET`, and Bluetooth permissions are declared for the
  recognizer; no analytics or third-party speech service is involved.

## Tests

- `test/core/voice_engine_test.dart` — normalization, spoken times, every
  intent class, fuzzy logs, costs, backdating, alarms, multi-capture.
- `test/data/schedule_planner_test.dart` — per-item loud/standard overrides.
- `test/sheets/voice_sheet_test.dart` — fake microphone → review → DB write, and
  auto-add without a tap.
- `test/data/migration_test.dart` — schema v4 and `alert` round-trip.
