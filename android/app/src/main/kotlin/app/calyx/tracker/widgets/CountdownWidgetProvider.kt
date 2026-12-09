package app.calyx.tracker.widgets

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.view.View
import android.widget.RemoteViews
import app.calyx.tracker.R

class CountdownWidgetProvider : AppWidgetProvider() {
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

        val views = RemoteViews(context.packageName, R.layout.calyx_widget_countdown)
        views.setInt(R.id.widget_bg, "setColorFilter", surface)
        views.setTextColor(R.id.cd_title, text)
        views.setTextColor(R.id.cd_date, muted)
        views.setInt(R.id.cd_emoji, "setBackgroundColor", accentSoft)
        views.setTextColor(R.id.cd_unit, muted)
        views.setTextColor(R.id.cd_next_row, muted)

        views.setOnClickPendingIntent(
            R.id.widget_root,
            WidgetStore.launchPendingIntent(context, "open_tab_until", 3000 + widgetId),
        )

        val cds = snap?.optJSONArray("countdowns")
        if (cds == null || cds.length() == 0) {
            views.setTextViewText(R.id.cd_emoji, "🎯")
            views.setTextViewText(R.id.cd_title, "No countdowns yet")
            views.setTextViewText(R.id.cd_date, "Tap to add a milestone or birthday")
            views.setTextViewText(R.id.cd_days, "+")
            views.setTextColor(R.id.cd_days, accent)
            views.setTextViewText(R.id.cd_unit, "new")
            views.setViewVisibility(R.id.cd_next_row, View.GONE)
            return views
        }

        val first = cds.getJSONObject(0)
        val days = first.optInt("days", 0)
        views.setTextViewText(R.id.cd_emoji, first.optString("emoji", "🎯"))
        views.setTextViewText(R.id.cd_title, first.optString("title"))
        views.setTextViewText(R.id.cd_date, first.optString("date"))
        if (days == 0) {
            views.setTextViewText(R.id.cd_days, "Today!")
            views.setTextColor(R.id.cd_days, accent)
            views.setTextViewText(R.id.cd_unit, "is the day")
        } else {
            views.setTextViewText(R.id.cd_days, "${days}d")
            views.setTextColor(R.id.cd_days, text)
            views.setTextViewText(R.id.cd_unit, if (days == 1) "day left" else "days left")
        }

        if (cds.length() > 1) {
            val nextParts = mutableListOf<String>()
            for (i in 1 until minOf(3, cds.length())) {
                val c = cds.getJSONObject(i)
                nextParts.add("${c.optString("emoji")} ${c.optString("title")} · ${c.optInt("days")}d")
            }
            views.setTextViewText(R.id.cd_next_row, "Next: ${nextParts.joinToString("  •  ")}")
            views.setViewVisibility(R.id.cd_next_row, View.VISIBLE)
        } else {
            views.setViewVisibility(R.id.cd_next_row, View.GONE)
        }
        return views
    }
}
