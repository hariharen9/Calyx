package app.calyx.tracker

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity

/// `FlutterFragmentActivity` is required by `permission_handler` and by the
/// full-screen alarm flow. A loud alarm opens this activity with the
/// `CALYX_RING` extra; the Dart side then shows the ring screen.
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        intent?.let(::relayAlarmIntent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        relayAlarmIntent(intent)
    }

    private fun relayAlarmIntent(intent: Intent) {
        if (!intent.getBooleanExtra("CALYX_RING", false)) return
        intent.putExtra("calyx.alarm", true)
    }
}