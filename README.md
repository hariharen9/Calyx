<div align="center">

<img src="assets/images/main-icon-leaf.png" width="96" alt="Calyx logo" />

# Calyx

**Your whole day, local-first — calendar, tasks, reminders, birthdays, countdowns, and "days since" logs behind one intelligent command bar.**

[![License: Apache 2.0](https://img.shields.io/badge/License-Apache%202.0-2D6A4F.svg)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-3.47.0-02569B.svg)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.13.0-0175C2.svg)](https://dart.dev)
[![Platform: Android](<https://img.shields.io/badge/Platform-Android%208.0%2B%20(API%2026)-3DDC84.svg>)](https://www.android.com)
[![Local-First](https://img.shields.io/badge/Privacy-Local--First%20%C2%B7%20Zero%20Telemetry-1B4332.svg)](#privacy--foss-promise)

</div>

---

Most productivity apps force a choice: bloated cloud subscriptions that mine your schedule, or bare-bones checklists that fall apart the moment you need a calendar, a reminder alarm, or a habit log.

**Calyx** brings your entire personal timeline into one fast, crafted, **100% open-source** Android app — powered by a local SQLite database, a natural-language command bar, four expressive themes, and **zero tracking**.

---

## Why Calyx?

- **Local-first by default.** Every event, task, subtask, reminder, birthday, countdown, and maintenance log lives on your device in SQLite (`drift`). Works offline everywhere.
- **Zero telemetry. Ever.** No analytics, no crash-reporting SDKs, no ad trackers, no proprietary servers.
- **Optional BYO cloud sync.** Sign in with Email or Google to sync across devices using your own Firebase project — or omit `google-services.json` completely for a pure offline FOSS build.
- **Four completely distinct themes.** Switch between **Calm**, **Focus**, **Editorial**, and **Friendly** — changing typography, shapes, borders, density, and custom theme-aware toasts on the fly.
- **Portable data.** Export and import your full backup as **JSON** or standard **`.ics` calendars** anytime via the Android share sheet.

---

## What's Inside

### 1. Interactive Home & "Today at a Glance"

- **Fluid Timeline Scrubbing:** Drag across the _Today at a glance_ bar to inspect past events, upcoming blocks, reminder ticks, and free gaps down to 5-minute precision with subtle haptic feedback.
- **Due Today & Subtasks:** Complete tasks and check off subtasks directly from Home with instant undo toasts.
- **Live Strips:** Quick-log your top _Days since_ trackers with one tap, and watch upcoming _Counting down_ cards (including birthdays!).

### 2. Intelligent Natural-Language Command Bar

Tap the sparkle FAB anywhere (or press `Search`) to type naturally — no rigid syntax required:

| What you type                               | What Calyx understands                                     |
| ------------------------------------------- | ---------------------------------------------------------- |
| `dentist next tue 4pm`                      | Calendar event on next Tuesday at 16:00                    |
| `Mom's birthday dec 20`                     | Yearly all-day birthday on Calendar **and** live Countdown |
| `pay rent fri !high`                        | High-priority task due Friday                              |
| `stretch in 20m`                            | Reminder 20 minutes from now                               |
| `standup every weekday 9:30`                | Recurring weekday event                                    |
| `lunch @Cafe 12:30 for 45m // bring laptop` | Event with location, 45m duration, and notes               |
| `days until Japan trip dec 25`              | Live countdown card                                        |
| `log haircut`                               | Logs an entry on your _Haircut_ tracker                    |
| `9am ist in new york` or `12 * 3 + 4`       | Instant inline timezone converter & calculator             |

### 3. Polished Calendar (Month · Week · Agenda)

- **Month View:** Clean 6×7 grid with swipe-to-change-month, color-coded priority/category dots, overflow counts, and a detailed day breakdown below.
- **Week View:** 7-day interactive strip, all-day chips, multi-column overlap layout, live current-time badge, and tap-any-hour scheduling.
- **Agenda View:** Filterable stream (`All`, `Events`, `Tasks`, `Reminders`) with live counts, month dividers, and relative day badges.

### 4. Tasks with Prominent, Inline Subtasks

- Open tasks display their **subtasks directly on the task card** with a live progress pill (`2/3`) and inline completion bar.
- Check off subtasks directly from the Tasks tab or Home, reorder/add/remove steps in the task detail sheet, and enjoy smooth strikethrough + collapse animations with instant **Undo**.

### 5. Track: "Days Since" & "Days Until"

- **Days Since:** Track recurring life/maintenance intervals (haircuts, water filters, car washes, workouts) with adaptive averages, due ratios, and cost/note logging.
- **Days Until:** Live hero countdown (`days · hours · minutes · seconds`) plus automatic integration of your **Birthdays** with next-year rollover.

### 6. Exact Alarms & Loud Reminders

- Local notifications planned over a rolling 45-day window via `workmanager` and exact alarms.
- Optional **Loud Alarm** mode (`alarm`) with a looping tone, full-screen ring view, snooze, and dismiss — plus a built-in **Notification Health** sheet to check exact alarms, notification permissions, and battery optimization.

---

## Privacy & FOSS Promise

| Principle              | How Calyx Implements It                                                                                              |
| ---------------------- | -------------------------------------------------------------------------------------------------------------------- |
| **No Telemetry**       | Zero analytics, zero ad SDKs, zero third-party trackers in `pubspec.yaml`                                            |
| **Offline-First**      | SQLite (`drift`) with tombstone tracking for safe Undo & conflict-free sync                                          |
| **Optional Firebase**  | `android/app/google-services.json` is optional — Gradle skips the `google-services` plugin automatically when absent |
| **Open Data Formats**  | Full JSON backup/restore and standard `.ics` (`VEVENT` / `VTODO`) import & export                                    |
| **Permissive License** | Licensed under **Apache License 2.0**                                                                                |

---

## Building from Source

### Prerequisites

- **Flutter** `3.47.0` (pinned in [`.fvmrc`](.fvmrc))
- **Dart** `3.13.0`
- **JDK** `17`
- **Android SDK** (`minSdk 26`)

### 1. Pure FOSS Build (No Firebase Required)

If `android/app/google-services.json` is not present, Calyx builds cleanly as a pure offline app:

```sh
git clone https://github.com/hariharen9/Calyx.git
cd Calyx
flutter pub get
flutter analyze
flutter test
flutter run
```

To build release APKs:

```sh
flutter build apk --release --split-per-abi
```

_(Signing reads `android/key.properties` if present; otherwise it falls back to the debug keystore.)_

### 2. Optional Firebase Sync Setup

To enable optional Email / Google Sign-In and Firestore sync on your own build:

1. Create a Firebase project and register Android package `app.calyx.tracker` with your keystore's SHA-1 & SHA-256 fingerprints.
2. Enable **Email/Password** and **Google** under _Authentication → Sign-in method_, and deploy `firestore.rules`.
3. Place your downloaded `google-services.json` at `android/app/google-services.json`.
4. Rebuild (`flutter clean && flutter pub get && flutter run`).

---

## Tech Stack & Architecture

- **State Management:** `flutter_riverpod` (`Notifier`, `AsyncNotifier`, `StreamProvider` — no codegen)
- **Database:** `drift` (SQLite with schema migrations and tombstones)
- **Time & Determinism:** `clock` (`clock.now()` everywhere so the entire test suite runs deterministically)
- **Design System:** Custom token engine (`CalyxTokens`, `CalyxText`) with bundled SIL OFL fonts (`Outfit`, `Figtree`, `Anton`, `Archivo`, `Fredoka`, `Nunito`, `Geist`, `Geist Mono`) and SVG path icons (`path_drawing`)
- **Scheduling:** `flutter_local_notifications`, `alarm`, `workmanager`, `timezone`

---

## Contributing

Contributions are warmly welcomed! Whether it's fixing a bug, improving natural-language parsing, adding tests, or polishing UI details:

1. Read [CONTRIBUTING.md](CONTRIBUTING.md) and our [Code of Conduct](CODE_OF_CONDUCT.md).
2. Fork the repo and create a branch (`feat/...` or `fix/...`).
3. Ensure `flutter analyze` and `flutter test` pass cleanly.
4. Open a Pull Request!

For security or privacy concerns, see [SECURITY.md](SECURITY.md).

---

## License

Copyright © 2026 **Hariharen** ([hariharen.space](https://hariharen.space)).
Licensed under the **Apache License, Version 2.0** — see [LICENSE](LICENSE) for full details.
