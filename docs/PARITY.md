# PARITY.md — visual checks and device notes

## Visual fidelity

The UI is a port of `reference/reference-ui.html` (1 CSS px = 1 Flutter dp),
checked by eye against the mock on an Android device. There is no automated
pixel gate: the plan's screenshot comparison was dropped because a web → Flutter
port is never pixel-identical and the gate cost more than it was worth. The
goal is "looks the same and behaves the same", not a Xerox.

What was verified on the device:

- Welcome overlay with the four theme tiles (each rendered with its own tokens).
- Home, Calendar (month/week/agenda), Tasks, Track, Log page, Settings.
- Sheets: composer, item, countdown, backdate, log menu, confirm, health,
  sign-in. The alarm ring screen (Phase 4).
- Theme switching with the circular reveal from the tap point.
- Segmented controls are opaque with the thumb inset in the track.

## Device checks (Phase 4)

Recorded on an Android emulator (arm64, API 36) with the release APK:

| Check | Result |
| --- | --- |
| App launches with an empty database | pass |
| Welcome → Home | pass |
| Notifications initialise without crashing | pass |
| Alarm service initialises (single-subscription ring stream) | pass |
| Manifest receivers resolve (no boot-time crash) | pass |
| Theme tiles render with real bundled fonts | pass |

Still to verify on a real phone (needs time to pass or manual input):

- A reminder firing at its time with the screen off.
- An event alert 10 minutes before the start.
- A task or birthday alert at 09:00.
- A loud alarm ringing from a killed app, with the full-screen ring screen.
- Snooze from the notification action and from the ring screen.
- "Done" on a task notification marking the task done.
- Pending alerts surviving a reboot.
- Exact-alarm permission on Android 14+ and battery-saver behavior.

The planner (`test/data/schedule_planner_test.dart`) pins the alert rules, so
the remaining risk is the platform side (Doze, OEM battery policies) rather
than the app logic.
