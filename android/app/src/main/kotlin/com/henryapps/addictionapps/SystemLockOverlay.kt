package com.henryapps.addictionapps

import android.content.Context
import android.content.pm.ApplicationInfo
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.text.Editable
import android.text.InputType
import android.text.TextWatcher
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.TextView
import org.json.JSONArray
import java.util.Calendar

/**
 * Full-screen system overlay using [WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY].
 * Cannot be bypassed with Home, Back, Recents, or App Unpinning.
 */
object SystemLockOverlay {
    @Volatile
    var isShowing: Boolean = false
        private set

    @Volatile
    var lastUrlBlockDismissedMs: Long = 0L
        private set

    private val mainHandler = Handler(Looper.getMainLooper())

    private var windowManager: WindowManager? = null
    private var rootView: LinearLayout? = null
    private var countdownText: TextView? = null
    private var finishButton: Button? = null
    private var phraseInput: EditText? = null
    private var phraseWatcher: TextWatcher? = null
    private var tickerRunnable: Runnable? = null

    private var lockUntilMillis: Long = 0L
    private var currentAlertId: String? = null
    private var requiredPhrase: String? = null
    private var phraseMatched: Boolean = true
    private var remainingSeconds: Int = 0

    fun show(
        context: Context,
        alertId: String,
        title: String? = null,
        message: String? = null,
        requiredPhrase: String? = null,
        hasTimer: Boolean? = null
    ): Boolean {
        val appCtx = context.applicationContext
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(appCtx)) {
            return false
        }

        if (Looper.myLooper() != Looper.getMainLooper()) {
            mainHandler.post {
                show(appCtx, alertId, title, message, requiredPhrase, hasTimer)
            }
            return true
        }

        if (isShowing) return true

        val preset = resolvePreset(alertId)
        val resolvedTitle = title ?: preset.title
        val resolvedMessage = message ?: preset.message
        val resolvedPhrase = requiredPhrase ?: preset.requiredPhrase
        val useTimer = hasTimer ?: preset.hasTimer

        this.currentAlertId = alertId
        this.requiredPhrase = resolvedPhrase
        this.phraseMatched = resolvedPhrase == null
        this.lockUntilMillis = if (useTimer) resolveLockUntilMillis(appCtx) else 0L
        this.remainingSeconds = computeRemainingSeconds(this.lockUntilMillis)

        val wm = appCtx.getSystemService(Context.WINDOW_SERVICE) as? WindowManager ?: return false
        windowManager = wm

        val container = buildOverlayView(
            context = appCtx,
            title = resolvedTitle,
            message = resolvedMessage,
            accentColor = preset.accentColor,
            phrase = resolvedPhrase
        )
        rootView = container

