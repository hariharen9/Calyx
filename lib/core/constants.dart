/// Named defaults taken from PLAN.md section 1 (assumptions) and the native
/// scheduling limits in section 5.8. Keep every magic number here.
class Assumptions {
  const Assumptions._();

  /// Events alert this many minutes before their start. All-day events never
  /// alert.
  static const int eventLeadMinutes = 10;

  /// Tasks alert at this local time on their due day when not done.
  static const String taskAlertTime = '09:00';

  /// Birthdays alert at the same time on the day.
  static const String birthdayAlertTime = '09:00';

  /// Alerts are planned this many days ahead.
  static const int horizonDays = 45;

  /// Android's pending-notification cap.
  static const int pendingCap = 120;

  /// Of the [pendingCap], at most this many are loud alarms.
  static const int loudCap = 30;

  /// Default snooze length in minutes.
  static const int defaultSnooze = 10;

  /// Undo toast lifetime.
  static const Duration toastLifetime = Duration(milliseconds: 4200);

  /// Notification rebuild debounce after any write.
  static const Duration rebuildDebounce = Duration(milliseconds: 500);

  /// Sync push debounce after any write.
  static const Duration pushDebounce = Duration(seconds: 3);

  /// Sync on resume debounce.
  static const Duration resumeSyncDebounce = Duration(seconds: 30);

  /// Tombstones older than this are purged during sync.
  static const int tombstonePurgeDays = 60;

  /// Sheet dismiss threshold in logical pixels.
  static const double sheetDismissDistance = 110;

  /// The mock's anchor date for demo data.
  static const String demoAnchor = '2026-10-14';

  /// App version shown in Settings > About.
  static const String version = '1.0.0';

  /// Firebase errors and Firebase errors are mapped to short toast text.
  static const String dbError = "Couldn't save that. Try again.";
  static const String missingDate = 'Pick a date first';
  static const String lastEntry = 'Keep at least one entry, or delete the log';
  static const String allGood = 'All good: notifications, exact alarms and battery settings are fine';
}
