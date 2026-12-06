package com.example.timer_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class CountdownAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val title = intent.getStringExtra(EXTRA_TITLE) ?: "倒计时结束"
        val body = intent.getStringExtra(EXTRA_BODY) ?: "本次专注已完成"
        val soundUri = intent.getStringExtra(EXTRA_SOUND_URI)
        val xiaomiIslandEnabled = intent.getBooleanExtra(EXTRA_XIAOMI_ISLAND, true)
        val notificationEnabled = intent.getBooleanExtra(EXTRA_NOTIFICATION_ENABLED, true)
        val alarmDurationMs = intent.getLongExtra(
            EXTRA_ALARM_DURATION_MS,
            AlarmSoundManager.DEFAULT_ALARM_DURATION_MS,
        )

        TimerNotificationHelper.cancelOngoingTimerNotification(context)

        AlarmSoundManager.start(
            context = context,
            soundUriString = soundUri,
            durationMs = alarmDurationMs,
            onAutoStopped = {
                if (notificationEnabled) {
                    TimerNotificationHelper.showAlarmFinishedNotification(
                        context = context.applicationContext,
                        title = title,
                        body = body,
                        xiaomiIslandEnabled = xiaomiIslandEnabled,
                        isRinging = false,
                    )
                }
            },
        )

        if (notificationEnabled) {
            TimerNotificationHelper.showAlarmFinishedNotification(
                context = context,
                title = title,
                body = body,
                xiaomiIslandEnabled = xiaomiIslandEnabled,
                isRinging = true,
            )
        }
    }

    companion object {
        const val CHANNEL_ID = "timer_countdown_channel"
        const val NOTIFICATION_ID = 1001
        const val EXTRA_TITLE = "title"
        const val EXTRA_BODY = "body"
        const val EXTRA_SOUND_URI = "soundUri"
        const val EXTRA_XIAOMI_ISLAND = "xiaomiIslandEnabled"
        const val EXTRA_NOTIFICATION_ENABLED = "notificationEnabled"
        const val EXTRA_ALARM_DURATION_MS = "alarmDurationMs"
    }
}
