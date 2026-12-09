package app.calyx.tracker

import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import app.calyx.tracker.widgets.WidgetStore
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/// `FlutterFragmentActivity` is required by `permission_handler` and by the
/// full-screen alarm flow. A loud alarm opens this activity with the
/// `CALYX_RING` extra; the Dart side then shows the ring screen.
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        intent?.let {
            relayAlarmIntent(it)
            WidgetStore.saveLaunchAction(this, it)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        relayAlarmIntent(intent)
        WidgetStore.saveLaunchAction(this, intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "calyx.permissions")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "canScheduleExactAlarms" -> {
                        val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
                            am.canScheduleExactAlarms()
                        } else {
                            true
                        }
                        result.success(allowed)
                    }
                    "openExactAlarms" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            startActivity(
                                Intent(
                                    Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                    Uri.parse("package:$packageName"),
                                )
                            )
                        }
                        result.success(null)
                    }
                    "canUseFullScreenIntent" -> {
                        val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                            nm.canUseFullScreenIntent()
                        } else {
                            true
                        }
                        result.success(allowed)
                    }
                    "openFullScreenIntent" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                            startActivity(
                                Intent(
                                    Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                                    Uri.parse("package:$packageName"),
                                )
                            )
                        }
                        result.success(null)
                    }
                    "openUrl" -> {
                        val url = call.argument<String>("url")
                        if (url != null) {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        val widgetsChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "calyx.widgets")
        widgetsChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "syncSnapshot" -> {
                    val json = call.arguments as? String
                    if (json != null) WidgetStore.saveSnapshot(this, json)
                    result.success(null)
                }
                "consumePendingToggles" -> {
                    result.success(WidgetStore.consumePendingToggles(this))
                }
                "consumeLaunchAction" -> {
                    result.success(WidgetStore.consumeLaunchAction(this))
                }
                else -> result.notImplemented()
            }
        }
        WidgetStore.liveActionHandler = { action, id, date ->
            val args = mutableMapOf("action" to action)
            if (id != null) args["id"] = id
            if (date != null) args["date"] = date
            runOnUiThread { widgetsChannel.invokeMethod("onWidgetAction", args) }
        }
        WidgetStore.liveToggleHandler = { taskId ->
            runOnUiThread { widgetsChannel.invokeMethod("onWidgetToggle", taskId) }
        }
    }

    override fun onDestroy() {
        WidgetStore.liveActionHandler = null
        WidgetStore.liveToggleHandler = null
        super.onDestroy()
    }

    private fun relayAlarmIntent(intent: Intent) {
        if (!intent.getBooleanExtra("CALYX_RING", false)) return
        intent.putExtra("calyx.alarm", true)
    }
}
