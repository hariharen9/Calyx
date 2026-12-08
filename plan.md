# PLAN.md — Calyx (Flutter, Android, FOSS)

## 1. PROJECT OVERVIEW & CONSTRAINTS

**Summary.** Calyx is a local-first, native Android personal tracker (Flutter) that unifies a calendar, tasks, reminders, birthdays, countdowns and "days since" logs behind one natural-language command bar, with four switchable themes. Data lives in an on-device SQLite database; optional Google/email sign-in turns on Firebase backup and sync, and reminders and alarms fire natively. It ships only as a sideloaded release APK, so there is no store or backend of our own.

**Strict guardrails for the coding agent**

1. **Source of truth.** Copy `Calyx_mock.html` to `reference/reference-ui.html` and never edit it. Every visual decision (color, font, size, spacing, radius, shadow, easing, duration, copy text) comes from that file. When this plan and the HTML disagree on anything visual, the HTML wins.
2. **Pixel parity.** Port every CSS value literally: 1 CSS px = 1 Flutter logical px. Port all four theme token sets (`calm`, `editorial`, `friendly`, `focus`) 1:1, including fonts, font weights, `letter-spacing` (em × fontSize), line-height, `--r-*` radii, border widths, the shadow lists and every `color-mix()`.
   - `color-mix(in srgb, X p%, transparent)` becomes `X.withValues(alpha: p/100)`.
   - `color-mix(in srgb, X p%, Y)` becomes `Color.lerp(Y, X, p/100)`.
   - Use only the layout of the mock's `max-width: 540px` mode. There is no phone bezel, fake status bar or dynamic island in the app.
3. **No Material look.** Do not use `AppBar`, `ListTile`, `FloatingActionButton`, `BottomNavigationBar`, `Switch`, `Card`, `Chip`, `InkWell` ripples, default `TextField` decoration or default dialogs. Build custom widgets from the tokens. The only allowed Material surfaces are `showDatePicker` and `showTimePicker`, themed from the tokens.
4. **No dummy data.** Remove 100% of hardcoded data and all simulated-clock logic (`BASE`, `NOW`, `tick`). The app reads the real clock and the real database. The mock's seed becomes the optional "Demo data" feature (see section 6).
5. **Code quality.** Keep every file under 500 lines and split before you hit it. Write complete, runnable code with no `TODO`, no stubs and no `throw UnimplementedError`. Every screen has real loading, empty and error states drawn in the mock's own components.
6. **Do not invent UI.** The only UI allowed beyond the mock is the five additions in section 3.K. They must be built from existing mock components and tokens.
7. **Dependencies.** Use only the packages listed in section 2. Add each with `flutter pub add <pkg>` and commit `pubspec.lock`. Do not add anything else without a written reason in `README.md`.
8. **Local-first.** The app must be fully usable with no network, no account and no Firebase config. Firebase code paths load only after opt-in and never crash a build or run that lacks `google-services.json`.
9. **Zero telemetry.** Do not add analytics, crash reporting or network calls other than Firebase sync after opt-in.
10. **Assumptions (defaults not in the mock; keep them as named constants in `lib/core/constants.dart`).**
    - Events alert 10 minutes before the start. All-day events do not alert.
    - Tasks with a due date alert at 09:00 on the due day if not done.
    - Birthdays alert at 09:00 on the day.
    - Reminders alert at their time, in the style of the global Settings "Default reminder style" (standard or loud) at scheduling time.
    - Notification horizon is 45 days. The pending cap is 120 scheduled notifications, of which at most 30 are loud alarms.
    - The app is English-only.
    - Android only (minSdk 26). There is no iOS folder.

## 2. TECH STACK (PINNED & OPINIONATED)

- **Framework.** Flutter stable (Dart 3, null-safe, Material 3 disabled in practice because widgets are custom). At the start of Phase 1, run `flutter --version`, write the exact versions into `README.md` and `.fvmrc`, and never upgrade mid-project.
- **Targets.** `flutter create --platforms=android --org app.calyx --project-name calyx .`, application id `app.calyx.tracker`, minSdk 26, targetSdk and compileSdk from Flutter defaults, core library desugaring enabled. Release is `flutter build apk --release --split-per-abi`, signed with a local keystore via `android/key.properties` (gitignored; commit `key.properties.example`).
- **State management.** `flutter_riverpod` using `Notifier`, `AsyncNotifier` and `StreamProvider`, without code generation.
- **Navigation.** Plain `Navigator` with custom `PageRouteBuilder`s and one in-shell overlay host. Do not use `go_router`. The mock's pages are overlays (log page, settings) and bottom sheets, not routes.
- **Local DB.** `drift` with `drift_flutter` (bundles SQLite) and `path_provider`. Dev dependencies: `drift_dev`, `build_runner`. Open the DB with `shareAcrossIsolates: true` so background notification actions can use it.
- **Preferences.** `shared_preferences` for UI prefs (theme, hours format, week start, haptics, reduce motion, density, alarm style, snooze minutes, welcome seen, sync opt-in, device id). Keep this in one JSON string under the key `calyx.prefs`, plus the key `calyx.deviceId`.
- **IDs and time.** `uuid` (v4) for all row ids, `clock` for testable `clock.now()`, `timezone` and `flutter_timezone` for scheduling. Write date helpers by hand (no `intl`).
- **Fonts (bundled, never fetched at runtime).** Put static TTFs in `assets/fonts/` and declare them in `pubspec.yaml` with correct weights. All are SIL OFL; ship their license texts in `assets/fonts/LICENSES/`.
  - calm: Outfit (300, 400, 500, 600) and Figtree (400, 500, 600, 700).
  - editorial: Anton (400) and Archivo (400, 500, 600, 700, 800).
  - friendly: Fredoka (400, 500, 600, 700) and Nunito (500, 600, 700, 800).
  - focus: Geist (400, 500, 600, 700) and Geist Mono (400, 500, 600).
  - Use `FontFeature.tabularFigures()` wherever the mock uses `tabular-nums`. For every display style, use `TextStyle(height: <css unitless line-height>, leadingDistribution: TextLeadingDistribution.even)` so sub-1.0 line heights match CSS half-leading. Read the exact weights and sizes from each theme's CSS.
- **Icons.** `path_drawing` (`parseSvgPathData`). Copy every path string verbatim from the mock's `ICONS` object into `lib/core/icons/icon_paths.dart`. Convert any `rect` or `circle` primitives into path data. Paint them in a `CustomPainter` that reads the theme's icon stroke width and line cap (editorial uses square caps). Do not use `flutter_svg` and do not use `Icons.*`.
- **Haptics.** Built-in `HapticFeedback` plus `vibration` for numeric and pattern buzzes, mapped as in section 6.
- **Native notifications.** `flutter_local_notifications` (`zonedSchedule`, `AndroidScheduleMode.exactAllowWhileIdle`, action buttons, background response handler), with `timezone` and `flutter_timezone`.
- **Native alarms (loud mode).** The `alarm` package (full-screen intent, looping audio, vibration, reboot rescheduling). Follow its README for the exact manifest and Gradle entries. Bundle a self-made `assets/audio/alarm.wav` produced by `tool/gen_alarm_tone.dart` (two-tone beep, licensed MIT).
- **Permissions and background.** `permission_handler` (battery optimization, notifications) and `workmanager` (a daily schedule refresh).
- **Files.** `file_picker` (import), `share_plus` (export through the Android share sheet), `icalendar_parser` (.ics import). Write .ics export by hand.
- **Firebase (opt-in only).** `firebase_core`, `firebase_auth`, `google_sign_in`, `cloud_firestore`. Initialize natively with `Firebase.initializeApp()` and no `firebase_options.dart`.
  - Apply the `com.google.gms.google-services` Gradle plugin only if `android/app/google-services.json` exists, so FOSS builds work without Firebase.
  - Disable Firestore persistence (`Settings(persistenceEnabled: false)`). SQLite is the source of truth.
