package app.calyx.tracker.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import app.calyx.tracker.MainActivity
import org.json.JSONArray
import org.json.JSONObject

object WidgetStore {
    private const val PREFS = "calyx_widgets"
    private const val KEY_SNAPSHOT = "snapshot"
    private const val KEY_PENDING_TOGGLES = "pending_toggles"
    private const val KEY_LAUNCH_ACTION = "launch_action"
    private const val KEY_LAUNCH_ID = "launch_id"
    private const val KEY_LAUNCH_DATE = "launch_date"

    // Default Calm theme fallback colors before first Flutter sync.
    const val DEF_BG = 0xFFF4F6F4.toInt()
    const val DEF_SURFACE = 0xFFFFFFFF.toInt()
    const val DEF_SURFACE2 = 0xFFEAEEEC.toInt()
    const val DEF_TEXT = 0xFF1B2624.toInt()
    const val DEF_MUTED = 0xFF6B7B78.toInt()
    const val DEF_ACCENT = 0xFF2D6A5F.toInt()
    const val DEF_ON_ACCENT = 0xFFFFFFFF.toInt()
    const val DEF_ACCENT_SOFT = 0xFFE3EEEB.toInt()
    const val DEF_HI = 0xFFC94A3D.toInt()

    var liveActionHandler: ((action: String, id: String?, date: String?) -> Unit)? = null
    var liveToggleHandler: ((taskId: String) -> Unit)? = null

    fun saveSnapshot(context: Context, json: String) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_SNAPSHOT, json)
            .apply()
        updateAllWidgets(context)
    }

    fun getSnapshot(context: Context): JSONObject? {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_SNAPSHOT, null) ?: return null
        return try {
            JSONObject(raw)
        } catch (_: Throwable) {
            null
        }
    }

    fun toggleTaskOptimistic(context: Context, taskId: String) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val snap = getSnapshot(context)
        if (snap != null) {
            val tasks = snap.optJSONArray("tasks")
            if (tasks != null) {
                val kept = JSONArray()
                var removed = false
                for (i in 0 until tasks.length()) {
                    val item = tasks.optJSONObject(i) ?: continue
                    if (item.optString("id") == taskId) {
                        removed = true
                    } else {
                        kept.put(item)
                    }
                }
                if (removed) {
                    snap.put("tasks", kept)
                    val openCount = (snap.optInt("tasksOpenCount", kept.length()) - 1).coerceAtLeast(0)
                    snap.put("tasksOpenCount", openCount)
                    prefs.edit().putString(KEY_SNAPSHOT, snap.toString()).apply()
                }
            }
        }

        val live = liveToggleHandler
        if (live != null) {
            live(taskId)
        } else {
            val existing = prefs.getString(KEY_PENDING_TOGGLES, null)
            val arr = if (existing != null) {
                try { JSONArray(existing) } catch (_: Throwable) { JSONArray() }
            } else {
                JSONArray()
            }
            arr.put(taskId)
            prefs.edit().putString(KEY_PENDING_TOGGLES, arr.toString()).apply()
        }
        updateAllWidgets(context)
    }

    fun consumePendingToggles(context: Context): List<String> {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_PENDING_TOGGLES, null) ?: return emptyList()
        prefs.edit().remove(KEY_PENDING_TOGGLES).apply()
        return try {
            val arr = JSONArray(raw)
            buildList {
                for (i in 0 until arr.length()) {
                    val v = arr.optString(i)
                    if (v.isNotEmpty()) add(v)
                }
            }
        } catch (_: Throwable) {
            emptyList()
        }
    }

    fun saveLaunchAction(context: Context, intent: Intent?) {
        val action = intent?.getStringExtra("CALYX_WIDGET_ACTION") ?: return
        val id = intent.getStringExtra("CALYX_WIDGET_ID")
        val date = intent.getStringExtra("CALYX_WIDGET_DATE")
        val live = liveActionHandler
        if (live != null) {
            live(action, id, date)
            return
        }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_LAUNCH_ACTION, action)
            .putString(KEY_LAUNCH_ID, id)
            .putString(KEY_LAUNCH_DATE, date)
            .apply()
    }

    fun consumeLaunchAction(context: Context): Map<String, String>? {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val action = prefs.getString(KEY_LAUNCH_ACTION, null) ?: return null
        val id = prefs.getString(KEY_LAUNCH_ID, null)
        val date = prefs.getString(KEY_LAUNCH_DATE, null)
        prefs.edit()
            .remove(KEY_LAUNCH_ACTION)
            .remove(KEY_LAUNCH_ID)
            .remove(KEY_LAUNCH_DATE)
            .apply()
        val out = mutableMapOf("action" to action)
        if (!id.isNullOrEmpty()) out["id"] = id
        if (!date.isNullOrEmpty()) out["date"] = date
        return out
    }

    fun launchPendingIntent(
        context: Context,
        action: String,
        requestCode: Int,
        id: String? = null,
        date: String? = null,
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("CALYX_WIDGET_ACTION", action)
            if (id != null) putExtra("CALYX_WIDGET_ID", id)
            if (date != null) putExtra("CALYX_WIDGET_DATE", date)
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    fun updateAllWidgets(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)
        val todoIds = mgr.getAppWidgetIds(ComponentName(context, TodoWidgetProvider::class.java))
        if (todoIds.isNotEmpty()) TodoWidgetProvider.updateWidgets(context, mgr, todoIds)

        val calIds = mgr.getAppWidgetIds(ComponentName(context, CalendarWidgetProvider::class.java))
        if (calIds.isNotEmpty()) CalendarWidgetProvider.updateWidgets(context, mgr, calIds)

        val cdIds = mgr.getAppWidgetIds(ComponentName(context, CountdownWidgetProvider::class.java))
        if (cdIds.isNotEmpty()) CountdownWidgetProvider().onUpdate(context, mgr, cdIds)

        val agIds = mgr.getAppWidgetIds(ComponentName(context, AgendaWidgetProvider::class.java))
        if (agIds.isNotEmpty()) AgendaWidgetProvider().onUpdate(context, mgr, agIds)

        val qaIds = mgr.getAppWidgetIds(ComponentName(context, QuickAddWidgetProvider::class.java))
        if (qaIds.isNotEmpty()) QuickAddWidgetProvider().onUpdate(context, mgr, qaIds)

        val glanceIds = mgr.getAppWidgetIds(ComponentName(context, GlanceWidgetProvider::class.java))
        if (glanceIds.isNotEmpty()) GlanceWidgetProvider.updateWidgets(context, mgr, glanceIds)

        val voiceIds = mgr.getAppWidgetIds(ComponentName(context, VoiceWidgetProvider::class.java))
        if (voiceIds.isNotEmpty()) VoiceWidgetProvider().onUpdate(context, mgr, voiceIds)
    }

    fun themeColor(snap: JSONObject?, key: String, fallback: Int): Int {
        val th = snap?.optJSONObject("theme") ?: return fallback
        return if (th.has(key)) th.optInt(key, fallback) else fallback
    }
}
