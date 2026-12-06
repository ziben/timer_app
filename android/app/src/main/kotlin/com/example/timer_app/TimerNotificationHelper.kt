package com.example.timer_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build

/**
 * 统一管理计时中常驻通知与倒计时结束闹钟通知的构建与渠道配置。
 */
object TimerNotificationHelper {
    const val ONGOING_CHANNEL_ID = "timer_ongoing_channel"
    const val ALARM_CHANNEL_ID = "timer_alarm_channel"
    const val ONGOING_NOTIFICATION_ID = 1003
    const val ALARM_NOTIFICATION_ID = 1002

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        if (manager.getNotificationChannel(ONGOING_CHANNEL_ID) == null) {
            val ongoingChannel = NotificationChannel(
                ONGOING_CHANNEL_ID,
                "计时状态",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "展示当前进行中的正计时或倒计时"
                setSound(null, null)
                enableVibration(false)
                setShowBadge(false)
            }
            manager.createNotificationChannel(ongoingChannel)
        }

        if (manager.getNotificationChannel(ALARM_CHANNEL_ID) == null) {
            // 闹钟音频与 10 秒自动停止由 AlarmSoundManager 独占控制，渠道本身保持静音避免双音重叠。
            val alarmChannel = NotificationChannel(
                ALARM_CHANNEL_ID,
                "倒计时闹钟",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "倒计时结束后的闹钟提示与快捷停止"
                setSound(null, null)
                enableVibration(false)
            }
            manager.createNotificationChannel(alarmChannel)
        }
    }

    fun showOngoingTimerNotification(
        context: Context,
        title: String,
        subtitle: String,
        isRunning: Boolean,
        isCountdown: Boolean,
        isBreakPhase: Boolean,
        baseTimeMillis: Long,
        totalDurationMillis: Long,
        pausedDisplayText: String,
        xiaomiIslandEnabled: Boolean,
    ) {
        ensureChannels(context)
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, ONGOING_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        val contentText = if (isRunning) {
            subtitle
        } else if (subtitle.isNotBlank()) {
            "已暂停 · $pausedDisplayText · $subtitle"
        } else {
            "已暂停 · $pausedDisplayText"
        }

        builder
            .setSmallIcon(context.applicationInfo.icon)
            .setContentTitle(title)
            .setContentText(contentText)
            .setContentIntent(buildLaunchAppPendingIntent(context, ONGOING_NOTIFICATION_ID))
            .setOngoing(isRunning)
            .setOnlyAlertOnce(true)
            .setShowWhen(isRunning)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            builder.setVisibility(Notification.VISIBILITY_PUBLIC)
            builder.setCategory(Notification.CATEGORY_PROGRESS)
        }

        if (isRunning) {
            builder.setWhen(baseTimeMillis)
            builder.setUsesChronometer(true)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                builder.setChronometerCountDown(isCountdown)
            }
        } else {
            builder.setUsesChronometer(false)
        }

        if (isRunning) {
            addAction(
                context = context,
                builder = builder,
                iconRes = android.R.drawable.ic_media_pause,
                title = "暂停",
                action = TimerNotificationActionReceiver.ACTION_TIMER_PAUSE,
                requestCode = 2001,
            )
            if (isBreakPhase) {
                addAction(
                    context = context,
                    builder = builder,
                    iconRes = android.R.drawable.ic_media_next,
                    title = "跳过休息",
                    action = TimerNotificationActionReceiver.ACTION_TIMER_SKIP_BREAK,
                    requestCode = 2002,
                )
            } else {
                addAction(
                    context = context,
                    builder = builder,
                    iconRes = android.R.drawable.ic_delete,
                    title = "停止",
                    action = TimerNotificationActionReceiver.ACTION_TIMER_STOP,
                    requestCode = 2003,
                )
            }
        } else {
            addAction(
                context = context,
                builder = builder,
                iconRes = android.R.drawable.ic_media_play,
                title = "继续",
                action = TimerNotificationActionReceiver.ACTION_TIMER_RESUME,
                requestCode = 2004,
            )
            addAction(
                context = context,
                builder = builder,
                iconRes = android.R.drawable.ic_delete,
                title = "停止",
                action = TimerNotificationActionReceiver.ACTION_TIMER_STOP,
                requestCode = 2005,
            )
        }

        if (xiaomiIslandEnabled) {
            XiaomiIslandHelper.attachOngoingIslandExtras(
                context = context,
                builder = builder,
                title = title,
                subtitle = contentText,
                isRunning = isRunning,
                isCountdown = isCountdown,
                isBreakPhase = isBreakPhase,
                baseTimeMillis = baseTimeMillis,
                totalDurationMillis = totalDurationMillis,
                pausedDisplayText = pausedDisplayText,
            )
        }

        manager.notify(ONGOING_NOTIFICATION_ID, builder.build())
    }

    fun cancelOngoingTimerNotification(context: Context) {
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.cancel(ONGOING_NOTIFICATION_ID)
    }

    fun showAlarmFinishedNotification(
        context: Context,
        title: String,
        body: String,
        xiaomiIslandEnabled: Boolean,
        isRinging: Boolean,
    ) {
        ensureChannels(context)
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, ALARM_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        val stopIntent = buildActionPendingIntent(
            context = context,
            action = TimerNotificationActionReceiver.ACTION_STOP_ALARM,
            requestCode = 2006,
        )

        builder
            .setSmallIcon(context.applicationInfo.icon)
            .setContentTitle(title)
            .setContentText(body)
            .setContentIntent(buildLaunchAppPendingIntent(context, ALARM_NOTIFICATION_ID))
            .setAutoCancel(true)
            .setOnlyAlertOnce(!isRinging)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            builder.setVisibility(Notification.VISIBILITY_PUBLIC)
            builder.setCategory(Notification.CATEGORY_ALARM)
        }

        if (isRinging) {
            builder.setDeleteIntent(stopIntent)
            addAction(
                context = context,
                builder = builder,
                iconRes = android.R.drawable.ic_lock_silent_mode,
                title = "停止闹钟",
                action = TimerNotificationActionReceiver.ACTION_STOP_ALARM,
                requestCode = 2007,
            )
        }

        if (xiaomiIslandEnabled) {
            XiaomiIslandHelper.attachAlarmIslandExtras(
                context = context,
                builder = builder,
                title = title,
                body = body,
                isRinging = isRinging,
            )
        }

        manager.notify(ALARM_NOTIFICATION_ID, builder.build())
    }

    fun cancelAlarmNotification(context: Context) {
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.cancel(ALARM_NOTIFICATION_ID)
        manager.cancel(CountdownAlarmReceiver.NOTIFICATION_ID)
    }

    private fun addAction(
        context: Context,
        builder: Notification.Builder,
        iconRes: Int,
        title: String,
        action: String,
        requestCode: Int,
    ) {
        val pendingIntent = buildActionPendingIntent(context, action, requestCode)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val actionObj = Notification.Action.Builder(
                Icon.createWithResource(context, iconRes),
                title,
                pendingIntent,
            ).build()
            builder.addAction(actionObj)
        } else {
            @Suppress("DEPRECATION")
            builder.addAction(iconRes, title, pendingIntent)
        }
    }

    private fun buildActionPendingIntent(
        context: Context,
        action: String,
        requestCode: Int,
    ): PendingIntent {
        val intent = Intent(context, TimerNotificationActionReceiver::class.java).apply {
            this.action = action
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        return PendingIntent.getBroadcast(context, requestCode, intent, flags)
    }

    private fun buildLaunchAppPendingIntent(
        context: Context,
        requestCode: Int,
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        return PendingIntent.getActivity(context, requestCode, intent, flags)
    }
}
