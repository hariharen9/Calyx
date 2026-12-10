package app.calyx.tracker.widgets

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.view.View
import android.widget.RemoteViews
import app.calyx.tracker.R
import java.util.Calendar

class CalendarWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        updateWidgets(context, appWidgetManager, appWidgetIds)
    }

    companion object {
        private val DOW_IDS = intArrayOf(
            R.id.cal_dow_0, R.id.cal_dow_1, R.id.cal_dow_2, R.id.cal_dow_3,
            R.id.cal_dow_4, R.id.cal_dow_5, R.id.cal_dow_6,
        )

        private val TODAY_BG_IDS = intArrayOf(
            R.id.cal_today_bg_0, R.id.cal_today_bg_1, R.id.cal_today_bg_2, R.id.cal_today_bg_3, R.id.cal_today_bg_4, R.id.cal_today_bg_5, R.id.cal_today_bg_6,
            R.id.cal_today_bg_7, R.id.cal_today_bg_8, R.id.cal_today_bg_9, R.id.cal_today_bg_10, R.id.cal_today_bg_11, R.id.cal_today_bg_12, R.id.cal_today_bg_13,
            R.id.cal_today_bg_14, R.id.cal_today_bg_15, R.id.cal_today_bg_16, R.id.cal_today_bg_17, R.id.cal_today_bg_18, R.id.cal_today_bg_19, R.id.cal_today_bg_20,
            R.id.cal_today_bg_21, R.id.cal_today_bg_22, R.id.cal_today_bg_23, R.id.cal_today_bg_24, R.id.cal_today_bg_25, R.id.cal_today_bg_26, R.id.cal_today_bg_27,
            R.id.cal_today_bg_28, R.id.cal_today_bg_29, R.id.cal_today_bg_30, R.id.cal_today_bg_31, R.id.cal_today_bg_32, R.id.cal_today_bg_33, R.id.cal_today_bg_34,
            R.id.cal_today_bg_35, R.id.cal_today_bg_36, R.id.cal_today_bg_37, R.id.cal_today_bg_38, R.id.cal_today_bg_39, R.id.cal_today_bg_40, R.id.cal_today_bg_41,
        )

        private val CELL_IDS = intArrayOf(
            R.id.cal_cell_0, R.id.cal_cell_1, R.id.cal_cell_2, R.id.cal_cell_3, R.id.cal_cell_4, R.id.cal_cell_5, R.id.cal_cell_6,
            R.id.cal_cell_7, R.id.cal_cell_8, R.id.cal_cell_9, R.id.cal_cell_10, R.id.cal_cell_11, R.id.cal_cell_12, R.id.cal_cell_13,
            R.id.cal_cell_14, R.id.cal_cell_15, R.id.cal_cell_16, R.id.cal_cell_17, R.id.cal_cell_18, R.id.cal_cell_19, R.id.cal_cell_20,
            R.id.cal_cell_21, R.id.cal_cell_22, R.id.cal_cell_23, R.id.cal_cell_24, R.id.cal_cell_25, R.id.cal_cell_26, R.id.cal_cell_27,
            R.id.cal_cell_28, R.id.cal_cell_29, R.id.cal_cell_30, R.id.cal_cell_31, R.id.cal_cell_32, R.id.cal_cell_33, R.id.cal_cell_34,
            R.id.cal_cell_35, R.id.cal_cell_36, R.id.cal_cell_37, R.id.cal_cell_38, R.id.cal_cell_39, R.id.cal_cell_40, R.id.cal_cell_41,
        )

        private val DOT_IDS = intArrayOf(
            R.id.cal_dot_0, R.id.cal_dot_1, R.id.cal_dot_2, R.id.cal_dot_3, R.id.cal_dot_4, R.id.cal_dot_5, R.id.cal_dot_6,
            R.id.cal_dot_7, R.id.cal_dot_8, R.id.cal_dot_9, R.id.cal_dot_10, R.id.cal_dot_11, R.id.cal_dot_12, R.id.cal_dot_13,
            R.id.cal_dot_14, R.id.cal_dot_15, R.id.cal_dot_16, R.id.cal_dot_17, R.id.cal_dot_18, R.id.cal_dot_19, R.id.cal_dot_20,
            R.id.cal_dot_21, R.id.cal_dot_22, R.id.cal_dot_23, R.id.cal_dot_24, R.id.cal_dot_25, R.id.cal_dot_26, R.id.cal_dot_27,
            R.id.cal_dot_28, R.id.cal_dot_29, R.id.cal_dot_30, R.id.cal_dot_31, R.id.cal_dot_32, R.id.cal_dot_33, R.id.cal_dot_34,
            R.id.cal_dot_35, R.id.cal_dot_36, R.id.cal_dot_37, R.id.cal_dot_38, R.id.cal_dot_39, R.id.cal_dot_40, R.id.cal_dot_41,
        )

        fun updateWidgets(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
            for (id in appWidgetIds) {
                val views = try {
                    buildViews(context, id)
                } catch (_: Throwable) {
                    RemoteViews(context.packageName, R.layout.calyx_widget_calendar)
                }
                appWidgetManager.updateAppWidget(id, views)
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
            views.setInt(R.id.cal_today_count_bg, "setColorFilter", accentSoft)
            views.setTextColor(R.id.cal_add, accent)
            views.setInt(R.id.cal_add_bg, "setColorFilter", accentSoft)

            views.setOnClickPendingIntent(
                R.id.widget_root,
                WidgetStore.launchPendingIntent(context, "open_tab_cal", 2000 + widgetId),
            )
            views.setOnClickPendingIntent(
                R.id.cal_add_wrap,
                WidgetStore.launchPendingIntent(context, "open_compose_event", 2100 + widgetId),
            )

            val cal = snap?.optJSONObject("calendar")
            val weekStart = cal?.optInt("weekStart", 1) ?: 1
            val dowLetters = arrayOf("S", "M", "T", "W", "T", "F", "S")
            for (i in 0 until 7) {
                val idx = (weekStart + i) % 7
                views.setTextViewText(DOW_IDS[i], dowLetters[idx])
                views.setTextColor(DOW_IDS[i], if (idx == 0 || idx == 6) accent else muted)
            }

            if (cal != null) {
                views.setTextViewText(R.id.cal_month, cal.optString("monthLabel"))
                val todayCount = cal.optInt("todayCount", 0)
                views.setTextViewText(R.id.cal_today_count, "$todayCount today")

                val cells = cal.optJSONArray("cells")
                if (cells != null) {
                    for (i in 0 until minOf(42, cells.length())) {
                        val cell = cells.optJSONObject(i) ?: continue
                        val day = cell.optInt("day")
                        val inMonth = cell.optBoolean("inMonth", true)
                        val isToday = cell.optBoolean("isToday", false)
                        val hasItems = cell.optBoolean("hasItems", false)

                        views.setTextViewText(CELL_IDS[i], "$day")
                        if (isToday) {
                            views.setViewVisibility(TODAY_BG_IDS[i], View.VISIBLE)
                            views.setInt(TODAY_BG_IDS[i], "setColorFilter", accent)
                            views.setTextColor(CELL_IDS[i], onAccent)
                        } else {
                            views.setViewVisibility(TODAY_BG_IDS[i], View.GONE)
                            views.setTextColor(CELL_IDS[i], if (inMonth) text else muted)
                        }

                        if (hasItems && !isToday) {
                            views.setViewVisibility(DOT_IDS[i], View.VISIBLE)
                            views.setInt(DOT_IDS[i], "setColorFilter", accent)
                        } else {
                            views.setViewVisibility(DOT_IDS[i], View.INVISIBLE)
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

                val calFirst = (now.clone() as Calendar).apply { set(Calendar.DAY_OF_MONTH, 1) }
                val todayDay = now.get(Calendar.DAY_OF_MONTH)
                val todayMonth = now.get(Calendar.MONTH)
                val off = (calFirst.get(Calendar.DAY_OF_WEEK) - 1 - weekStart + 7) % 7
                calFirst.add(Calendar.DAY_OF_MONTH, -off)
                for (i in 0 until 42) {
                    val d = calFirst.get(Calendar.DAY_OF_MONTH)
                    val inMonth = calFirst.get(Calendar.MONTH) == todayMonth
                    val isToday = inMonth && d == todayDay
                    views.setTextViewText(CELL_IDS[i], "$d")
                    views.setViewVisibility(TODAY_BG_IDS[i], if (isToday) View.VISIBLE else View.GONE)
                    if (isToday) {
                        views.setInt(TODAY_BG_IDS[i], "setColorFilter", accent)
                        views.setTextColor(CELL_IDS[i], onAccent)
                    } else {
                        views.setTextColor(CELL_IDS[i], if (inMonth) text else muted)
                    }
                    views.setViewVisibility(DOT_IDS[i], View.INVISIBLE)
                    calFirst.add(Calendar.DAY_OF_MONTH, 1)
                }
            }
            return views
        }
    }
}
