package com.example.timer_app

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager

/**
 * 闹钟音频与震动控制器，支持自定义音频 URI、回退默认铃声及 10 秒自动停止。
 */
object AlarmSoundManager {
    const val DEFAULT_ALARM_DURATION_MS = 10_000L

    private val mainHandler = Handler(Looper.getMainLooper())
    private var mediaPlayer: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var autoStopRunnable: Runnable? = null
    private var ringEndElapsedMs: Long = 0L
    private var ringing: Boolean = false

    var onStateChanged: ((isRinging: Boolean, remainingSeconds: Int) -> Unit)? = null

    fun start(
        context: Context,
        soundUriString: String?,
        durationMs: Long = DEFAULT_ALARM_DURATION_MS,
        onAutoStopped: (() -> Unit)? = null,
    ) {
        val appContext = context.applicationContext
        val safeDurationMs = durationMs.coerceAtLeast(1_000L)

        mainHandler.post {
            stopInternal(notify = false)

            val played = tryStartMediaPlayer(appContext, soundUriString)
            if (!played && !soundUriString.isNullOrBlank()) {
                tryStartMediaPlayer(appContext, null)
            }
            startVibration(appContext)

            ringing = true
            ringEndElapsedMs = SystemClock.elapsedRealtime() + safeDurationMs
            val remainingSec = ((safeDurationMs + 999L) / 1000L).toInt()
            onStateChanged?.invoke(true, remainingSec)

            val runnable = Runnable {
                stopInternal(notify = true)
                onAutoStopped?.invoke()
            }
            autoStopRunnable = runnable
            mainHandler.postDelayed(runnable, safeDurationMs)
        }
    }

    fun stop(context: Context? = null) {
        mainHandler.post {
            val wasRinging = ringing
            stopInternal(notify = wasRinging)
            if (context != null) {
                TimerNotificationHelper.cancelAlarmNotification(context.applicationContext)
            }
        }
    }

    fun isRinging(): Boolean = ringing

    fun remainingSeconds(): Int {
        if (!ringing) return 0
        val leftMs = ringEndElapsedMs - SystemClock.elapsedRealtime()
        if (leftMs <= 0L) return 0
        return ((leftMs + 999L) / 1000L).toInt()
    }

    private fun stopInternal(notify: Boolean) {
        autoStopRunnable?.let { mainHandler.removeCallbacks(it) }
        autoStopRunnable = null

        mediaPlayer?.let { player ->
            try {
                if (player.isPlaying) {
                    player.stop()
                }
            } catch (_: Exception) {
            }
            try {
                player.reset()
            } catch (_: Exception) {
            }
            try {
                player.release()
            } catch (_: Exception) {
            }
        }
        mediaPlayer = null

        vibrator?.let { vib ->
            try {
                vib.cancel()
            } catch (_: Exception) {
            }
        }
        vibrator = null

        ringing = false
        ringEndElapsedMs = 0L

        if (notify) {
            onStateChanged?.invoke(false, 0)
        }
    }

    private fun tryStartMediaPlayer(context: Context, uriString: String?): Boolean {
        val targetUri = resolveSoundUri(uriString) ?: return false
        val player = MediaPlayer()
        return try {
            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            player.setDataSource(context, targetUri)
            player.isLooping = true
            player.prepare()
            player.start()
            mediaPlayer = player
            true
        } catch (_: Exception) {
            try {
                player.release()
            } catch (_: Exception) {
            }
            false
        }
    }

    private fun resolveSoundUri(uriString: String?): Uri? {
        if (!uriString.isNullOrBlank()) {
            return try {
                Uri.parse(uriString)
            } catch (_: Exception) {
                null
            }
        }
        return RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
    }

    private fun startVibration(context: Context) {
        try {
            val vib = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val manager = context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                manager?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            } ?: return

            if (!vib.hasVibrator()) return
            vibrator = vib

            val pattern = longArrayOf(0L, 450L, 550L)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vib.vibrate(VibrationEffect.createWaveform(pattern, 0))
            } else {
                @Suppress("DEPRECATION")
                vib.vibrate(pattern, 0)
            }
        } catch (_: Exception) {
        }
    }
}