        val layoutType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            layoutType,
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_FULLSCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.CENTER
            softInputMode = WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE
        }

        try {
            wm.addView(container, params)
            isShowing = true
            updateUiState()
            if (remainingSeconds > 0) {
                startTicker()
            }
            return true
        } catch (_: Exception) {
            cleanupReferences()
            return false
        }
    }

    fun dismiss() {
        if (Looper.myLooper() != Looper.getMainLooper()) {
            mainHandler.post { dismiss() }
            return
        }
        if (currentAlertId == "urlBlock") {
            lastUrlBlockDismissedMs = System.currentTimeMillis()
        }
        val wm = windowManager
        val view = rootView
        if (wm != null && view != null) {
            try {
                wm.removeViewImmediate(view)
            } catch (_: Exception) {
            }
        }
        cleanupReferences()
    }

    private fun cleanupReferences() {
        tickerRunnable?.let { mainHandler.removeCallbacks(it) }
        tickerRunnable = null
        mainHandler.removeCallbacksAndMessages(null)

        phraseWatcher?.let { watcher ->
            phraseInput?.removeTextChangedListener(watcher)
        }
        phraseWatcher = null
        phraseInput = null
        countdownText = null
        finishButton = null
        rootView = null
        windowManager = null
        currentAlertId = null
        isShowing = false
    }

    private fun buildOverlayView(
        context: Context,
        title: String,
        message: String,
        accentColor: Int,
        phrase: String?
    ): LinearLayout {
        val density = context.resources.displayMetrics.density
        fun dp(value: Int): Int = (value * density).toInt()

        val root = object : LinearLayout(context) {
            override fun dispatchKeyEvent(event: KeyEvent?): Boolean {
                if (event?.keyCode == KeyEvent.KEYCODE_BACK) {
                    return true // Absorb back key while overlay is active
                }
                return super.dispatchKeyEvent(event)
            }
        }.apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(24), dp(32), dp(24), dp(32))
            setBackgroundColor(Color.parseColor("#F5121212"))
            isFocusableInTouchMode = true
            requestFocus()
        }

        val titleView = TextView(context).apply {
            text = title
            textSize = 24f
            setTypeface(null, Typeface.BOLD)
            setTextColor(accentColor)
            gravity = Gravity.CENTER
        }
        root.addView(titleView)

        val msgView = TextView(context).apply {
            text = message
            textSize = 15f
            setTextColor(Color.parseColor("#FFE0E0E0"))
            gravity = Gravity.CENTER
            setPadding(0, dp(8), 0, dp(20))
        }
        root.addView(msgView)

        val timerView = TextView(context).apply {
            textSize = 46f
            setTypeface(null, Typeface.BOLD)
            setTextColor(Color.WHITE)
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, dp(16))
        }
        countdownText = timerView
        root.addView(timerView)

        if (phrase != null) {
            val promptView = TextView(context).apply {
                text = "Ketik persis:\n\"$phrase\""
                textSize = 14f
                setTextColor(Color.parseColor("#FFCCCCCC"))
                gravity = Gravity.CENTER
                setPadding(0, 0, 0, dp(10))
            }
            root.addView(promptView)

            val inputBg = GradientDrawable().apply {
                setColor(Color.parseColor("#FF1E1E1E"))
                setStroke(dp(1), Color.parseColor("#FF666666"))
                cornerRadius = dp(8).toFloat()
            }
            val editText = EditText(context).apply {
                hint = "Ketik di sini..."
                setHintTextColor(Color.parseColor("#FF888888"))
                setTextColor(Color.WHITE)
                background = inputBg
                setPadding(dp(14), dp(12), dp(14), dp(12))
                inputType = InputType.TYPE_CLASS_TEXT
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply {
                    bottomMargin = dp(18)
                }
            }
            val watcher = object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {}
                override fun afterTextChanged(s: Editable?) {
                    val text = s?.toString()?.trim()?.lowercase() ?: ""
                    phraseMatched = text == phrase.lowercase()
                    updateUiState()
                }
            }
            editText.addTextChangedListener(watcher)
            phraseInput = editText
            phraseWatcher = watcher
            root.addView(editText)
        }

        val doneBtn = Button(context).apply {
            text = "Selesai"
            setAllCaps(false)
            textSize = 15f
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            )
            setOnClickListener {
                if (remainingSeconds == 0 && phraseMatched) {
                    dismiss()
                }
            }
        }
        finishButton = doneBtn
        root.addView(doneBtn)

        val isDebuggable = (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        if (isDebuggable) {
            val debugBtn = Button(context).apply {
                text = "Debug: Selesaikan Langsung"
                setAllCaps(false)
                textSize = 13f
                setTextColor(Color.parseColor("#FFAAAAAA"))
                setBackgroundColor(Color.TRANSPARENT)
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply {
                    topMargin = dp(10)
                }
                setOnClickListener {
                    forceDebugBypass(context)
                }
            }
            root.addView(debugBtn)
        }

        return root
    }

    private fun startTicker() {
        tickerRunnable?.let { mainHandler.removeCallbacks(it) }
        val runnable = object : Runnable {
            override fun run() {
                if (!isShowing) return
                remainingSeconds = computeRemainingSeconds(lockUntilMillis)
                updateUiState()
                if (remainingSeconds > 0) {
                    mainHandler.postDelayed(this, 1000L)
                }
            }
        }
        tickerRunnable = runnable
        mainHandler.postDelayed(runnable, 1000L)
    }

    private fun updateUiState() {
        val timerView = countdownText
        if (timerView != null) {
            if (remainingSeconds > 0) {
                timerView.visibility = View.VISIBLE
                val m = (remainingSeconds / 60).toString().padLeft(2, '0')
                val s = (remainingSeconds % 60).toString().padLeft(2, '0')
                timerView.text = "$m:$s"
            } else {
                timerView.visibility = View.GONE
            }
        }

        val canDismiss = remainingSeconds == 0 && phraseMatched
        finishButton?.apply {
            isEnabled = canDismiss
            alpha = if (canDismiss) 1.0f else 0.45f
            text = if (remainingSeconds > 0) "Terkunci..." else "Selesai"
        }
    }

    private fun forceDebugBypass(context: Context) {
        val prefs = context.getSharedPreferences(NativeConstants.PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putLong("flutter.lock_until_millis", 0L)
            .putLong(
                "flutter.debug_bypass_until_millis",
                System.currentTimeMillis() + 2 * 60_000L
            )
            .apply()
        dismiss()
    }

    private fun computeRemainingSeconds(untilMillis: Long): Int {
        val diff = untilMillis - System.currentTimeMillis()
        if (diff <= 0L) return 0
        return ((diff + 999L) / 1000L).toInt()
    }

    private fun resolveLockUntilMillis(context: Context): Long {
        val prefs = context.getSharedPreferences(NativeConstants.PREFS_NAME, Context.MODE_PRIVATE)
        val nowMillis = System.currentTimeMillis()
        var lockUntil = prefs.getLong("flutter.lock_until_millis", 0L)
        if (lockUntil > nowMillis) return lockUntil

        val raw = prefs.getString("flutter.lock_schedules", "[]") ?: "[]"
        try {
            val arr = JSONArray(raw)
            val cal = Calendar.getInstance()
            for (i in 0 until arr.length()) {
                val obj = arr.getJSONObject(i)
                val h = obj.getInt("hour")
                val m = obj.getInt("minute")
                val d = obj.getInt("durationMinutes")

                val startToday = (cal.clone() as Calendar).apply {
                    set(Calendar.HOUR_OF_DAY, h)
                    set(Calendar.MINUTE, m)
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                }.timeInMillis
                val endToday = startToday + d * 60_000L
                if (nowMillis in startToday until endToday && endToday > lockUntil) {
                    lockUntil = endToday
                }

                val startYesterday = startToday - 86_400_000L
                val endYesterday = startYesterday + d * 60_000L
                if (nowMillis in startYesterday until endYesterday && endYesterday > lockUntil) {
                    lockUntil = endYesterday
                }
            }
        } catch (_: Exception) {
        }
        return lockUntil
    }

    private data class AlertPreset(
        val title: String,
        val message: String,
        val accentColor: Int,
        val requiredPhrase: String?,
        val hasTimer: Boolean
    )

    private fun resolvePreset(alertId: String): AlertPreset {
        return when (alertId) {
            "antiSmoke" -> AlertPreset(
                title = "JANGAN MEROKOK",
                message = "Tahan dorongan ini. Paru-parumu lebih penting.",
                accentColor = Color.parseColor("#FFF44336"),
                requiredPhrase = "saya berhenti merokok hari ini",
                hasTimer = false
            )
            "shalatNow" -> AlertPreset(
                title = "WAKTUNYA SHALAT",
                message = "HP dikunci sementara. Ambil wudhu dan kerjakan shalat.",
                accentColor = Color.parseColor("#FF4CAF50"),
                requiredPhrase = null,
                hasTimer = true
            )
            "phoneLock" -> AlertPreset(
                title = "HP DIKUNCI",
                message = "Fokus dulu sampai waktu habis.",
                accentColor = Color.parseColor("#FF448AFF"),
                requiredPhrase = null,
                hasTimer = true
            )
            else -> AlertPreset(
                title = "AKSES DIBLOKIR",
                message = "Situs ini ada di daftar laranganmu. Kembali fokus.",
                accentColor = Color.parseColor("#FFFF9800"),
                requiredPhrase = "saya pilih fokus",
                hasTimer = false
            )
        }
    }

    private fun String.padLeft(length: Int, padChar: Char): String {
        if (this.length >= length) return this
        return padChar.toString().repeat(length - this.length) + this
    }
}
