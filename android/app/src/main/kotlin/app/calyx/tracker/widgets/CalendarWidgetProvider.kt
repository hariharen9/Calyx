package app.calyx.tracker.widgets

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews
import app.calyx.tracker.R
import java.util.Calendar

class CalendarWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, buildViews(context, id))
        }
    }

    private fun buildViews(context: Context, widgetId: Int): RemoteViews {
        val snap = WidgetStore.getSnapshot(context)
        val surface = WidgetStore.themeColor(snap, "surface", WidgetStore.DEF_SURFACE)
        val text = WidgetStore.themeColor(snap, "text", WidgetStore.DEF_TEXT)
        val muted = WidgetStore.themeColor(snap, "muted", WidgetStore.DEF_MUTED)
        val accent = WidgetStore.themeColor(snap, "accent", WidgetStore.DEF_ACCENT)
        val onAccent = WidgetStore.themeColor(snap, "onAccent", WidgetStore.DEF_ON_ACCENT)
        val accentSoft = WidgetStore.themeColor(snap, "accentSoft", WidgetStore.DEF_ACCENT_SOFT)

        val views = RemoteViews(context.packageName, R.layout.calyx_widget_calendar)
        views.setInt(R.id.widget_bg, "setColorFilter", surface)
        views.setTextColor(R.id.cal_month, text)
        views.setTextColor(R.id.cal_today_count, accent)
        views.setInt(R.id.cal_today_count, "setBackgroundColor", accentSoft)
        views.setTextColor(R.id.cal_add, accent)
        views.setInt(R.id.cal_add, "setBackgroundColor", accentSoft)

        views.setOnClickPendingIntent(
            R.id.widget_root,
            WidgetStore.launchPendingIntent(context, "open_tab_cal", 2000 + widgetId),
        )
        views.setOnClickPendingIntent(
            R.id.cal_add,
            WidgetStore.launchPendingIntent(context, "open_compose_event", 2100 + widgetId),
        )

        val cal = snap?.optJSONObject("calendar")
        val weekStart = cal?.optInt("weekStart", 1) ?: 1
        val dowLetters = arrayOf("S", "M", "T", "W", "T", "F", "S")
        for (i in 0 until 7) {
            val dowId = context.resources.getIdentifier("cal_dow_$i", "id", context.packageName)
            val idx = (weekStart + i) % 7
            views.setTextViewText(dowId, dowLetters[idx])
            views.setTextColor(dowId, if (idx == 0 || idx == 6) accent else muted)
        }

        if (cal != null) {
            views.setTextViewText(R.id.cal_month, cal.optString("monthLabel"))
            val todayCount = cal.optInt("todayCount", 0)
            views.setTextViewText(R.id.cal_today_count, "$todayCount today")

            val cells = cal.optJSONArray("cells")
            if (cells != null) {
                for (i in 0 until minOf(42, cells.length())) {
                    val cell = cells.getJSONObject(i)
                    val day = cell.optInt("day")
                    val inMonth = cell.optBoolean("inMonth", true)
                    val isToday = cell.optBoolean("isToday", false)
                    val hasItems = cell.optBoolean("hasItems", false)

                    val cellId = context.resources.getIdentifier("cal_cell_$i", "id", context.packageName)
                    val dotId = context.resources.getIdentifier("cal_dot_$i", "id", context.packageName)

                    views.setTextViewText(cellId, "$day")
                    if (isToday) {
                        views.setInt(cellId, "setBackgroundResource", R.drawable.calyx_widget_circle_bg)
                        views.setInt(cellId, "setBackgroundColor", accent)
                        views.setTextColor(cellId, onAccent)
                    } else {
                        views.setInt(cellId, "setBackgroundColor", Color.TRANSPARENT)
                        views.setTextColor(cellId, if (inMonth) text else muted)
                    }

                    if (hasItems && !isToday) {
                        views.setViewVisibility(dotId, View.VISIBLE)
                        views.setInt(dotId, "setColorFilter", accent)
                    } else {
                        views.setViewVisibility(dotId, View.INVISIBLE)
                    }
                }
            }
        } else {
            val now = Calendar.getInstance()
            val monthNames = arrayOf(
                "January", "February", "March", "April", "May", "June",
                "July", "August", "September", "October", "November", "December",
            )
            views.setTextViewText(R.id.cal_month, "${monthNames[now.get(Calendar.MONTH)]} ${now.get(Calendar.YEAR)}")
            views.setTextViewText(R.id.cal_today_count, "Open")
        }
        return views
    }
}
