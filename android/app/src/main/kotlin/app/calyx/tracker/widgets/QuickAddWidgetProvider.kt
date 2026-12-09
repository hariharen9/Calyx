package app.calyx.tracker.widgets

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import app.calyx.tracker.R

class QuickAddWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, buildViews(context, id))
        }
    }

    private fun buildViews(context: Context, widgetId: Int): RemoteViews {
        val snap = WidgetStore.getSnapshot(context)
        val surface = WidgetStore.themeColor(snap, "surface", WidgetStore.DEF_SURFACE)
        val surface2 = WidgetStore.themeColor(snap, "surface2", WidgetStore.DEF_SURFACE2)
        val muted = WidgetStore.themeColor(snap, "muted", WidgetStore.DEF_MUTED)
        val accent = WidgetStore.themeColor(snap, "accent", WidgetStore.DEF_ACCENT)
        val onAccent = WidgetStore.themeColor(snap, "onAccent", WidgetStore.DEF_ON_ACCENT)
        val accentSoft = WidgetStore.themeColor(snap, "accentSoft", WidgetStore.DEF_ACCENT_SOFT)

        val views = RemoteViews(context.packageName, R.layout.calyx_widget_quick_add)
        views.setInt(R.id.widget_bg, "setColorFilter", surface)
        views.setInt(R.id.qa_command, "setBackgroundColor", surface2)
        views.setTextColor(R.id.qa_spark, accent)
        views.setTextColor(R.id.qa_hint, muted)

        views.setInt(R.id.qa_task, "setBackgroundColor", accentSoft)
        views.setTextColor(R.id.qa_task, accent)
        views.setInt(R.id.qa_event, "setBackgroundColor", accent)
        views.setTextColor(R.id.qa_event, onAccent)

        views.setOnClickPendingIntent(
            R.id.qa_command,
            WidgetStore.launchPendingIntent(context, "open_command", 5000 + widgetId),
        )
        views.setOnClickPendingIntent(
            R.id.qa_task,
            WidgetStore.launchPendingIntent(context, "open_compose_task", 5100 + widgetId),
        )
        views.setOnClickPendingIntent(
            R.id.qa_event,
            WidgetStore.launchPendingIntent(context, "open_compose_event", 5200 + widgetId),
        )
        return views
    }
}
