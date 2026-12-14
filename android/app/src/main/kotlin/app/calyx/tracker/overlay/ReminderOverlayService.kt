package app.calyx.tracker.overlay

import android.app.Service
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import android.text.TextUtils
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import app.calyx.tracker.MainActivity

/**
 * TickTick-style floating bottom card drawn over other apps via WindowManager.
 * Supports collapsed, expanded (notes + Snooze/Reschedule/More), and
 * "Marked as done" + Undo micro-states.
 */
class ReminderOverlayService : Service() {
    private var wm: WindowManager? = null
    private var rootView: View? = null
    private val handler = Handler(Looper.getMainLooper())
    private var autoDismissRunnable: Runnable? = null

    private var title: String = ""
    private var subtitle: String = ""
    private var notes: String = ""
    private var itemId: String = ""
    private var date: String = ""
    private var kind: String = "reminder"
    private var expanded: Boolean = false
    private var completed: Boolean = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (!Settings.canDrawOverlays(this) || intent == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        title = intent.getStringExtra("title") ?: "Reminder"
        subtitle = intent.getStringExtra("subtitle") ?: "Due now"
        notes = intent.getStringExtra("notes") ?: ""
        itemId = intent.getStringExtra("itemId") ?: ""
        date = intent.getStringExtra("date") ?: ""
        kind = intent.getStringExtra("kind") ?: "reminder"
        expanded = false
        completed = false
        autoDismissRunnable?.let { handler.removeCallbacks(it) }

        showCard()
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        autoDismissRunnable?.let { handler.removeCallbacks(it) }
        removeCard()
        super.onDestroy()
    }

    private fun dp(v: Int): Int = TypedValue.applyDimension(
        TypedValue.COMPLEX_UNIT_DIP,
        v.toFloat(),
        resources.displayMetrics,
    ).toInt()

    private fun pillBg(color: Int, radiusDp: Int, strokeColor: Int? = null): GradientDrawable {
        return GradientDrawable().apply {
            setColor(color)
            cornerRadius = dp(radiusDp).toFloat()
            if (strokeColor != null) setStroke(dp(1), strokeColor)
        }
    }

    private fun showCard() {
        removeCard()
        val windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
        wm = windowManager

        val container = FrameLayout(this).apply {
            setPadding(dp(14), dp(8), dp(14), dp(22))
        }

        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = pillBg(0xF2191C24.toInt(), 22, 0x33FFFFFF)
            setPadding(dp(16), dp(14), dp(16), dp(16))
            elevation = dp(16).toFloat()
        }

        if (completed) {
            card.addView(buildCompletedRow())
        } else {
            card.addView(buildHeaderRow())
            card.addView(buildTitleRow())
            if (expanded && notes.isNotEmpty()) {
                card.addView(
                    TextView(this).apply {
                        text = notes
                        setTextColor(0xFFB4B9C9.toInt())
                        textSize = 13f
                        maxLines = 3
                        ellipsize = TextUtils.TruncateAt.END
                        setPadding(0, dp(8), 0, dp(4))
                    },
                )
            }
            card.addView(buildActionsRow())
            if (expanded) {
                card.addView(buildExpandedActions())
            }
        }

