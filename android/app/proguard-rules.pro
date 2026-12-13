# Keep rules for the notification and alarm plugins (PLAN.md Phase 4).
# The plugins reach their classes reflectively from native code.

-keep class com.dexterous.** { *; }
-keep class com.gdelataillade.alarm.** { *; }
-keep class dev.fluttercommunity.workmanager.** { *; }
-keep class com.baseflow.permissionhandler.** { *; }
-keep class com.csdcorp.speech_to_text.** { *; }

# Drift's generated queries are referenced by name at runtime.
-keep class androidx.sqlite.** { *; }

# Keep Calyx home-screen AppWidgetProviders and their resources/methods.
-keep class app.calyx.tracker.widgets.** { *; }