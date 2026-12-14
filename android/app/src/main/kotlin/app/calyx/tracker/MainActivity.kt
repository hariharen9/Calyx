package app.calyx.tracker

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationManager
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.CalendarContract
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import app.calyx.tracker.overlay.ReminderOverlayService
import app.calyx.tracker.overlay.ReminderOverlayStore
import app.calyx.tracker.widgets.WidgetStore
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/// `FlutterFragmentActivity` is required by `permission_handler` and by the
/// full-screen alarm flow. A loud alarm opens this activity with the
/// `CALYX_RING` extra; the Dart side then shows the ring screen.
class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val REQ_READ_CALENDAR = 4201
    }

    private var pendingCalPermResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        intent?.let {
            relayAlarmIntent(it)
            WidgetStore.saveLaunchAction(this, it)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        relayAlarmIntent(intent)
        WidgetStore.saveLaunchAction(this, intent)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_READ_CALENDAR) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingCalPermResult?.success(granted)
            pendingCalPermResult = null
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "calyx.permissions")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "canScheduleExactAlarms" -> {
                        val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
                            am.canScheduleExactAlarms()
                        } else {
                            true
                        }
                        result.success(allowed)
                    }
                    "openExactAlarms" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            startActivity(
                                Intent(
                                    Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                    Uri.parse("package:$packageName"),
                                )
                            )
                        }
                        result.success(null)
                    }
                    "canUseFullScreenIntent" -> {
                        val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                            nm.canUseFullScreenIntent()
                        } else {
                            true
                        }
                        result.success(allowed)
                    }
                    "openFullScreenIntent" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                            startActivity(
                                Intent(
                                    Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                                    Uri.parse("package:$packageName"),
                                )
                            )
                        }
                        result.success(null)
                    }
                    "openUrl" -> {
                        val url = call.argument<String>("url")
                        if (url != null) {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "calyx.calendar")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasPermission" -> {
                        val granted = ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.READ_CALENDAR,
                        ) == PackageManager.PERMISSION_GRANTED
                        result.success(granted)
                    }
                    "requestPermission" -> {
                        val granted = ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.READ_CALENDAR,
                        ) == PackageManager.PERMISSION_GRANTED
                        if (granted) {
                            result.success(true)
                        } else {
                            pendingCalPermResult?.success(false)
                            pendingCalPermResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.READ_CALENDAR),
                                REQ_READ_CALENDAR,
                            )
                        }
                    }
                    "listCalendars" -> result.success(queryCalendars())
                    "queryEvents" -> {
                        val startMs = (call.argument<Number>("startMs"))?.toLong() ?: 0L
                        val endMs = (call.argument<Number>("endMs"))?.toLong() ?: 0L
                        val ids = call.argument<List<String>>("calendarIds") ?: emptyList()
                        val includeAllDay = call.argument<Boolean>("includeAllDay") ?: true
                        val hideDeclined = call.argument<Boolean>("hideDeclined") ?: true
                        result.success(queryCalendarInstances(startMs, endMs, ids.toSet(), includeAllDay, hideDeclined))
                    }
                    else -> result.notImplemented()
                }
            }

        val widgetsChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "calyx.widgets")
        widgetsChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "syncSnapshot" -> {
                    val json = call.arguments as? String
                    if (json != null) WidgetStore.saveSnapshot(this, json)
                    result.success(null)
                }
                "consumePendingToggles" -> {
                    result.success(WidgetStore.consumePendingToggles(this))
                }
                "consumeLaunchAction" -> {
                    result.success(WidgetStore.consumeLaunchAction(this))
                }
                else -> result.notImplemented()
            }
        }
        WidgetStore.liveActionHandler = { action, id, date ->
            val args = mutableMapOf("action" to action)
            if (id != null) args["id"] = id
            if (date != null) args["date"] = date
            runOnUiThread { widgetsChannel.invokeMethod("onWidgetAction", args) }
        }
        WidgetStore.liveToggleHandler = { taskId ->
            runOnUiThread { widgetsChannel.invokeMethod("onWidgetToggle", taskId) }
        }

        val overlayChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "calyx.overlay")
        overlayChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "hasPermission" -> result.success(ReminderOverlayStore.canDrawOverlays(this))
                "requestPermission" -> {
                    if (!ReminderOverlayStore.canDrawOverlays(this)) {
                        startActivity(
                            Intent(
                                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                Uri.parse("package:$packageName"),
                            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                        )
                    }
                    result.success(ReminderOverlayStore.canDrawOverlays(this))
                }
                "syncAlerts" -> {
                    @Suppress("UNCHECKED_CAST")
                    val alerts = call.arguments as? List<Map<String, Any?>> ?: emptyList()
                    ReminderOverlayStore.syncAlerts(this, alerts)
                    result.success(null)
                }
                "showOverlay" -> {
                    if (!ReminderOverlayStore.canDrawOverlays(this)) {
                        result.success(false)
                    } else {
                        val svc = Intent(this, ReminderOverlayService::class.java).apply {
                            putExtra("title", call.argument<String>("title") ?: "Submit weekly report")
                            putExtra("subtitle", call.argument<String>("subtitle") ?: "Work · Due today")
                            putExtra("notes", call.argument<String>("notes") ?: "")
                            putExtra("itemId", call.argument<String>("itemId") ?: "")
                            putExtra("date", call.argument<String>("date") ?: "")
                            putExtra("kind", call.argument<String>("kind") ?: "task")
                        }
                        startService(svc)
                        result.success(true)
                    }
                }
                "consumePendingActions" -> {
                    result.success(ReminderOverlayStore.consumePendingActions(this))
                }
                else -> result.notImplemented()
            }
        }
        ReminderOverlayStore.liveActionHandler = { action, itemId, date, kind, minutes ->
            runOnUiThread {
                overlayChannel.invokeMethod(
                    "onOverlayAction",
                    mapOf(
                        "action" to action,
                        "itemId" to itemId,
                        "date" to date,
                        "kind" to kind,
                        "minutes" to minutes,
                    ),
                )
            }
        }
    }

    private fun queryCalendars(): List<Map<String, Any?>> {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.READ_CALENDAR) != PackageManager.PERMISSION_GRANTED) {
            return emptyList()
        }
        val out = mutableListOf<Map<String, Any?>>()
        val proj = arrayOf(
            CalendarContract.Calendars._ID,
            CalendarContract.Calendars.CALENDAR_DISPLAY_NAME,
            CalendarContract.Calendars.ACCOUNT_NAME,
            CalendarContract.Calendars.CALENDAR_COLOR,
            CalendarContract.Calendars.VISIBLE,
            CalendarContract.Calendars.IS_PRIMARY,
        )
        contentResolver.query(CalendarContract.Calendars.CONTENT_URI, proj, null, null, null)?.use { c ->
            while (c.moveToNext()) {
                val id = c.getLong(0).toString()
                val name = c.getString(1) ?: "Calendar"
                val account = c.getString(2) ?: ""
                val color = c.getInt(3)
                val visible = c.getInt(4) != 0
                val primary = c.getInt(5) != 0
                out.add(
                    mapOf(
                        "id" to id,
                        "name" to name,
                        "account" to account,
                        "color" to color,
                        "visible" to visible,
                        "primary" to primary,
                    )
                )
            }
        }
        return out
    }

    private fun queryCalendarInstances(
        startMs: Long,
        endMs: Long,
        onlyIds: Set<String>,
        includeAllDay: Boolean,
        hideDeclined: Boolean,
    ): List<Map<String, Any?>> {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.READ_CALENDAR) != PackageManager.PERMISSION_GRANTED) {
            return emptyList()
        }
        val builder = CalendarContract.Instances.CONTENT_URI.buildUpon()
        ContentUris.appendId(builder, startMs)
        ContentUris.appendId(builder, endMs)
        val proj = arrayOf(
            CalendarContract.Instances.EVENT_ID,
            CalendarContract.Instances.CALENDAR_ID,
            CalendarContract.Instances.TITLE,
            CalendarContract.Instances.EVENT_LOCATION,
            CalendarContract.Instances.DESCRIPTION,
            CalendarContract.Instances.BEGIN,
            CalendarContract.Instances.END,
            CalendarContract.Instances.ALL_DAY,
            CalendarContract.Instances.DISPLAY_COLOR,
        )
        val selection = buildString {
            append("${CalendarContract.Instances.VISIBLE} = 1")
            append(" AND (${CalendarContract.Instances.STATUS} IS NULL OR ${CalendarContract.Instances.STATUS} != ${CalendarContract.Events.STATUS_CANCELED})")
            if (hideDeclined) {
                append(" AND (${CalendarContract.Instances.SELF_ATTENDEE_STATUS} IS NULL OR ${CalendarContract.Instances.SELF_ATTENDEE_STATUS} != ${CalendarContract.Attendees.ATTENDEE_STATUS_DECLINED})")
            }
            if (!includeAllDay) {
                append(" AND ${CalendarContract.Instances.ALL_DAY} = 0")
            }
        }
        val out = mutableListOf<Map<String, Any?>>()
        val seen = HashSet<String>()
        contentResolver.query(
            builder.build(),
            proj,
            selection,
            null,
            "${CalendarContract.Instances.BEGIN} ASC",
        )?.use { c ->
            while (c.moveToNext()) {
                val eventId = c.getLong(0).toString()
                val calId = c.getLong(1).toString()
                if (onlyIds.isNotEmpty() && !onlyIds.contains(calId)) continue
                val begin = c.getLong(5)
                val key = "$calId:$eventId:$begin"
                if (!seen.add(key)) continue
                val title = (c.getString(2) ?: "").trim()
                if (title.isEmpty()) continue
                out.add(
                    mapOf(
                        "id" to key,
                        "eventId" to eventId,
                        "calendarId" to calId,
                        "title" to title,
                        "loc" to c.getString(3),
                        "notes" to c.getString(4),
                        "startMs" to begin,
                        "endMs" to c.getLong(6),
                        "allDay" to (c.getInt(7) != 0),
                        "color" to c.getInt(8),
                    )
                )
            }
        }
        return out
    }

    override fun onDestroy() {
        WidgetStore.liveActionHandler = null
        WidgetStore.liveToggleHandler = null
        ReminderOverlayStore.liveActionHandler = null
        super.onDestroy()
    }

    private fun relayAlarmIntent(intent: Intent) {
        if (!intent.getBooleanExtra("CALYX_RING", false)) return
        intent.putExtra("calyx.alarm", true)
    }
}
