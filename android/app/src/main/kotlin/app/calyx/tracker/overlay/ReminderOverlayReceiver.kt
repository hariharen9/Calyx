package app.calyx.tracker.overlay

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Settings

class ReminderOverlayReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (!Settings.canDrawOverlays(context)) return
        val title = intent.getStringExtra("title") ?: return
        val serviceIntent = Intent(context, ReminderOverlayService::class.java).apply {
            putExtra("title", title)
            putExtra("subtitle", intent.getStringExtra("subtitle") ?: "")
            putExtra("notes", intent.getStringExtra("notes") ?: "")
            putExtra("itemId", intent.getStringExtra("itemId") ?: "")
            putExtra("date", intent.getStringExtra("date") ?: "")
            putExtra("kind", intent.getStringExtra("kind") ?: "reminder")
        }
        context.startService(serviceIntent)
    }
}
