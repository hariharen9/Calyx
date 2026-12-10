package app.calyx.tracker.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import app.calyx.tracker.R

class TodoWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        updateWidgets(context, appWidgetManager, appWidgetIds)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_TOGGLE_TASK) {
            val taskId = intent.getStringExtra(EXTRA_TASK_ID) ?: return
            WidgetStore.toggleTaskOptimistic(context, taskId)
        }
    }

    companion object {
        const val ACTION_TOGGLE_TASK = "app.calyx.tracker.ACTION_TOGGLE_TASK"
        const val EXTRA_TASK_ID = "task_id"

        fun updateWidgets(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
            for (id in appWidgetIds) {
                val views = try {
                    buildViews(context, id)
                } catch (_: Throwable) {
                    RemoteViews(context.packageName, R.layout.calyx_widget_todo).apply {
                        setViewVisibility(R.id.todo_empty, View.VISIBLE)
                        setViewVisibility(R.id.todo_list, View.GONE)
                    }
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
            val accentSoft = WidgetStore.themeColor(snap, "accentSoft", WidgetStore.DEF_ACCENT_SOFT)
            val hi = WidgetStore.themeColor(snap, "hi", WidgetStore.DEF_HI)

            val views = RemoteViews(context.packageName, R.layout.calyx_widget_todo)
            views.setInt(R.id.widget_bg, "setColorFilter", surface)
            views.setTextColor(R.id.todo_title, text)
            views.setTextColor(R.id.todo_count, accent)
            views.setInt(R.id.todo_count_bg, "setColorFilter", accentSoft)
            views.setTextColor(R.id.todo_add, accent)
            views.setInt(R.id.todo_add_bg, "setColorFilter", accentSoft)
            views.setTextColor(R.id.todo_empty, muted)

            views.setOnClickPendingIntent(
                R.id.widget_root,
                WidgetStore.launchPendingIntent(context, "open_tab_tasks", 1000 + widgetId),
            )
            views.setOnClickPendingIntent(
                R.id.todo_add_wrap,
                WidgetStore.launchPendingIntent(context, "open_compose_task", 1100 + widgetId),
            )

            val tasks = snap?.optJSONArray("tasks")
            val openCount = snap?.optInt("tasksOpenCount", tasks?.length() ?: 0) ?: 0
            views.setTextViewText(R.id.todo_count, if (openCount == 0) "Clear" else "$openCount left")

            val rowIds = intArrayOf(R.id.todo_row_0, R.id.todo_row_1, R.id.todo_row_2, R.id.todo_row_3, R.id.todo_row_4)
            val checkIds = intArrayOf(R.id.todo_check_0, R.id.todo_check_1, R.id.todo_check_2, R.id.todo_check_3, R.id.todo_check_4)
            val ringIds = intArrayOf(R.id.todo_ring_0, R.id.todo_ring_1, R.id.todo_ring_2, R.id.todo_ring_3, R.id.todo_ring_4)
            val textIds = intArrayOf(R.id.todo_text_0, R.id.todo_text_1, R.id.todo_text_2, R.id.todo_text_3, R.id.todo_text_4)
            val metaIds = intArrayOf(R.id.todo_meta_0, R.id.todo_meta_1, R.id.todo_meta_2, R.id.todo_meta_3, R.id.todo_meta_4)

            val count = tasks?.length() ?: 0
            views.setViewVisibility(R.id.todo_empty, if (count == 0) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.todo_list, if (count == 0) View.GONE else View.VISIBLE)

            for (i in 0 until 5) {
                val item = if (i < count) tasks?.optJSONObject(i) else null
                if (item == null) {
                    views.setViewVisibility(rowIds[i], View.GONE)
                    continue
                }
                val taskId = item.optString("id")
                val title = item.optString("title")
                val due = item.optString("due")
                val overdue = item.optBoolean("overdue", false)
                val subsDone = item.optInt("subsDone", 0)
                val subsTotal = item.optInt("subsTotal", 0)
                val subPart = if (subsTotal > 0) " · $subsDone/$subsTotal steps" else ""

                views.setViewVisibility(rowIds[i], View.VISIBLE)
                views.setTextViewText(textIds[i], title)
                views.setTextColor(textIds[i], text)
                views.setTextViewText(metaIds[i], "$due$subPart")
                views.setTextColor(metaIds[i], if (overdue) hi else muted)
                views.setInt(ringIds[i], "setColorFilter", if (overdue) hi else accent)

                val toggleIntent = Intent(context, TodoWidgetProvider::class.java).apply {
                    action = ACTION_TOGGLE_TASK
                    putExtra(EXTRA_TASK_ID, taskId)
                }
                val togglePi = PendingIntent.getBroadcast(
                    context,
                    1200 + widgetId * 10 + i,
                    toggleIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
                views.setOnClickPendingIntent(checkIds[i], togglePi)
                views.setOnClickPendingIntent(
                    rowIds[i],
                    WidgetStore.launchPendingIntent(context, "open_item", 1300 + widgetId * 10 + i, id = taskId),
                )
            }
            return views
        }
    }
}
