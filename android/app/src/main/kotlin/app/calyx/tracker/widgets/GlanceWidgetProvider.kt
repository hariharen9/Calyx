package app.calyx.tracker.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.view.View
import android.widget.RemoteViews
import app.calyx.tracker.R
import org.json.JSONArray
import java.util.Calendar

class GlanceWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        updateWidgets(context, appWidgetManager, appWidgetIds)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val widgetId = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
        if (widgetId == AppWidgetManager.INVALID_APPWIDGET_ID) return
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val snap = WidgetStore.getSnapshot(context)
        val count = snap?.optJSONObject("glance")?.optJSONArray("blocks")?.length() ?: 0
        when (intent.action) {
            ACTION_PREV -> {
                if (count > 0) {
                    val cur = prefs.getInt(keySel(widgetId), -1)
                    val next = if (cur <= 0) count - 1 else cur - 1
                    prefs.edit().putInt(keySel(widgetId), next).apply()
                }
                updateWidgets(context, AppWidgetManager.getInstance(context), intArrayOf(widgetId))
            }
            ACTION_NEXT -> {
                if (count > 0) {
                    val cur = prefs.getInt(keySel(widgetId), -1)
                    val next = if (cur < 0 || cur >= count - 1) 0 else cur + 1
                    prefs.edit().putInt(keySel(widgetId), next).apply()
                }
                updateWidgets(context, AppWidgetManager.getInstance(context), intArrayOf(widgetId))
            }
            ACTION_LIVE -> {
                prefs.edit().putInt(keySel(widgetId), -1).apply()
                updateWidgets(context, AppWidgetManager.getInstance(context), intArrayOf(widgetId))
            }
        }
    }

    companion object {
        private const val PREFS = "calyx_widgets"
        const val ACTION_PREV = "app.calyx.tracker.GLANCE_PREV"
        const val ACTION_NEXT = "app.calyx.tracker.GLANCE_NEXT"
        const val ACTION_LIVE = "app.calyx.tracker.GLANCE_LIVE"

        private fun keySel(widgetId: Int) = "glance_sel_$widgetId"

        fun updateWidgets(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
            for (id in appWidgetIds) {
                val views = try {
                    buildViews(context, id)
                } catch (_: Throwable) {
                    RemoteViews(context.packageName, R.layout.calyx_widget_glance)
                }
                appWidgetManager.updateAppWidget(id, views)
            }
        }

        private fun buildViews(context: Context, widgetId: Int): RemoteViews {
            val snap = WidgetStore.getSnapshot(context)
            val surface = WidgetStore.themeColor(snap, "surface", WidgetStore.DEF_SURFACE)
            val surface2 = WidgetStore.themeColor(snap, "surface2", WidgetStore.DEF_SURFACE2)
            val text = WidgetStore.themeColor(snap, "text", WidgetStore.DEF_TEXT)
            val muted = WidgetStore.themeColor(snap, "muted", WidgetStore.DEF_MUTED)
            val accent = WidgetStore.themeColor(snap, "accent", WidgetStore.DEF_ACCENT)
            val accentSoft = WidgetStore.themeColor(snap, "accentSoft", WidgetStore.DEF_ACCENT_SOFT)
            val hair = WidgetStore.themeColor(snap, "hair", 0xFFE2E8E5.toInt())

            val views = RemoteViews(context.packageName, R.layout.calyx_widget_glance)
            views.setInt(R.id.widget_bg, "setColorFilter", surface)
            views.setTextColor(R.id.glance_title, text)
            views.setTextColor(R.id.glance_cal_btn, accent)
            views.setInt(R.id.glance_prev_bg, "setColorFilter", surface2)
            views.setTextColor(R.id.glance_prev, text)
            views.setInt(R.id.glance_next_bg, "setColorFilter", surface2)
            views.setTextColor(R.id.glance_next, text)

            views.setTextColor(R.id.glance_h9, muted)
            views.setTextColor(R.id.glance_h12, muted)
            views.setTextColor(R.id.glance_h15, muted)
            views.setTextColor(R.id.glance_h18, muted)
            views.setTextColor(R.id.glance_h21, muted)

            views.setInt(R.id.glance_divider, "setColorFilter", hair)
            views.setInt(R.id.glance_sep_1, "setColorFilter", hair)
            views.setInt(R.id.glance_sep_2, "setColorFilter", hair)

            views.setTextColor(R.id.glance_events_val, text)
            views.setTextColor(R.id.glance_events_lbl, muted)
            views.setTextColor(R.id.glance_tasks_val, text)
            views.setTextColor(R.id.glance_tasks_lbl, muted)
            views.setTextColor(R.id.glance_free_val, text)
            views.setTextColor(R.id.glance_free_lbl, muted)

            // Interactive tap targets
            views.setOnClickPendingIntent(
                R.id.widget_root,
                WidgetStore.launchPendingIntent(context, "open_tab_cal", 5000 + widgetId),
            )
            views.setOnClickPendingIntent(
                R.id.glance_cal_btn,
                WidgetStore.launchPendingIntent(context, "open_tab_cal", 5010 + widgetId),
            )
            views.setOnClickPendingIntent(
                R.id.glance_stat_events,
                WidgetStore.launchPendingIntent(context, "open_tab_cal", 5020 + widgetId),
            )
            views.setOnClickPendingIntent(
                R.id.glance_stat_tasks,
                WidgetStore.launchPendingIntent(context, "open_tab_tasks", 5030 + widgetId),
            )
            views.setOnClickPendingIntent(
                R.id.glance_stat_free,
                WidgetStore.launchPendingIntent(context, "open_compose_event", 5040 + widgetId),
            )

            views.setOnClickPendingIntent(
                R.id.glance_prev_wrap,
                actionPendingIntent(context, ACTION_PREV, widgetId, 5100 + widgetId),
            )
            views.setOnClickPendingIntent(
                R.id.glance_next_wrap,
                actionPendingIntent(context, ACTION_NEXT, widgetId, 5200 + widgetId),
            )
            views.setOnClickPendingIntent(
                R.id.glance_live_wrap,
                actionPendingIntent(context, ACTION_LIVE, widgetId, 5300 + widgetId),
            )

            val glance = snap?.optJSONObject("glance")
            val eventsCount = glance?.optInt("eventsCount", 0) ?: 0
            val tasksDone = glance?.optInt("tasksDone", 0) ?: 0
            val tasksTotal = glance?.optInt("tasksTotal", 0) ?: 0
            val freeLabel = glance?.optString("freeLabel", "Open") ?: "Open"

            views.setTextViewText(R.id.glance_events_val, "$eventsCount")
            views.setTextViewText(R.id.glance_tasks_val, "$tasksDone/$tasksTotal")
            views.setTextViewText(R.id.glance_free_val, freeLabel)

            val blocks = glance?.optJSONArray("blocks")
            val blockCount = blocks?.length() ?: 0
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            var selIdx = prefs.getInt(keySel(widgetId), -1)
            if (selIdx >= blockCount) selIdx = -1

            val calNow = Calendar.getInstance()
            val liveMin = calNow.get(Calendar.HOUR_OF_DAY) * 60 + calNow.get(Calendar.MINUTE)
            var needleMin = liveMin

            if (selIdx >= 0 && blocks != null) {
                val b = blocks.optJSONObject(selIdx)
                if (b != null) {
                    val startMin = b.optInt("startMin", liveMin)
                    val endMin = b.optInt("endMin", startMin + 30)
                    needleMin = (startMin + endMin) / 2
                    val title = b.optString("title")
                    val time = b.optString("time")
                    val loc = b.optString("loc")
                    val summary = if (loc.isNotEmpty()) "$time · $title ($loc)" else "$time · $title"
                    views.setViewVisibility(R.id.glance_inspector_row, View.VISIBLE)
                    views.setTextViewText(R.id.glance_inspector_text, summary)
                    views.setTextColor(R.id.glance_inspector_text, text)
                    views.setInt(R.id.glance_live_bg, "setColorFilter", accentSoft)
                    views.setTextColor(R.id.glance_live_btn, accent)
                    val itemId = b.optString("id")
                    if (itemId.isNotEmpty()) {
                        views.setOnClickPendingIntent(
                            R.id.glance_inspector_text,
                            WidgetStore.launchPendingIntent(context, "open_item", 5400 + widgetId, id = itemId),
                        )
                    }
                } else {
                    views.setViewVisibility(R.id.glance_inspector_row, View.GONE)
                }
            } else {
                views.setViewVisibility(R.id.glance_inspector_row, View.GONE)
            }

            val bmp = renderTimelineBitmap(
                blocks = blocks,
                selectedIndex = selIdx,
                needleMin = needleMin,
                trackColor = surface2,
                hairColor = hair,
                needleColor = if (selIdx >= 0) accent else text,
                fallbackAccent = accent,
            )
            views.setImageViewBitmap(R.id.glance_timeline_img, bmp)
            return views
        }

        private fun actionPendingIntent(context: Context, action: String, widgetId: Int, reqCode: Int): PendingIntent {
            val intent = Intent(context, GlanceWidgetProvider::class.java).apply {
                this.action = action
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId)
            }
            return PendingIntent.getBroadcast(
                context,
                reqCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        private fun renderTimelineBitmap(
            blocks: JSONArray?,
            selectedIndex: Int,
            needleMin: Int,
            trackColor: Int,
            hairColor: Int,
            needleColor: Int,
            fallbackAccent: Int,
        ): Bitmap {
            val w = 720
            val h = 110
            val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bmp)

            val trackTop = 18f
            val trackBottom = h - 10f
            val trackRadius = 22f
            val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = trackColor }
            canvas.drawRoundRect(RectF(0f, trackTop, w.toFloat(), trackBottom), trackRadius, trackRadius, trackPaint)

            // Hour gridlines for 9, 12, 15, 18, 21 over 07:00 (420m) .. 23:00 (1380m)
            val s0 = 420f
            val span = 960f
            val gridPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = hairColor
                strokeWidth = 2f
            }
            for (hr in intArrayOf(9, 12, 15, 18, 21)) {
                val x = ((hr * 60f - s0) / span).coerceIn(0f, 1f) * w
                canvas.drawLine(x, trackTop + 8f, x, trackBottom - 8f, gridPaint)
            }

            // Event & reminder blocks
            if (blocks != null) {
                val pad = 10f
                for (i in 0 until blocks.length()) {
                    val b = blocks.optJSONObject(i) ?: continue
                    val startMin = b.optInt("startMin", 540).toFloat()
                    val endMin = b.optInt("endMin", (startMin + 30).toInt()).toFloat()
                    val isReminder = b.optBoolean("isReminder", false)
                    val color = b.optInt("color", fallbackAccent)
                    val left = ((startMin - s0) / span).coerceIn(0f, 1f) * w
                    val right = ((endMin - s0) / span).coerceIn(0f, 1f) * w
                    val blockW = if (isReminder) 12f else maxOf(14f, right - left)

                    val alpha = if (selectedIndex >= 0 && selectedIndex != i) 115 else 210
                    val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                        this.color = (color and 0x00FFFFFF) or (alpha shl 24)
                    }
                    val rect = RectF(
                        left,
                        trackTop + pad,
                        minOf(w.toFloat(), left + blockW),
                        trackBottom - pad,
                    )
                    canvas.drawRoundRect(rect, 12f, 12f, p)

                    if (selectedIndex == i) {
                        val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                            this.color = color
                            style = Paint.Style.STROKE
                            strokeWidth = 4f
                        }
                        canvas.drawRoundRect(rect, 12f, 12f, ring)
                    }
                }
            }

            // Live / Scrub needle + top knob
            val nx = ((needleMin.toFloat() - s0) / span).coerceIn(0.02f, 0.98f) * w
            val needlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = needleColor
                strokeWidth = 6f
                strokeCap = Paint.Cap.ROUND
            }
            canvas.drawLine(nx, 14f, nx, trackBottom + 4f, needlePaint)
            canvas.drawCircle(nx, 14f, 11f, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = needleColor })

            return bmp
        }
    }
}
