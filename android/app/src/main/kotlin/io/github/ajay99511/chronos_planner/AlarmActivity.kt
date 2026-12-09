package io.github.ajay99511.chronos_planner

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextClock
import android.widget.TextView
import androidx.lifecycle.Observer
import com.gdelataillade.alarm.alarm.AlarmReceiver
import com.gdelataillade.alarm.alarm.AlarmService
import com.gdelataillade.alarm.services.AlarmRingingLiveData

/**
 * The screen a ringing alarm shows over the lock screen, with Stop and Snooze.
 *
 * Native, not Flutter, on purpose (ADR 0017). The full-screen intent that
 * opens it usually starts a process with no Flutter engine; opening the
 * Flutter app instead booted the whole engine to draw two buttons, and the
 * app's activity cannot show over the keyguard, so the user had to unlock and
 * open Chronos to reach them. This draws a handful of framework views, costs
 * nothing until an alarm rings, and is gone the moment it is resolved.
 *
 * Everything it shows comes from the launching intent (see
 * `AlarmService.ACTION_RING`). Stop and Snooze are the same broadcasts the
 * notification's buttons send, so both paths resolve an alarm identically
 * and Dart hears about it the same way.
 */
class AlarmActivity : Activity() {
    private var alarmId: Int = NO_ALARM

    /**
     * Whether the ringing state has been seen true since this screen opened.
     * The state is process-wide and may still read false from the previous
     * alarm for a moment after a new one starts; finishing on that stale
     * value would close the screen before it was ever seen.
     */
    private var seenRinging = false

    private val ringingObserver = Observer<Boolean> { ringing ->
        if (ringing == true) {
            seenRinging = true
        } else if (seenRinging) {
            // Resolved elsewhere: the notification, the app, or the sound ended.
            finish()
        }
    }

    private lateinit var titleView: TextView
    private lateinit var bodyView: TextView
    private lateinit var snoozeButton: Button
    private lateinit var stopButton: Button

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        showOverLockScreen()
        setContentView(buildContent())
        present(intent)
        AlarmRingingLiveData.instance.observeForever(ringingObserver)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        // singleInstance: a second alarm while this one shows reuses the screen.
        setIntent(intent)
        seenRinging = false
        present(intent)
    }

    override fun onDestroy() {
        AlarmRingingLiveData.instance.removeObserver(ringingObserver)
        super.onDestroy()
    }

    private fun present(intent: Intent) {
        alarmId = intent.getIntExtra(AlarmService.EXTRA_ALARM_ID, NO_ALARM)
        // Opened from a notification left behind by an alarm that has since
        // ended, with the service gone: there is nothing to resolve.
        if (alarmId == NO_ALARM || AlarmService.instance == null) {
            finish()
            return
        }
        titleView.text = intent.getStringExtra(AlarmService.EXTRA_ALARM_TITLE)
            ?.takeIf { it.isNotBlank() } ?: getString(R.string.alarm_screen_default_title)
        val body = intent.getStringExtra(AlarmService.EXTRA_ALARM_BODY).orEmpty()
        bodyView.text = body
        bodyView.visibility = if (body.isBlank()) View.GONE else View.VISIBLE

        stopButton.text = intent.getStringExtra(AlarmService.EXTRA_ALARM_STOP_LABEL)
            ?.takeIf { it.isNotBlank() } ?: getString(R.string.alarm_screen_stop)
        // Null exactly when the notification offers no snooze either.
        val snoozeLabel = intent.getStringExtra(AlarmService.EXTRA_ALARM_SNOOZE_LABEL)
        snoozeButton.text = snoozeLabel.orEmpty()
        snoozeButton.visibility = if (snoozeLabel.isNullOrBlank()) View.GONE else View.VISIBLE
    }

    private fun resolve(action: String) {
        sendBroadcast(
            Intent(this, AlarmReceiver::class.java).apply {
                this.action = action
                putExtra("id", alarmId)
            }
        )
        finish()
    }

    private fun showOverLockScreen() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            )
        }
        // Only while this window is visible; released with it.
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    private fun buildContent(): View {
        val pad = dp(32)
        return LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(pad, pad, pad, pad)
            setBackgroundColor(BACKGROUND)

            addView(
                TextClock(context).apply {
                    format12Hour = "h:mm"
                    format24Hour = "HH:mm"
                    setTextColor(Color.WHITE)
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 72f)
                    typeface = Typeface.create("sans-serif-light", Typeface.NORMAL)
                    gravity = Gravity.CENTER
                }
            )
            titleView = TextView(context).apply {
                setTextColor(Color.WHITE)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 26f)
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                setPadding(0, dp(24), 0, dp(8))
            }
            addView(titleView)
            bodyView = TextView(context).apply {
                setTextColor(SECONDARY_TEXT)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
                gravity = Gravity.CENTER
            }
            addView(bodyView)

            snoozeButton = actionButton(SNOOZE_COLOR) {
                resolve(AlarmReceiver.ACTION_ALARM_SNOOZE)
            }
            addView(snoozeButton, buttonParams(top = dp(56)))
            stopButton = actionButton(STOP_COLOR) {
                resolve(AlarmReceiver.ACTION_ALARM_STOP)
            }
            addView(stopButton, buttonParams(top = dp(16)))
        }
    }

    private fun actionButton(color: Int, onClick: () -> Unit) = Button(this).apply {
        setTextColor(Color.WHITE)
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f)
        isAllCaps = false
        minHeight = dp(64)
        background = GradientDrawable().apply {
            cornerRadius = dp(32).toFloat()
            setColor(color)
        }
        setOnClickListener { onClick() }
    }

    private fun buttonParams(top: Int) = LinearLayout.LayoutParams(
        LinearLayout.LayoutParams.MATCH_PARENT,
        LinearLayout.LayoutParams.WRAP_CONTENT,
    ).apply { topMargin = top }

    private fun dp(value: Int): Int =
        (value * resources.displayMetrics.density).toInt()

    private companion object {
        const val NO_ALARM = -1
        val BACKGROUND = Color.rgb(0x0B, 0x0F, 0x1A)
        val SECONDARY_TEXT = Color.rgb(0xB0, 0xB8, 0xC8)
        val SNOOZE_COLOR = Color.rgb(0x2A, 0x33, 0x47)
        val STOP_COLOR = Color.rgb(0x00, 0x7A, 0xFF)
    }
}