        container.addView(
            card,
            FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            ),
        )

        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
        }

        rootView = container
        windowManager.addView(container, params)
    }

    private fun buildHeaderRow(): View {
        return LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, 0, 0, dp(10))

            addView(
                TextView(context).apply {
                    text = "✓"
                    setTextColor(Color.WHITE)
                    textSize = 11f
                    typeface = Typeface.DEFAULT_BOLD
                    gravity = Gravity.CENTER
                    background = pillBg(0xFF4F6BFF.toInt(), 6)
                },
                LinearLayout.LayoutParams(dp(20), dp(20)),
            )

            addView(
                TextView(context).apply {
                    text = "Calyx · now"
                    setTextColor(0xFFB8BED0.toInt())
                    textSize = 12.5f
                    setPadding(dp(8), 0, 0, 0)
                },
                LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f),
            )

            addView(
                TextView(context).apply {
                    text = if (expanded) "⌄" else "⌃"
                    setTextColor(0xFFD1D5E3.toInt())
                    textSize = 16f
                    gravity = Gravity.CENTER
                    setPadding(dp(8), dp(2), dp(8), dp(2))
                    setOnClickListener {
                        expanded = !expanded
                        showCard()
                    }
                },
            )

            addView(
                TextView(context).apply {
                    text = "✕"
                    setTextColor(0xFF8C92A4.toInt())
                    textSize = 14f
                    gravity = Gravity.CENTER
                    setPadding(dp(8), dp(2), dp(2), dp(2))
                    setOnClickListener { stopSelf() }
                },
            )
        }
    }

    private fun buildTitleRow(): View {
        return LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, 0, 0, dp(14))

            addView(
                View(context).apply {
                    background = pillBg(Color.TRANSPARENT, 11, 0xFF8C92A4.toInt())
                    setOnClickListener { onMarkDone() }
                },
                LinearLayout.LayoutParams(dp(22), dp(22)),
            )

            val col = LinearLayout(context).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(dp(12), 0, 0, 0)
                addView(
                    TextView(context).apply {
                        text = title
                        setTextColor(Color.WHITE)
                        textSize = 16.5f
                        typeface = Typeface.DEFAULT_BOLD
                        maxLines = 2
                        ellipsize = TextUtils.TruncateAt.END
                    },
                )
                if (subtitle.isNotEmpty()) {
                    addView(
                        TextView(context).apply {
                            text = subtitle
                            setTextColor(0xFF9EA4B8.toInt())
                            textSize = 13f
                            setPadding(0, dp(2), 0, 0)
                        },
                    )
                }
            }
            addView(col, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        }
    }

    private fun buildActionsRow(): View {
        return LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL

            val doneBtn = TextView(context).apply {
                text = "✓  Mark Done"
                setTextColor(Color.WHITE)
                textSize = 14.5f
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                background = pillBg(0xFF4F6BFF.toInt(), 24)
                setPadding(dp(16), dp(11), dp(16), dp(11))
                setOnClickListener { onMarkDone() }
            }
            addView(doneBtn, LinearLayout.LayoutParams(0, dp(44), 1f))

            if (!expanded) {
                addView(
                    TextView(context).apply {
                        text = "⏰"
                        textSize = 16f
                        gravity = Gravity.CENTER
                        background = pillBg(0xFF262A36.toInt(), 22, 0x22FFFFFF)
                        setOnClickListener { onSnooze(10) }
                    },
                    LinearLayout.LayoutParams(dp(44), dp(44)).apply {
                        marginStart = dp(8)
                    },
                )

                addView(
                    TextView(context).apply {
                        text = "•••"
                        setTextColor(0xFFD1D5E3.toInt())
                        textSize = 13f
                        gravity = Gravity.CENTER
                        background = pillBg(0xFF262A36.toInt(), 22, 0x22FFFFFF)
                        setOnClickListener {
                            expanded = true
                            showCard()
                        }
                    },
                    LinearLayout.LayoutParams(dp(44), dp(44)).apply {
                        marginStart = dp(8)
                    },
                )
            }
        }
    }

    private fun buildExpandedActions(): View {
        return LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, dp(10), 0, 0)

            fun tile(label: String, onClick: () -> Unit): TextView {
                return TextView(context).apply {
                    text = label
                    setTextColor(0xFFE3E6F0.toInt())
                    textSize = 12.5f
                    typeface = Typeface.DEFAULT_BOLD
                    gravity = Gravity.CENTER
                    background = pillBg(0xFF262A36.toInt(), 14, 0x22FFFFFF)
                    setPadding(dp(8), dp(11), dp(8), dp(11))
                    setOnClickListener { onClick() }
                }
            }

            addView(
                tile("Snooze 1h") { onSnooze(60) },
                LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f),
            )
            addView(
                tile("Tomorrow") { onRescheduleTomorrow() },
                LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply {
                    marginStart = dp(8)
                },
            )
            addView(
                tile("Open") { onOpenApp() },
                LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply {
                    marginStart = dp(8)
                },
            )
        }
    }

    private fun buildCompletedRow(): View {
        return LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(2), dp(4), dp(2), dp(4))

            addView(
                TextView(context).apply {
                    text = "✓"
                    setTextColor(Color.WHITE)
                    textSize = 13f
                    typeface = Typeface.DEFAULT_BOLD
                    gravity = Gravity.CENTER
                    background = pillBg(0xFF22C55E.toInt(), 14)
                },
                LinearLayout.LayoutParams(dp(28), dp(28)),
            )

            addView(
                TextView(context).apply {
                    text = "Marked as done"
                    setTextColor(Color.WHITE)
                    textSize = 14.5f
                    typeface = Typeface.DEFAULT_BOLD
                    setPadding(dp(12), 0, 0, 0)
                },
                LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f),
            )

            addView(
                TextView(context).apply {
                    text = "Undo"
                    setTextColor(0xFF7B93FF.toInt())
                    textSize = 14f
                    typeface = Typeface.DEFAULT_BOLD
                    setPadding(dp(10), dp(6), dp(10), dp(6))
                    setOnClickListener { onUndoDone() }
                },
            )

            addView(
                TextView(context).apply {
                    text = "✕"
                    setTextColor(0xFF9EA4B8.toInt())
                    textSize = 14f
                    setPadding(dp(6), dp(6), dp(4), dp(6))
                    setOnClickListener { stopSelf() }
                },
            )
        }
    }

    private fun onMarkDone() {
        if (itemId.isNotEmpty()) {
            ReminderOverlayStore.dispatchAction(this, "done", itemId, date, kind)
        }
        completed = true
        showCard()
        val r = Runnable { stopSelf() }
        autoDismissRunnable = r
        handler.postDelayed(r, 2800)
    }

    private fun onUndoDone() {
        autoDismissRunnable?.let { handler.removeCallbacks(it) }
        if (itemId.isNotEmpty()) {
            ReminderOverlayStore.dispatchAction(this, "undo", itemId, date, kind)
        }
        completed = false
        showCard()
    }

    private fun onSnooze(minutes: Int) {
        if (itemId.isNotEmpty()) {
            ReminderOverlayStore.dispatchAction(this, "snooze", itemId, date, kind, minutes)
            ReminderOverlayStore.scheduleSnoozeOverlay(
                this,
                title,
                subtitle,
                notes,
                itemId,
                date,
                kind,
                minutes,
            )
        }
        stopSelf()
    }

    private fun onRescheduleTomorrow() {
        if (itemId.isNotEmpty()) {
            ReminderOverlayStore.dispatchAction(this, "tomorrow", itemId, date, kind)
        }
        stopSelf()
    }

    private fun onOpenApp() {
        val intent = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            if (itemId.isNotEmpty()) {
                putExtra("calyx.openItemId", itemId)
            }
        }
        startActivity(intent)
        stopSelf()
    }

    private fun removeCard() {
        val v = rootView ?: return
        rootView = null
        try {
            wm?.removeView(v)
        } catch (_: Throwable) {
        }
    }
}