- **Dev tooling.** `flutter_lints` with strict casts, strict inference and strict raw types in `analysis_options.yaml`; `mocktail`; `flutter_test` and `integration_test`; `flutter_native_splash` (background is the calm theme background); `flutter_launcher_icons` (adaptive icon: the mock's hourglass glyph on the calm accent color).
- **License.** MIT.
- **CI.** `.github/workflows/build.yml` runs `flutter analyze`, `flutter test` and a debug APK build, and uploads the APK as an artifact.

## 3. UI-TO-FEATURE MAPPING (REVERSE-ENGINEERED FROM HTML)

**Rule for completeness.** Run `grep -o 'data-act="[^"]*"' reference/reference-ui.html | sort -u` and make sure every action name has a matching handler in `lib/ui/**` or `lib/state/**`. Add the list to `docs/ACTION_MAP.md` with the handler for each. Phase 3 is not done until the file is complete.

**A. App shell**
- Edge-to-edge window. The phone frame, fake status bar and island are removed. The real status bar and nav bar are transparent. `SystemUiOverlayStyle` icon brightness follows the theme's `bg` luminance. All paddings that account for the mock's status area become `MediaQuery.padding`.
- Main view: `#view` padding `4px 16px 150px`, scrollable, scrollbars hidden.
- Dock (floating pill): left and right 12, bottom 14 plus the bottom inset. It has four tabs (Home, Calendar, Tasks, Track) with a sliding spring indicator, plus the round FAB (plus icon) that opens the composer.
- Quick-add bar above the dock opens the command bar.
- Toast host: spring-in toast with optional Undo, positioned as in the mock (higher on the Tasks tab).
- Tab change: crossfade plus the `.stg` staggered rise (`translateY 14→0`, opacity, `.55s`, `i * 55ms`), replayed only on tab navigation.
- Android back button: closes the command bar, then the top sheet, then a page (settings or log), then returns to Home from another tab, then exits.

**B. Home**
- Greeting header with today's date and the Settings gear (opens the Settings page).
- Hero card: "Happening now / Up next" built from `curNext()`, with the ring (r = 44, stroke 7) and a time-left readout. It ticks every second through a dedicated `clockTickProvider`, and only the hero, countdown numbers and "free time left" rebuild per tick.
- "Free time left today" glance: `freeLeft()` formatted with `dur()`.
- Today timeline (`itemsOn(today)`), with rows tappable to open the item sheet.
- Days-since strip: top five logs by due ratio. Tap opens the log page.
- Countdown strip: the next countdowns, with live parts (days, hours, minutes, seconds) from `cdParts()`.
- Empty states use the mock's `emptyBox` copy verbatim.

**C. Calendar**
- Segmented control Month, Week, Agenda. The thumb animates and the content swaps after the 190 ms delay, as in the mock.
- Month grid: cell height 54 (48 in compact density), event dots from `dotsFor()`, a selected-day state and a today state. Header with prev and next chevrons and month label. Tapping a day shows that day's list below.
- Week view: `layoutCols()` overlap layout, hour grid, a now-line, and the week start from prefs (Mon, Sun or Sat).
- Agenda view: grouped by day with the mock's day labels.
- All three read `itemsOn(key)` over the full item list.

**D. Tasks**
- Four filter tabs, as in the mock, driven by `taskGroups()`.
- Task row: custom checkbox with the stroke-draw animation, an animated strikethrough, a priority marker, and a collapsing exit animation of 0.38 s when moved between groups.
- Subtasks: expand/collapse, toggle and add. Persist through `ItemsRepo.setSubs`.
- Toggling done is optimistic and shows an Undo toast.

**E. Track**
- Segmented control Since / Until.
- Since grid: one card per log with the day count, count-up animation (800 ms ease-out cubic), a progress bar from `logStats()` and a "Due today" state. Tap opens the log page. A final dashed "add" card opens the composer's log mode.
- Until list: countdown cards with live parts. Tap opens the countdown sheet. Add button opens the countdown sheet in create mode.
- Log page (slides in from the right, 0.5 s): hero stat, stats (average gap, last-30-days count, total cost), occurrence history, "Log it today" button, "Log for another day" opening the backdate sheet, a per-entry menu (edit cost or note, delete), rename and delete log. The last entry of a log cannot be deleted; show the mock's toast.

**F. Command bar**
- Opens from the quick-add bar. Keyboard opens with focus and inserts viewInsets padding.
- As the user types, run `tryMath()` first (calculator, unit conversion, "days until", time-zone conversion). If it returns a result, show it as a big and small result card.
- Otherwise run `parseNL()` and show a preview card with the parsed type, title, date and time, plus these actions: "Add [type]", and if the text matches a log name or starts with "log", "Log it". Commit goes through the same repository code as the composer.
- Example chips from the mock's `EXAMPLES` fill the field when tapped.

**G. Composer sheet**
- Type segmented control: Event, Task, Reminder, Birthday (the mock also has log creation; port exactly).
- Fields appear and disappear per type, as in the mock: title, date, all-day toggle, start, end, repeat select (None, Daily, Weekdays, Weekly, Monthly, Yearly, Custom with unit and interval), location, notes, priority (tasks), color picker (five swatches, `k` 1–5), and the Alert row for reminders showing the current default style.
- Save validates (empty title shakes the field; missing date shows the mock's toast), writes through `ItemsRepo.upsert`, closes the sheet, toasts with Undo, and triggers `NotificationScheduler.rebuild()`.
- The sheet drags to dismiss past 110 px.
- Edit mode: opened from the item sheet. It adds a Delete button (delete series for repeating items) with Undo.

**H. Item sheet (detail view)**
- Read-only detail for any item with Edit, Delete and, for tasks, a Done toggle. Repeating items show `repLabel()`.

**I. Countdown sheet, backdate sheet and log menu sheet**
- Create, edit and delete countdowns (title, date, emoji). Backdate sheet picks a past date and optional cost and note. Log menu sheet holds the per-entry actions. All use the mock's `.sheet` styles.

**J. Settings page**
- Appearance: theme tiles for the four themes (each tile renders with its own tokens through `TokenScope`). The tap point drives the circular theme-reveal transition (see `lib/ui/transitions/theme_reveal.dart`).
- Preferences: time format (12h/24h), week start, haptics, reduce motion, density (comfortable/compact), default reminder style (standard/loud), snooze length. Each persists and re-renders immediately. The reminder style and snooze changes call `NotificationScheduler.rebuild()`.
- Notification health row: opens the Notification Health sheet (K.3).
- Your data: Backup (export JSON through the share sheet, import JSON with confirmation), Calendar file (export .ics, import .ics), Demo data (load), Clear all data (immediate with Undo toast).
- About: text changes per K.5. "Replay welcome" resets `seen`.

**K. The only permitted additions (use mock components and tokens)**
1. **Account and sync section** in the Settings page, placed above "Your data", using `.ssec`, `.srow`, `.addbtn`, `.tg` styles. Rows depend on state:
   - Firebase unavailable: one row with small text "Cloud sync isn't set up in this build."
   - Signed out: a row "Sync and backup" with small text "Optional. Your data stays on this phone unless you sign in." and an `addbtn` "Sign in".
   - Signed in: a row with the account name or email and small text "Signed in with Google" or "Signed in with email" plus a "Sign out" button; a row "Sync" with the last-synced text and a toggle; a row "Sync now"; and a "Delete cloud data" row styled like "Clear all data".
2. **Sign-in sheet** using `.sheet`, `.inp`, `.btn`, `.btn.sec` and the small segmented control: header "Sign in" with small text "Back up and sync across your devices"; button "Continue with Google"; a divider; email and password fields; a segmented control "Sign in / Create account"; the primary email button; and a "Forgot password" `addbtn`. Failed fields use the `.inp.err` shake.
3. **Notification Health sheet**, replacing the mock's single toast, with rows (use `.mrow` style) for Notifications, Exact alarms, Full-screen alarms and Battery optimization. Each shows OK or Needs fixing with a "Fix" button that opens the right system screen. When all pass, show the mock's "All good" toast text verbatim.
4. **Alarm ring screen**, shown full-screen when a loud alarm rings. It uses the hero card style: live dot, reminder title in display font, time, and two buttons ("Snooze" as `.btn.sec` and "Dismiss" as `.btn`). Snooze uses the snooze minutes from prefs.
5. **About text** in Settings becomes "Calyx {version}", "Local-first. Sync is optional and off by default.", "Zero telemetry."

## 4. EXACT DIRECTORY & FILE TREE

```
calyx/
├─ PLAN.md                                  — This specification, kept current
├─ README.md                                — Setup, versions, build steps
├─ LICENSE                                  — MIT license text
├─ pubspec.yaml                             — Dependencies, fonts, assets declared
├─ analysis_options.yaml                    — Strict lints, analyzer settings
├─ firestore.rules                          — Per-user Firestore security rules
├─ .fvmrc                                   — Pinned Flutter version record
├─ .gitignore                               — Ignores keystore, google-services.json
├─ .github/workflows/build.yml              — Analyze, test, build APK
├─ docs/
│  ├─ FIREBASE_SETUP.md                     — Manual Firebase project setup steps
│  ├─ ACTION_MAP.md                         — Every data-act and its handler
│  └─ PARITY.md                             — Pixel parity procedure and results
├─ reference/
│  └─ reference-ui.html                     — Immutable original mockup, visual truth
├─ tool/
│  ├─ gen_alarm_tone.dart                   — Generates alarm.wav beep tone
│  └─ parity/
│     ├─ capture_reference.mjs              — Playwright screenshots of mockup states
│     ├─ capture_flutter.dart               — Golden screenshots of Flutter states
│     └─ diff.py                            — Pixel diff report generator
├─ assets/
│  ├─ fonts/*.ttf                           — Bundled theme fonts, all weights
│  ├─ fonts/LICENSES/*.txt                  — Font OFL license texts
│  └─ audio/alarm.wav                       — Generated loud alarm sound
├─ android/
│  ├─ key.properties.example                — Release signing config template
│  └─ app/
│     ├─ build.gradle(.kts)                 — SDK, signing, conditional Firebase plugin
│     ├─ proguard-rules.pro                 — Keep rules for notification plugins
│     └─ src/main/AndroidManifest.xml       — Permissions, receivers, alarm service
├─ lib/
│  ├─ main.dart                             — Entry point, runs bootstrap
│  ├─ bootstrap.dart                        — Init DB, prefs, notifications, timezone
│  ├─ app.dart                              — MaterialApp shell, theme, back-button
│  ├─ core/
│  │  ├─ constants.dart                     — Named defaults from assumptions
│  │  ├─ haptics.dart                       — Buzz patterns and gating
│  │  ├─ theme/
│  │  │  ├─ tokens.dart                     — CalyxTokens fields mirroring CSS variables
│  │  │  ├─ themes.dart                     — Four theme token instances
│  │  │  ├─ token_scope.dart                — InheritedWidget overriding tokens locally
│  │  │  ├─ text_styles.dart                — Per-theme display and body styles
│  │  │  └─ motion.dart                     — Curves and durations from CSS
│  │  ├─ icons/
│  │  │  ├─ icon_paths.dart                 — Verbatim SVG path strings
│  │  │  └─ calyx_icon.dart                 — CustomPainter stroke icon widget
│  │  ├─ time/
│  │  │  ├─ date_utils.dart                 — ymd, parse, addD, diffD helpers
│  │  │  └─ formatters.dart                 — fmtT, dur, dayLabel, longDate
│  │  ├─ recurrence/
│  │  │  └─ recurrence.dart                 — Repeat model, occursOn, nextOcc
│  │  └─ nlp/
│  │     ├─ parse_nl.dart                   — Natural-language item parser port
│  │     ├─ try_math.dart                   — Calculator, units, dates, zones
│  │     └─ tz_table.dart                   — City and zone offset table
│  ├─ data/
│  │  ├─ db/
│  │  │  ├─ tables.dart                     — Drift table definitions
│  │  │  ├─ app_database.dart               — Database class and migrations
│  │  │  └─ app_database.g.dart             — Generated drift code
│  │  ├─ models/
│  │  │  ├─ item.dart                       — Event, task, reminder, birthday model
│  │  │  ├─ log_models.dart                 — LogDef and LogEntry models
│  │  │  ├─ countdown.dart                  — Countdown model
│  │  │  └─ prefs.dart                      — App preferences model
│  │  ├─ repos/
│  │  │  ├─ items_repo.dart                 — Item CRUD, undo, subtasks
│  │  │  ├─ logs_repo.dart                  — Log and entry CRUD
│  │  │  ├─ countdowns_repo.dart            — Countdown CRUD
│  │  │  ├─ prefs_repo.dart                 — Prefs load, save, stream
│  │  │  ├─ backup_service.dart             — JSON export and import
│  │  │  ├─ ics_service.dart                — iCalendar export and import
│  │  │  └─ demo_seeder.dart                — Relative-date demo data
│  │  ├─ notifications/
│  │  │  ├─ schedule_planner.dart           — Pure alert planning function
│  │  │  ├─ notification_service.dart       — Schedules local notifications
│  │  │  ├─ alarm_service.dart              — Loud alarm scheduling, ringing
│  │  │  ├─ permission_health.dart          — Permission and battery checks
│  │  │  └─ background_handlers.dart        — Snooze and Done actions
│  │  └─ sync/
│  │     ├─ firebase_bootstrap.dart         — Safe optional Firebase init
│  │     ├─ auth_service.dart               — Google and email sign-in
│  │     ├─ sync_mapper.dart                — Row to Firestore document mapping
│  │     └─ sync_service.dart               — Push, pull, merge, tombstones
│  ├─ domain/
│  │  ├─ queries.dart                       — itemsOn, curNext, freeLeft, dotsFor
│  │  ├─ log_stats.dart                     — Since, average gap, due ratio
│  │  ├─ countdown_parts.dart               — Live days-hours-minutes-seconds
│  │  ├─ task_groups.dart                   — Task tab grouping logic
│  │  └─ week_layout.dart                   — Overlapping event column layout
│  ├─ state/
│  │  ├─ providers.dart                     — Core repository and stream providers
│  │  ├─ clock_providers.dart               — Per-second and per-day ticks
│  │  ├─ nav_state.dart                     — Tab, page, sheet navigation state
│  │  ├─ toast_controller.dart              — Toast queue with undo
│  │  └─ composer_state.dart                — Composer and edit form state
│  └─ ui/
│     ├─ shell/
│     │  ├─ app_shell.dart                  — Tabs, overlays, dock host
│     │  ├─ dock.dart                       — Floating tab bar and FAB
│     │  ├─ quick_add_bar.dart              — Bar opening the command bar
│     │  ├─ toast_host.dart                 — Animated toast display
│     │  └─ welcome_screen.dart             — First-run theme picker overlay
│     ├─ widgets/
│     │  ├─ press.dart                      — Scale-on-press wrapper
│     │  ├─ surface_card.dart               — Themed card container
│     │  ├─ seg_control.dart                — Animated segmented control
│     │  ├─ check_box.dart                  — Stroke-draw custom checkbox
│     │  ├─ toggle_switch.dart              — Custom `.tg` toggle switch
│     │  ├─ field.dart                      — Styled `.inp` text field
│     │  ├─ picker_field.dart               — Date, time, select fields
│     │  ├─ item_row.dart                   — Timeline and agenda item row
│     │  ├─ task_row.dart                   — Task row with subtasks
│     │  ├─ empty_box.dart                  — Themed empty-state box
│     │  ├─ ring.dart                       — Hero progress ring painter
│     │  ├─ count_up.dart                   — Animated number counter
│     │  └─ stagger.dart                    — Staggered rise-in wrapper
│     ├─ screens/
│     │  ├─ home/home_screen.dart           — Home tab composition
│     │  ├─ home/hero_card.dart             — Now and next hero
│     │  ├─ home/glance_and_timeline.dart   — Free-time glance, today timeline
│     │  ├─ home/strips.dart                — Days-since and countdown strips
│     │  ├─ calendar/calendar_screen.dart   — Calendar tab and segmented control
│     │  ├─ calendar/month_view.dart        — Month grid with dots
│     │  ├─ calendar/week_view.dart         — Week grid with now-line
│     │  ├─ calendar/agenda_view.dart       — Grouped agenda list
│     │  ├─ tasks/tasks_screen.dart         — Task tabs and groups
│     │  ├─ track/track_screen.dart         — Since and Until switcher
│     │  ├─ track/since_grid.dart           — Log cards with progress
│     │  ├─ track/until_list.dart           — Countdown cards, live parts
│     │  ├─ track/log_page.dart             — Log detail, history, stats
│     │  └─ settings/
│     │     ├─ settings_page.dart           — Settings page layout
│     │     ├─ appearance_section.dart      — Theme tiles and preferences
│     │     ├─ data_section.dart            — Backup, ics, demo, clear
│     │     └─ account_sync_section.dart    — Account and sync rows
│     ├─ sheets/
│     │  ├─ sheet_host.dart                 — Draggable bottom sheet container
│     │  ├─ composer_sheet.dart             — Create and edit items
│     │  ├─ item_sheet.dart                 — Item detail view
│     │  ├─ countdown_sheet.dart            — Countdown create and edit
│     │  ├─ backdate_sheet.dart             — Log for another day
│     │  ├─ log_menu_sheet.dart             — Entry edit and delete
│     │  ├─ sign_in_sheet.dart              — Google and email sign-in
│     │  ├─ confirm_sheet.dart              — Replace-data confirmation sheet
│     │  └─ notification_health_sheet.dart  — Permission status and fixes
│     ├─ command_bar/
│     │  ├─ command_bar.dart                — Overlay with input and previews
│     │  └─ command_actions.dart            — Commit parsed result to repos
│     ├─ alarm/alarm_ring_screen.dart       — Full-screen ringing alarm UI
│     └─ transitions/theme_reveal.dart      — Circular theme change reveal
├─ test/
│  ├─ helpers/font_loader.dart              — Loads bundled fonts for goldens
│  ├─ helpers/fake_clock.dart               — Fixed 2026-10-14 14:30:30 clock
│  ├─ core/recurrence_test.dart             — Recurrence rule unit tests
│  ├─ core/parse_nl_test.dart               — Parser and math vectors
│  ├─ domain/queries_test.dart              — curNext, freeLeft, stats vectors
│  ├─ data/repos_test.dart                  — Drift in-memory repo tests
│  ├─ data/backup_ics_test.dart             — Backup and ics round trips
│  ├─ data/schedule_planner_test.dart       — Alert planning expectations
│  ├─ data/sync_merge_test.dart             — Last-write-wins merge tests
│  └─ goldens/                              — Per-theme screen golden images
└─ integration_test/app_flow_test.dart      — Add, complete, delete, restart flow
```

## 5. DATA MODELS & API CONTRACTS

There is no REST API. The contracts are (a) Drift tables, (b) repository interfaces, (c) Firestore documents, (d) the backup JSON file and (e) notification payloads. All dates are floating local strings exactly as in the mock: `yyyy-MM-dd` for dates and `HH:mm` for times. Day arithmetic must use UTC epoch-day numbers (`DateTime.utc(y,m,d)`), never local `DateTime` differences, to avoid DST errors.

### 5.1 Drift tables (`lib/data/db/tables.dart`)

```dart
mixin SyncCols on Table {
  IntColumn get createdAt => integer()();               // epoch ms UTC
  IntColumn get updatedAt => integer()();               // epoch ms UTC, set on every write
  IntColumn get deletedAt => integer().nullable()();    // tombstone
  BoolColumn get dirty => boolean().withDefault(const Constant(true))();
}

class Items extends Table with SyncCols {
  TextColumn get id => text()();                        // uuid v4
  TextColumn get type => text()();                      // event|task|reminder|birthday
  TextColumn get title => text()();
  TextColumn get date => text().nullable()();           // yyyy-MM-dd (null for undated task)
  TextColumn get start => text().nullable()();          // HH:mm
  TextColumn get end => text().nullable()();            // HH:mm
  BoolColumn get allDay => boolean().withDefault(const Constant(false))();
  IntColumn get k => integer().withDefault(const Constant(1))();       // color 1..5
  TextColumn get loc => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get repeatJson => text().nullable()();     // {"unit":"day|week|month|year","every":1,"days":[0..6]}
  TextColumn get pri => text().nullable()();            // high|med|low
  BoolColumn get done => boolean().withDefault(const Constant(false))();
  TextColumn get subsJson => text().withDefault(const Constant('[]'))(); // [{"t":"..","d":false}]
  @override Set<Column> get primaryKey => {id};
}

class LogDefs extends Table with SyncCols {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get icon => text()();                      // one of the mock's log icon keys
  IntColumn get target => integer()();                  // target gap in days, >= 1
  IntColumn get k => integer().withDefault(const Constant(1))();
  @override Set<Column> get primaryKey => {id};
}

class LogEntries extends Table with SyncCols {
  TextColumn get id => text()();
  TextColumn get logId => text()();                     // FK LogDefs.id
  TextColumn get d => text()();                         // yyyy-MM-dd
  RealColumn get cost => real().withDefault(const Constant(0))();
  TextColumn get note => text().withDefault(const Constant(''))();
  @override Set<Column> get primaryKey => {id};
}

class Countdowns extends Table with SyncCols {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get date => text()();                      // yyyy-MM-dd
  TextColumn get emoji => text()();
  TextColumn get created => text()();                   // yyyy-MM-dd, as in the mock
  @override Set<Column> get primaryKey => {id};
}

class SyncMeta extends Table {                          // key/value
  TextColumn get key => text()();                       // e.g. "pull.items", "uid"
  TextColumn get value => text()();
  @override Set<Column> get primaryKey => {key};
}
```

Create indexes on `Items.date`, `Items.type`, `LogEntries.logId` and `LogEntries.d`. Repositories hide rows with `deletedAt != null`. Schema version starts at 1 with a migration test.

### 5.2 Dart models (`lib/data/models/*`)

```dart
enum ItemType { event, task, reminder, birthday }
class Repeat { final String unit; final int every; final List<int> days; /* 0=Sun..6=Sat, only for week */ }
class Sub { final String t; final bool d; }
class Item {
  final String id; final ItemType type; final String title;
  final String? date, start, end, loc, notes, pri;
  final bool allDay, done; final int k; final Repeat? repeat; final List<Sub> subs;
  final int createdAt, updatedAt;
}
class LogDef { final String id, name, icon; final int target, k, createdAt, updatedAt; }
class LogEntry { final String id, logId, d, note; final double cost; final int createdAt, updatedAt; }
class Countdown { final String id, title, date, emoji, created; final int updatedAt; }
class Prefs {
  final String theme;          // calm|editorial|friendly|focus
  final String hour;           // 12h|24h  (default 24h)
  final int week;              // 1=Mon, 0=Sun, 6=Sat
  final bool haptics, reduce;
  final String density;        // comfortable|compact
  final String alarm;          // standard|loud
  final int snooze;            // minutes
  final bool seen;             // welcome shown
  final bool syncEnabled;
}
```

All models have `copyWith`, `==`, `hashCode`, `toJson` and `fromJson` (hand-written).

### 5.3 Repository interfaces

```dart
abstract class ItemsRepo {
  Stream<List<Item>> watchAll();
  Future<void> upsert(Item item);              // sets updatedAt, dirty = true
  Future<void> softDelete(String id);          // tombstone, dirty = true
  Future<void> restore(String id);             // clears tombstone (undo)
  Future<void> setDone(String id, bool done);
  Future<void> setSubs(String id, List<Sub> subs);
  Future<void> replaceAll(List<Item> items);   // import, demo, clear; tombstones the rest
}
abstract class LogsRepo {
  Stream<List<LogDef>> watchDefs();
  Stream<List<LogEntry>> watchEntries();
  Future<void> upsertDef(LogDef d);
  Future<void> deleteDef(String id);           // tombstones def and all its entries
  Future<void> addEntry(LogEntry e);
  Future<void> updateEntry(LogEntry e);
  Future<void> deleteEntry(String id);         // repo throws LastEntryError for the last live entry
  Future<void> restoreDef(String id);
  Future<void> restoreEntry(String id);
}
abstract class CountdownsRepo { /* watchAll, upsert, softDelete, restore, replaceAll */ }
abstract class PrefsRepo { Stream<Prefs> watch(); Prefs get current; Future<void> update(Prefs Function(Prefs) f); }
```

### 5.4 Backup file (`calyx-backup-YYYYMMDD.json`)

```json
{
  "app": "calyx",
  "version": 1,
  "exportedAt": "2026-10-14T14:30:30Z",
  "items": [ { "id": "…", "type": "event", "title": "Dentist visit", "date": "2026-10-14",
               "start": "13:00", "end": "14:00", "allDay": false, "k": 2, "loc": "Clinic",
               "notes": "", "repeat": null, "pri": null, "done": false, "subs": [] } ],
  "logs": [ { "id": "…", "name": "Haircut", "icon": "scissors", "target": 28, "k": 1,
              "entries": [ { "id": "…", "d": "2026-09-17", "cost": 25.0, "note": "" } ] } ],
  "countdowns": [ { "id": "…", "title": "Trip", "date": "2026-12-25", "emoji": "✈️", "created": "2026-10-01" } ],
  "prefs": { "theme": "calm", "hour": "24h", "week": 1, "haptics": true, "reduce": false,
             "density": "comfortable", "alarm": "standard", "snooze": 10 }
}
```

Import validates `app == "calyx"`, `version <= 1` and every field type. On any failure it shows a toast with the failing field and imports nothing. On success it replaces all data after the confirm sheet, as one DB transaction. Unknown extra fields are ignored. Prefs `seen` and `syncEnabled` are never imported.

### 5.5 iCalendar mapping (`ics_service.dart`)

- Event becomes `VEVENT` with floating `DTSTART`/`DTEND` (or `VALUE=DATE` when all day).
- Reminder becomes `VEVENT` with a 0-minute `VALARM`.
- Birthday becomes an all-day `VEVENT` with `RRULE:FREQ=YEARLY`.
- Task becomes `VTODO` with `DUE` and `PRIORITY` (high=1, med=5, low=9) and `STATUS:COMPLETED` when done.
- Repeat maps to `RRULE` (`FREQ`, `INTERVAL`, `BYDAY` for week days).
- Countdowns and logs are not exported.
- Import maps `VEVENT` to event (or birthday when yearly and all-day) and `VTODO` to task. Unsupported properties are ignored. Imported items get new ids.

### 5.6 Firestore (only after opt-in)

Path: `users/{uid}/items/{id}`, `users/{uid}/logs/{id}`, `users/{uid}/logEntries/{id}`, `users/{uid}/countdowns/{id}`.

```json
{
  "type": "event", "title": "Dentist visit", "date": "2026-10-14", "start": "13:00", "end": "14:00",
  "allDay": false, "k": 2, "loc": "Clinic", "notes": "", "repeat": {"unit":"week","every":1,"days":[1,3]},
  "pri": null, "done": false, "subs": [],
  "createdAt": 1791999999000, "updatedAt": 1791999999000, "deleted": false,
  "deviceId": "uuid", "serverUpdatedAt": "<server timestamp>"
}
```

`logEntries` documents carry `logId`, `d`, `cost`, `note`. Logs carry `name`, `icon`, `target`, `k`. Countdowns carry `title`, `date`, `emoji`, `created`. All carry the same sync fields.

`firestore.rules`:

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{uid}/{document=**} {
      allow read, write: if request.auth != null && request.auth.uid == uid;
    }
  }
}
```

### 5.7 Notification payload and ids

Payload JSON string: `{"i":"<itemId>","d":"yyyy-MM-dd","k":"event|task|reminder|birthday","snooze":false}`.

Notification id is a 31-bit FNV-1a hash of `"<itemId>|<date>|<kind>"`. Snooze id uses the suffix `"|snooze"`. Channels: `calyx_reminders` (high importance), `calyx_events` (high), `calyx_tasks` (default, also used by birthdays).

### 5.8 Planner contract

```dart
class PlannedAlert {
  final int id; final DateTime when; final String title, body, itemId, date, kind; final bool loud;
}
List<PlannedAlert> planAlerts(List<Item> items, Prefs prefs, DateTime now,
    {int horizonDays = 45, int cap = 120, int loudCap = 30});
