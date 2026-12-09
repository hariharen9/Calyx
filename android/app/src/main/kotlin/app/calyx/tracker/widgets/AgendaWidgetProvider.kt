package app.calyx.tracker.widgets

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.view.View
import android.widget.RemoteViews
import app.calyx.tracker.R

class AgendaWidgetProvider : AppWidgetProvider() {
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
        val accentSoft = WidgetStore.themeColor(snap, "accentSoft", WidgetStore.DEF_ACCENT_SOFT)

        val views = RemoteViews(context.packageName, R.layout.calyx_widget_agenda)
        views.setInt(R.id.widget_bg, "setColorFilter", surface)
        views.setTextColor(R.id.agenda_title, text)
        views.setTextColor(R.id.agenda_add, accent)
        views.setInt(R.id.agenda_add, "setBackgroundColor", accentSoft)
        views.setTextColor(R.id.agenda_empty, muted)

        views.setOnClickPendingIntent(
            R.id.widget_root,
            WidgetStore.launchPendingIntent(context, "open_tab_agenda", 4000 + widgetId),
        )
        views.setOnClickPendingIntent(
            R.id.agenda_add,
            WidgetStore.launchPendingIntent(context, "open_compose_event", 4100 + widgetId),
        )

        val agenda = snap?.optJSONArray("agenda")
        val rowIds = intArrayOf(R.id.agenda_row_0, R.id.agenda_row_1, R.id.agenda_row_2, R.id.agenda_row_3, R.id.agenda_row_4)
        val barIds = intArrayOf(R.id.agenda_bar_0, R.id.agenda_bar_1, R.id.agenda_bar_2, R.id.agenda_bar_3, R.id.agenda_bar_4)
        val textIds = intArrayOf(R.id.agenda_text_0, R.id.agenda_text_1, R.id.agenda_text_2, R.id.agenda_text_3, R.id.agenda_text_4)
        val metaIds = intArrayOf(R.id.agenda_meta_0, R.id.agenda_meta_1, R.id.agenda_meta_2, R.id.agenda_meta_3, R.id.agenda_meta_4)

        val count = agenda?.length() ?: 0
        views.setViewVisibility(R.id.agenda_empty, if (count == 0) View.VISIBLE else View.GONE)
        views.setViewVisibility(R.id.agenda_list, if (count == 0) View.GONE else View.VISIBLE)

        for (i in 0 until 5) {
            if (i >= count) {
                views.setViewVisibility(rowIds[i], View.GONE)
                continue
            }
            val item = agenda!!.getJSONObject(i)
            val id = item.optString("id")
            val date = item.optString("date")
            val title = item.optString("title")
            val dayLabel = item.optString("dayLabel")
            val time = item.optString("time")
            val color = item.optInt("color", accent)

            views.setViewVisibility(rowIds[i], View.VISIBLE)
            views.setTextViewText(textIds[i], title)
            views.setTextColor(textIds[i], text)
            views.setTextViewText(metaIds[i], "$dayLabel · $time")
            views.setTextColor(metaIds[i], muted)
            views.setInt(barIds[i], "setColorFilter", color)

            views.setOnClickPendingIntent(
                rowIds[i],
                WidgetStore.launchPendingIntent(context, "open_item", 4200 + widgetId * 10 + i, id = id, date = date),
            )
        }
        return views
    }
}
