package app.calyx.tracker.widgets

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import app.calyx.tracker.R

/// One-tap voice capture. Tapping anywhere opens Calyx with the voice sheet
/// already listening; the understanding happens in Dart.
class VoiceWidgetProvider : AppWidgetProvider() {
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

        val views = RemoteViews(context.packageName, R.layout.calyx_widget_voice)
        views.setInt(R.id.voice_bg, "setColorFilter", surface)
        views.setInt(R.id.voice_circle, "setColorFilter", accentSoft)
        views.setInt(R.id.voice_mic, "setColorFilter", accent)
        views.setTextColor(R.id.voice_title, text)
        views.setTextColor(R.id.voice_sub, muted)
        views.setTextColor(R.id.voice_hint, muted)
        views.setOnClickPendingIntent(
            R.id.voice_root,
            WidgetStore.launchPendingIntent(context, "open_voice", 6000 + widgetId),
        )
        return views
    }
}