```

Rules:

1. Reminders: `date + start`, body "Reminder", `loud = prefs.alarm == 'loud'`.
2. Events (not all-day): start minus 10 minutes, body is "Starts at {fmtT(start)}" plus " · {loc}" if present, never loud.
3. Tasks (not done, with date): 09:00 on the date, body "Due today".
4. Birthdays: 09:00 on the date, body "Today".
5. Expand repeating items with `occursOn` for each day in the horizon. Drop anything `<= now`. Sort by `when`, then apply the cap and the loud cap.

## 6. STATE, EDGE CASES & INTERACTION FLOWS

### 6.1 Startup sequence (`bootstrap.dart`)

1. `WidgetsFlutterBinding.ensureInitialized()`, then `SystemChrome.setEnabledSystemUIMode(edgeToEdge)`.
2. Load prefs from `shared_preferences` (defaults: theme `calm`, hour `24h`, week `1`, haptics on, reduce off, density `comfortable`, alarm `standard`, snooze `10`).
3. Open the Drift DB and initialize `timezone` with `flutter_timezone`.
4. Initialize notification channels and the background response handler, and initialize the `alarm` package.
5. If `prefs.syncEnabled`, call `FirebaseBootstrap.tryInit()` in the background, never blocking the first frame.
6. `runApp` with a `ProviderScope`. The first frame shows the theme background with no spinner (the DB opens in a few ms). If a stream has not emitted yet, render the screen skeleton with no rows and no empty-state text, so there is no flash of "nothing here".
7. After the first frame: call `NotificationScheduler.rebuild()`, schedule the daily `workmanager` task, and if sync is enabled run a pull then a push.
8. If `!prefs.seen`, show `WelcomeScreen` (with tapping a theme tile applying it, as in the mock). If prefs are `seen`, go straight to Home.

### 6.2 Reading and writing data

- Repositories expose Drift streams (`watchAll`, etc.). Riverpod providers hold the full lists and all derived data is computed in memory with the ported `queries.dart`, as in the mock. Do not paginate.
- Write path: the UI calls the repo, the repo writes SQLite immediately (so all UI is optimistic and instant), then emits. Each write sets `updatedAt = now`, `dirty = true`, and calls `NotificationScheduler.rebuild()` (debounced 500 ms) and `SyncService.requestPush()` (debounced 3 s, no-op if not syncing).
- Delete is a tombstone plus an Undo toast of about 4 s. Undo calls `restore()` (clears `deletedAt`, bumps `updatedAt`). Deleting a repeating item deletes the whole series.
- "Clear all data" and "Demo data" first snapshot the current data in memory so Undo can restore it (`replaceAll`).
- Optimistic checkbox and subtask toggles update immediately. The task leave animation runs from local state while the write proceeds.

### 6.3 Interaction details and feel (parity-critical)

- **Press feedback:** scale 0.965 with a 0.22 s ease on every tappable.
- **Sheet:** slides up in 0.55 s with the mock's curve, dims the background, drags to dismiss past 110 px, and resizes with the keyboard (`viewInsets`).
- **Page:** the log page and Settings slide in from the right in 0.5 s.
- **Segmented control:** the thumb width is `(100% − 8) / n`, animated with a spring (`Cubic(.34, 1.5, .5, 1)`, `Curves` with overshoot are allowed). The content swap fires 190 ms later.
- **Stagger:** `Stagger(i)` rise-in. Replay only on tab navigation, never on data updates.
- **Count-up:** 800 ms ease-out cubic on first display of each number.
- **Theme reveal:** capture the old UI with `RepaintBoundary.toImage`, apply the new theme, and show the new live UI clipped by a circle growing from the tap point over 700 ms with `Cubic(.4, 0, .2, 1)`, over the old snapshot. If reduce motion is on, switch instantly.
- **Reduce motion:** respect `prefs.reduce` and `MediaQuery.disableAnimations`.
- **Haptics:** if `prefs.haptics` is off, do nothing. A numeric buzz of n ms maps to `Vibration.vibrate(duration: n)` (with a minimum of 4 ms); a pattern like `[18, 40, 18]` maps to `Vibration.vibrate(pattern: [0, 18, 40, 18])`. Fall back to `HapticFeedback.lightImpact()` when the device has no vibrator.
- **Pickers:** date and time fields are styled `.inp` fields that open a themed `showDatePicker` or `showTimePicker`. The repeat select is a styled field that opens a small popup menu using `surface`, the theme's radius and shadow.
- **Clock:** `clockTickProvider` (1 Hz) rebuilds only the hero, the countdown cards and the free-time glance. `dayProvider` fires at midnight and on app resume, and rebuilds the day-dependent lists.

### 6.4 Empty, loading and error states

- **Empty:** reuse the mock's `emptyBox` and its copy verbatim for each place it appears (today timeline, week day, agenda, each task group, since grid, until list, log history).
- **Loading:** local data has none. The only loading states are sync and import/export, shown as a small accent-colored spinner in the relevant row (Settings) or the share sheet. They never block the UI.
- **Errors:** all failures use the toast (never Material snackbars or dialogs).
  - Validation: empty title shakes the field; missing date toasts the mock's text.
  - DB errors: toast "Couldn't save that. Try again."
  - Import errors: toast with the failing field (see 5.4).
  - Sync errors: the Sync row small text shows "Sync paused. Tap Sync now to retry" and nothing else is blocked.

### 6.5 Edge cases that must be handled

- **Last log entry:** cannot be deleted (toast, as in the mock). Deleting the whole log is allowed.
- **Log target:** minimum 1.
- **Event end before start:** the mock's behavior is kept (clipped to day). Default end is start plus 60 minutes, capped at 23:59.
- **Weekly repeat with days:** port `occursOn` exactly (`floor(n/7) % every` from the start week).
- **Rounding:** JS `Math.round` rounds .5 toward +∞ and Dart's `round()` rounds away from zero. Use `(x + 0.5).floor()` wherever the mock rounds a value that can be negative. For `sh = floor(tot/1440)` use `(tot / 1440).floor()`, never `~/`.
- **Time zone and DST:** item times are floating local strings. Notifications are scheduled with `tz.local` at scheduling time. The app rebuilds the schedule on resume and on `timezone` change (compare the stored zone on resume).
- **Device clock change or reboot:** rebuild on app resume; after reboot rely on the plugin boot receivers and the `alarm` package reschedule; the daily `workmanager` task also rebuilds.
- **Notification permission denied:** the app keeps working. The Notification Health sheet shows "Needs fixing" for Notifications, and the first reminder save shows the permission request.
- **Exact alarms revoked:** use `USE_EXACT_ALARM` (not user-revocable) with `SCHEDULE_EXACT_ALARM` as a fallback up to API 32, and show Needs fixing if `canScheduleExactNotifications()` is false.
- **Pending cap:** the daily refresh and each app open re-plan, so the window rolls forward automatically.
- **Back button:** see 3.A.
- **Keyboard:** sheets and the command bar must never be covered by the keyboard.
- **Large text and small screens:** the layout must not overflow at 360 dp width or at 1.3 system font scale. Text uses ellipsis where the mock does.
- **Import safety:** the confirm sheet states the counts being replaced. The import runs in one transaction and rolls back on error.

### 6.6 Demo data

`DemoSeeder` converts the mock's seed into rows. It anchors the mock's date `2026-10-14` to today by shifting by `7 * round((today − anchor) / 7)` days, so weekday relationships are preserved. Demo data replaces everything (after the confirm sheet) and is also the data used by Phase 1 goldens. A fresh install starts empty.

### 6.7 Notification flows

- **Rebuild:** `NotificationScheduler.rebuild()` computes `planAlerts`, cancels this app's pending notifications and alarms (never a currently ringing alarm), and schedules the new list. Standard alerts use `zonedSchedule`. Loud alerts use `Alarm.set` with `androidFullScreenIntent: true`, looping `alarm.wav` and vibration.
- **Standard notification tap:** opens the item sheet for the payload item.
- **Action Snooze:** the background handler schedules a new notification `prefs.snooze` minutes later (title and body unchanged, id with the snooze suffix). It reads `snooze` from `shared_preferences`.
- **Action Done (tasks only):** the background handler opens the shared Drift DB, calls `setDone(id, true)` and cancels the notification.
- **Loud alarm ring:** `Alarm.ringStream` pushes `AlarmRingScreen`. "Dismiss" calls `Alarm.stop(id)`. "Snooze" stops it and calls `Alarm.set` for now plus `prefs.snooze` minutes.
- **Notification Health:** each row's status comes from `areNotificationsEnabled()`, `canScheduleExactNotifications()`, the full-screen intent permission check and `Permission.ignoreBatteryOptimizations.status`. "Fix" opens the correct system screen. Re-check on app resume.

### 6.8 Auth and sync flow (opt-in)

1. **Sign in:** Settings → "Sign in" opens the sign-in sheet. Google uses `google_sign_in` then `FirebaseAuth.signInWithCredential`. Email uses `createUserWithEmailAndPassword` or `signInWithEmailAndPassword`. Forgot password uses `sendPasswordResetEmail`. Map Firebase error codes to short toast messages.
2. **Opt in:** after the first sign-in, show the confirm sheet "Back up and sync this phone's data?" On confirm set `syncEnabled = true` and run the initial merge (pull, then merge, then push). On decline the user stays signed in with sync off.
3. **Push:** collect rows with `dirty = true` (including tombstones), write them in Firestore batches of at most 400 using `set` with `serverUpdatedAt = FieldValue.serverTimestamp()`, then clear `dirty` only for rows whose `updatedAt` has not changed since the batch was read.
4. **Pull:** per collection query `where serverUpdatedAt > lastPull.<collection>` ordered by `serverUpdatedAt`, in pages of 300. Merge each remote doc with last-write-wins on `updatedAt` (tie broken by greater `deviceId` string). Apply tombstones. Store the new cursor only after the page is applied in a transaction.
5. **When it runs:** after opt-in, on app start, on resume (debounced 30 s), 3 s after a local change, and on "Sync now". It is a no-op offline and retries on the next trigger.
6. **Tombstone purge:** purge tombstones older than 60 days locally and remotely during sync.
7. **Sign out:** keeps all local data, sets `syncEnabled = false` and clears cursors.
8. **Delete cloud data:** confirm sheet, then delete all documents under `users/{uid}/**` in batches. Local data is untouched and sync turns off.
9. **Firebase unavailable:** if `Firebase.initializeApp()` throws (no `google-services.json`), the Account and sync section shows only the "isn't set up" row and nothing else Firebase-related runs.
10. **Prefs are device-local** and are not synced.

## 7. PHASED EXECUTION CHECKLIST (FOR DEEPSEEK)

Do one phase at a time. Do not start the next phase until every box in the current one is checked and `flutter analyze` and `flutter test` pass.

### Phase 1 — Scaffold + design system + pixel-parity UI on mock data

- [ ] Run `flutter create --platforms=android --org app.calyx --project-name calyx .`; record versions in `README.md` and `.fvmrc`; set up `analysis_options.yaml` with strict settings.
- [ ] Copy the mockup to `reference/reference-ui.html` and write `LICENSE`, `.gitignore`, `.github/workflows/build.yml`.
- [ ] `pubspec.yaml`: add the packages from section 2 for this phase (`flutter_riverpod`, `path_drawing`, `clock`, `uuid`, `shared_preferences`, `mocktail`, `flutter_lints`, `flutter_native_splash`, `flutter_launcher_icons`), all fonts with weights, and assets.
- [ ] Download the font TTFs into `assets/fonts/` with licenses in `assets/fonts/LICENSES/`.
- [ ] `lib/core/theme/tokens.dart`, `themes.dart`, `token_scope.dart`, `text_styles.dart`, `motion.dart`: port all four themes 1:1 from the CSS variables, including the radii, border widths, shadow lists, fonts, letter-spacing and line heights.
- [ ] `lib/core/icons/icon_paths.dart` and `calyx_icon.dart`: port every icon path verbatim and render with theme stroke width and cap.
- [ ] `lib/core/time/date_utils.dart` and `formatters.dart`: port `ymd`, `parse`, `addD`, `diffD` (UTC epoch-day based), `fmtT`, `dur`, `dayLabel`, `longDate`.
- [ ] `lib/core/recurrence/recurrence.dart` and `lib/domain/*.dart`: port `occursOn`, `nextOcc`, `repLabel`, `itemsOn`, `curNext`, `freeLeft`, `dotsFor`, `logStats`, `cdParts`, `taskGroups`, `layoutCols`.
- [ ] `lib/data/models/*.dart`: write all models with `toJson` and `fromJson`.
- [ ] `lib/data/repos/demo_seeder.dart`: port the mock seed with relative-date anchoring; for now feed it to **in-memory fake repositories** in `lib/state/providers.dart` so the UI shows the mock's exact data.
- [ ] `lib/ui/widgets/*.dart`: build all shared widgets from section 4 (`press.dart`, `surface_card.dart`, `seg_control.dart`, `check_box.dart`, `toggle_switch.dart`, `field.dart`, `picker_field.dart`, `item_row.dart`, `task_row.dart`, `empty_box.dart`, `ring.dart`, `count_up.dart`, `stagger.dart`).
- [ ] `lib/ui/shell/*.dart`: `app_shell.dart`, `dock.dart`, `quick_add_bar.dart`, `toast_host.dart`, `welcome_screen.dart`.
- [ ] `lib/ui/screens/home/*`, `calendar/*`, `tasks/*`, `track/*`: build every screen from the mock using fake data.
- [ ] `lib/ui/sheets/*.dart` and `lib/ui/command_bar/*.dart` (UI only, actions may be stubbed to the fake repos): composer, item, countdown, backdate, log menu, confirm, command bar.
- [ ] `lib/ui/screens/settings/*.dart` including `theme_reveal.dart` and theme switching, with persistence to `shared_preferences`. Leave the Account and sync section as static layout for now.
- [ ] `test/helpers/font_loader.dart` and `fake_clock.dart`, then golden tests in `test/goldens/` for these states at 392×852, DPR 2, for **all four themes**: Home, Calendar (month, week, agenda), Tasks (all four tabs), Track (since, until), Log page, Settings, Composer (each type), Item sheet, Command bar (empty and with "dentist fri 4pm"), Welcome.
- [ ] `tool/parity/capture_reference.mjs`: use Playwright with `page.clock.install` frozen to 2026-10-14 14:30:30, viewport 392×852 at DPR 2, reduce motion on, and drive the mock through the same states via `page.evaluate` (set `S.theme`, `S.tab` and call the mock's render and action functions).
- [ ] `tool/parity/capture_flutter.dart` and `diff.py`: produce side-by-side and diff images and a report in `docs/PARITY.md`. **Gate:** for every state and theme the mean absolute pixel difference is under 3%, and the position and size of every element is within 1 dp of the mock. Fix every deviation before leaving this phase.

### Phase 2 — Database, domain logic, parsers and tests (no UI changes)

- [ ] Add `drift`, `drift_flutter`, `path_provider`, `drift_dev`, `build_runner`. Write `lib/data/db/tables.dart` and `app_database.dart` per 5.1 and run `dart run build_runner build`.
- [ ] `lib/data/repos/items_repo.dart`, `logs_repo.dart`, `countdowns_repo.dart`, `prefs_repo.dart`: implement the interfaces from 5.3 against Drift and `shared_preferences`, including tombstones, restore, `LastEntryError` and `replaceAll`.
- [ ] `lib/core/nlp/parse_nl.dart`, `try_math.dart`, `tz_table.dart`: port line by line from the mock, preserving the order of regex consumption and all the pitfalls in 6.5.
- [ ] `lib/data/repos/backup_service.dart` and `ics_service.dart`: implement per 5.4 and 5.5.
- [ ] `lib/data/notifications/schedule_planner.dart`: implement `planAlerts` per 5.8 as a pure function.
- [ ] `lib/core/constants.dart`: all assumption constants from section 1.
- [ ] `test/core/recurrence_test.dart`: daily, weekdays, weekly with days and interval, monthly (31st rollover as in the mock), yearly.
- [ ] `test/core/parse_nl_test.dart` with `now = 2026-10-14 14:30:30` (a Wednesday) and these vectors:
  - "dentist next tue 4pm" → event, title "Dentist", date 2026-10-20, start 16:00, end 17:00.
  - "pay rent fri !high" → task, title "Pay rent", date 2026-10-16, pri high.
  - "standup every weekday 9:30" → event, title "Standup", date 2026-10-14, start 09:30, end 10:30, repeat weekdays.
  - "remind me in 20m to stretch" → reminder, title "Stretch", date 2026-10-14, start 14:51.
  - "days until dec 25" → big "72 days", small "until Friday, 25 December".
  - "9am ist in new york" (24h mode) → big "23:30", small mentions "09:00 IST" and "previous day".
- [ ] `test/domain/queries_test.dart` with the demo seed anchored to 2026-10-14 and the fake clock at 14:30:30:
  - `curNext`: current is "1-on-1 with Lead", next is "Sprint planning".
  - `freeLeft` equals 345 minutes, `dur()` gives "5h 45m".
  - `logStats` since-values for Haircut, Car wash, Gym, Water filter, Petrol, Water plants are 27, 13, 2, 58, 8, 3; Gym and Water plants are "due today".
- [ ] `test/data/repos_test.dart` (in-memory Drift): CRUD, tombstone and restore, `LastEntryError`, `replaceAll`, `dirty` and `updatedAt` behavior.
- [ ] `test/data/backup_ics_test.dart`: export-then-import round trip yields identical data (apart from new ids for ics) and invalid files are rejected with a field name.
- [ ] `test/data/schedule_planner_test.dart`: reminder time, event 10-minute offset, 09:00 for tasks and birthdays, repeat expansion, horizon, caps and loud cap.

### Phase 3 — Wire the UI to real state (remove all dummy data)

- [ ] `lib/state/providers.dart`: replace the fake repositories with the Drift repositories and streams; add `clock_providers.dart`, `nav_state.dart`, `toast_controller.dart`, `composer_state.dart`.
- [ ] `lib/bootstrap.dart` and `lib/main.dart`: implement the startup sequence in 6.1 (steps 1 to 3 and 6 to 8 here, notifications and sync come later).
- [ ] `lib/ui/sheets/composer_sheet.dart`, `item_sheet.dart`, `countdown_sheet.dart`, `backdate_sheet.dart`, `log_menu_sheet.dart`, `confirm_sheet.dart`: connect every field and button to the repositories with validation, optimistic writes and Undo toasts per 6.2 and 6.3.
- [ ] `lib/ui/command_bar/command_bar.dart` and `command_actions.dart`: connect `tryMath` and `parseNL` previews and commit actions, including "Log it" for matching logs.
- [ ] Screens: connect `home_screen.dart`, `calendar_screen.dart`, `tasks_screen.dart`, `track_screen.dart` and `log_page.dart` to the real streams; remove every direct reference to demo data and the fake repos.
- [ ] `lib/ui/screens/settings/appearance_section.dart` and `data_section.dart`: real prefs persistence, Backup export and import (`file_picker`, `share_plus`), .ics export and import (`icalendar_parser`), Demo data (with confirm sheet and Undo), Clear all data (with Undo).
- [ ] `lib/app.dart`: real Android back-button handling per 3.A and `AppLifecycleListener` for resume handling (day change and time zone check).
- [ ] `docs/ACTION_MAP.md`: complete list of every `data-act` and its handler (see section 3 rule).
- [ ] Delete the fake repositories and the unused mock data code. Run `grep -rn "TODO\|fake\|dummy" lib/` and confirm it returns nothing relevant.
- [ ] `integration_test/app_flow_test.dart`: add an event through the command bar, complete a task, delete with Undo, create and use a log, change theme, restart the app, and verify everything persisted.
- [ ] Re-run the Phase 1 parity gate with the real-data build using demo data; fix regressions.

### Phase 4 — Native notifications and alarms

- [ ] Add `flutter_local_notifications`, `timezone`, `flutter_timezone`, `alarm`, `permission_handler`, `vibration`, `workmanager`. Write `tool/gen_alarm_tone.dart` and generate `assets/audio/alarm.wav`.
- [ ] `android/app/src/main/AndroidManifest.xml` and `build.gradle(.kts)`: set minSdk 26, enable core library desugaring, add permissions (`POST_NOTIFICATIONS`, `VIBRATE`, `RECEIVE_BOOT_COMPLETED`, `USE_EXACT_ALARM`, `SCHEDULE_EXACT_ALARM` with `maxSdkVersion="32"`, `USE_FULL_SCREEN_INTENT`, `WAKE_LOCK`, `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`) and the receivers and services the plugins' READMEs require. Add `proguard-rules.pro`.
- [ ] `lib/data/notifications/notification_service.dart`: channels per 5.7, scheduling with `zonedSchedule` and `exactAllowWhileIdle`, tap handling that opens the item sheet, `rebuild()` per 6.7.
- [ ] `lib/data/notifications/alarm_service.dart` and `lib/ui/alarm/alarm_ring_screen.dart`: loud alarms, ring stream, Dismiss and Snooze.
- [ ] `lib/data/notifications/background_handlers.dart`: top-level `@pragma('vm:entry-point')` handlers for Snooze and Done (using the shared Drift DB), plus the `workmanager` callback that opens the DB and calls `rebuild()` daily.
- [ ] `lib/data/notifications/permission_health.dart` and `lib/ui/sheets/notification_health_sheet.dart`: the four checks with Fix buttons, and the "All good" toast when everything passes.
- [ ] Hook `rebuild()` (debounced) into every repository write, pref change (reminder style and snooze) and app resume; request notification permission on first reminder, event or task alert use.
- [ ] Manual device test on a real Android phone (record results in `docs/PARITY.md` under "Device checks"): reminder at time, event 10 minutes before, task and birthday at 09:00, loud alarm rings with the screen off and the app killed, Snooze works, reboot keeps pending alerts, battery saver on, Android 14 or newer exact-alarm behavior.
- [ ] `test/data/schedule_planner_test.dart` updated for any rule change found during device testing.

### Phase 5 — Optional Firebase auth and sync, polish and release

- [ ] Add `firebase_core`, `firebase_auth`, `google_sign_in`, `cloud_firestore`. In `android/app/build.gradle(.kts)` apply the `com.google.gms.google-services` plugin only if `google-services.json` exists. Write `docs/FIREBASE_SETUP.md`: create a Firebase project, enable Google and Email/Password auth and Firestore, add an Android app `app.calyx.tracker`, register the SHA-1 and SHA-256 of the release keystore, download `google-services.json` into `android/app/`, publish `firestore.rules`.
- [ ] `lib/data/sync/firebase_bootstrap.dart`: `tryInit()` returning false on failure, never throwing.
- [ ] `lib/data/sync/auth_service.dart`: Google, email sign-in and sign-up, password reset, sign out, error mapping to short toast text.
- [ ] `lib/data/sync/sync_mapper.dart` and `sync_service.dart`: push, pull, last-write-wins merge, tombstone purge, cursors, delete cloud data, triggers per 6.8.
- [ ] `lib/ui/sheets/sign_in_sheet.dart` and `lib/ui/screens/settings/account_sync_section.dart`: the five permitted UI additions (3.K) built from existing components; opt-in confirm sheet flow.
- [ ] `firestore.rules` file in the repo root (from 5.6).
- [ ] `test/data/sync_merge_test.dart`: newer wins, tie-break by `deviceId`, tombstone wins when newer, undo after delete wins when newer, cursor handling and the "dirty cleared only if unchanged" rule.
- [ ] Verify with Firebase configured: sign in on two devices, edit the same item on both, delete on one, work offline and reconnect, sign out (local data kept), delete cloud data. Verify the app builds and runs fully with **no** `google-services.json`.
- [ ] Release hardening: `flutter_native_splash` and `flutter_launcher_icons` generated; R8 shrink enabled with working keep rules; app label "Calyx"; `android/key.properties.example` documented in `README.md`.
- [ ] Run `flutter analyze`, `flutter test`, `flutter test integration_test`, then `flutter build apk --release --split-per-abi` and install the arm64 APK on a real device. Verify every screen in all four themes against `reference/reference-ui.html` using the parity tools one last time and record the final report in `docs/PARITY.md`.
- [ ] Finalize `README.md`: features, screenshots, build and sideload instructions, Firebase setup link, privacy statement (local-first, no telemetry) and license.