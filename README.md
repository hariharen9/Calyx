# Calyx

Calyx is a local-first personal tracker for Android: a calendar, tasks,
reminders, birthdays, countdowns and "days since" logs behind one command bar,
with four switchable themes. Data lives on the phone; cloud sync is optional
and off by default; there is no analytics and no telemetry.

The visual source of truth is `reference/reference-ui.html`, an immutable copy
of the design mockup. `PLAN.md` is the specification this build follows.

## Versions (pinned at Phase 1)

| Tool | Version |
| --- | --- |
| Flutter | 3.47.0 (stable, framework 4cf2416426) |
| Dart | 3.13.0 |
| Java/JDK | 17 (Android Gradle Plugin / core library desugaring) |
| minSdk | 26 |

`.fvmrc` records the same version for FVM users.

## Packages

Direct dependencies (section 2 of `PLAN.md`), added with `flutter pub add` and
locked in `pubspec.lock`:

- `flutter_riverpod` — state management (`Notifier`, `AsyncNotifier`,
  `StreamProvider`, no code generation).
- `path_drawing` — parses the mock's SVG path data for the custom icons.
- `clock` — every date and time read comes from `clock.now()` so tests freeze
  the clock instead of the app simulating it.
- `uuid` — v4 ids for every row.
- `shared_preferences` — UI preferences (one JSON string under `calyx.prefs`)
  and the device id (`calyx.deviceId`).
- Dev: `flutter_test`, `flutter_lints` (strict casts/inference/raw types),
  `mocktail`.

Later phases add `drift`, notifications, alarms, Firebase and file/share
packages exactly as `PLAN.md` lists them. Nothing outside that list is used.

## Fonts

The four themes use bundled static TTFs in `assets/fonts/` (Outfit, Figtree,
Anton, Archivo, Fredoka, Nunito, Geist, Geist Mono), all SIL OFL with their
license texts in `assets/fonts/LICENSES/`. `tool/fetch_fonts.ps1` downloads the
upstream variable fonts and `tool/instance_fonts.py` instantiates each weight.

## Running and testing

```sh
flutter pub get
flutter analyze
flutter test
flutter run                      # on a connected Android device
flutter build apk --release --split-per-abi
```

The release build is signed with a local keystore through
`android/key.properties` (gitignored; copy `android/key.properties.example`).

## Data, back-up and alerts

- Everything is stored in SQLite (`drift`), including tombstones so undo and a
  later sync can tell a deletion from a missing row.
- Settings → Your data exports a JSON backup and an `.ics` calendar through the
  Android share sheet, and imports both back. Imports ask for confirmation and
  can be undone.
- Demo data is optional (Settings → Demo data); a fresh install starts empty.
- Reminders, events, tasks and birthdays are scheduled as local notifications
  with exact alarms. Loud reminders use the `alarm` package with a looping
  bundled tone, a full-screen ring screen, snooze and dismiss.
- A daily `workmanager` task re-plans the 45-day alert window.

See `docs/PARITY.md` for the visual and device checks and `docs/ACTION_MAP.md`
for the action coverage.

## Tests

```sh
flutter analyze
flutter test                       # unit, repository and widget tests
flutter test integration_test      # end-to-end flow on a device/emulator
```

## Privacy

No servers of our own, no analytics, no crash reporting. Everything stays on
the phone unless you choose to sign in and turn sync on.

## License

MIT — see `LICENSE`.
