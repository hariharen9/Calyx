package app.calyx.tracker.overlay

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import org.json.JSONArray
import org.json.JSONObject

object ReminderOverlayStore {
    private const val PREFS = "calyx_overlay_store"
    private const val KEY_IDS = "scheduled_ids"
    private const val KEY_PENDING_ACTIONS = "pending_actions"

    var liveActionHandler: ((action: String, itemId: String, date: String, kind: String, extraMinutes: Int) -> Unit)? = null

    fun canDrawOverlays(context: Context): Boolean {
        return Settings.canDrawOverlays(context)
    }

    fun syncAlerts(context: Context, alerts: List<Map<String, Any?>>) {
        cancelAllScheduled(context)
        if (!canDrawOverlays(context) || alerts.isEmpty()) return

        val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val now = System.currentTimeMillis()
        val ids = JSONArray()
        val canExact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am.canScheduleExactAlarms()

        for (raw in alerts) {
            val id = (raw["id"] as? Number)?.toInt() ?: continue
            val whenMs = (raw["whenMs"] as? Number)?.toLong() ?: continue
            if (whenMs <= now) continue
            val title = raw["title"] as? String ?: continue
            val subtitle = raw["subtitle"] as? String ?: ""
            val notes = raw["notes"] as? String ?: ""
            val itemId = raw["itemId"] as? String ?: continue
            val date = raw["date"] as? String ?: ""
            val kind = raw["kind"] as? String ?: "reminder"

            val pi = buildPendingIntent(
                context = context,
                requestCode = id,
                title = title,
                subtitle = subtitle,
                notes = notes,
                itemId = itemId,
                date = date,
                kind = kind,
            )
            if (canExact) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, whenMs, pi)
            } else {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, whenMs, pi)
            }
            ids.put(id)
        }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_IDS, ids.toString())
            .apply()
    }

    fun cancelAllScheduled(context: Context) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_IDS, null) ?: return
        val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
        if (am != null) {
            try {
                val arr = JSONArray(raw)
                for (i in 0 until arr.length()) {
                    val id = arr.getInt(i)
                    val pi = buildPendingIntent(
                        context = context,
                        requestCode = id,
                        title = "",
                        subtitle = "",
                        notes = "",
                        itemId = "",
                        date = "",
                        kind = "reminder",
                    )
                    am.cancel(pi)
                    pi.cancel()
                }
            } catch (_: Throwable) {
            }
        }
        prefs.edit().remove(KEY_IDS).apply()
    }

    fun scheduleSnoozeOverlay(
        context: Context,
        title: String,
        subtitle: String,
        notes: String,
        itemId: String,
        date: String,
        kind: String,
        minutes: Int,
    ) {
        if (!canDrawOverlays(context)) return
        val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val whenMs = System.currentTimeMillis() + minutes * 60_000L
        val reqCode = ("snooze:$itemId:$date").hashCode() and 0x7FFFFFFF
        val pi = buildPendingIntent(context, reqCode, title, subtitle, notes, itemId, date, kind)
        val canExact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am.canScheduleExactAlarms()
        if (canExact) {
            am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, whenMs, pi)
        } else {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, whenMs, pi)
        }
    }

    fun dispatchAction(
        context: Context,
        action: String,
        itemId: String,
        date: String,
        kind: String,
        extraMinutes: Int = 0,
    ) {
        val handler = liveActionHandler
        if (handler != null) {
            handler(action, itemId, date, kind, extraMinutes)
            return
        }
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val arr = try {
            JSONArray(prefs.getString(KEY_PENDING_ACTIONS, "[]"))
        } catch (_: Throwable) {
            JSONArray()
        }
        val obj = JSONObject().apply {
            put("action", action)
            put("itemId", itemId)
            put("date", date)
            put("kind", kind)
            put("minutes", extraMinutes)
        }
        arr.put(obj)
        prefs.edit().putString(KEY_PENDING_ACTIONS, arr.toString()).apply()
    }

    fun consumePendingActions(context: Context): List<Map<String, Any?>> {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_PENDING_ACTIONS, null) ?: return emptyList()
        prefs.edit().remove(KEY_PENDING_ACTIONS).apply()
        val out = mutableListOf<Map<String, Any?>>()
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val o = arr.getJSONObject(i)
                out.add(
                    mapOf(
                        "action" to o.optString("action"),
                        "itemId" to o.optString("itemId"),
                        "date" to o.optString("date"),
                        "kind" to o.optString("kind"),
                        "minutes" to o.optInt("minutes", 0),
                    ),
                )
            }
        } catch (_: Throwable) {
        }
        return out
    }

    private fun buildPendingIntent(
        context: Context,
        requestCode: Int,
        title: String,
        subtitle: String,
        notes: String,
        itemId: String,
        date: String,
        kind: String,
    ): PendingIntent {
        val intent = Intent(context, ReminderOverlayReceiver::class.java).apply {
            putExtra("title", title)
            putExtra("subtitle", subtitle)
            putExtra("notes", notes)
            putExtra("itemId", itemId)
            putExtra("date", date)
            putExtra("kind", kind)
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getBroadcast(context, requestCode, intent, flags)
    }
}
