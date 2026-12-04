package com.example.timer_app

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.RingtoneManager
import android.os.Build
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "timer_app/alert")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "playCountdownFinished" -> {
                        try {
                            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                            RingtoneManager.getRingtone(applicationContext, uri)?.play()
                            result.success(null)
                        } catch (error: Exception) {
                            result.error("ALERT_FAILED", error.message, null)
                        }
                    }

                    "setKeepScreenOn" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        runOnUiThread {
                            if (enabled) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            }
                            result.success(null)
                        }
                    }

                    "scheduleCountdownNotification" -> {
                        try {
                            val triggerAtMillis =
                                (call.argument<Number>("triggerAtMillis"))?.toLong()
                            if (triggerAtMillis == null) {
                                result.error("INVALID_ARGS", "triggerAtMillis is required", null)
                                return@setMethodCallHandler
                            }
                            val title = call.argument<String>("title") ?: "倒计时结束"
                            val body = call.argument<String>("body") ?: "本次专注已完成，点击查看记录"

                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                                PackageManager.PERMISSION_GRANTED
                            ) {
                                requestPermissions(
                                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                    NOTIFICATION_PERMISSION_REQUEST_CODE,
                                )
                            }

                            val alarmManager =
                                getSystemService(Context.ALARM_SERVICE) as AlarmManager
                            val pendingIntent = buildCountdownPendingIntent(title, body)
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                                if (alarmManager.canScheduleExactAlarms()) {
                                    alarmManager.setExactAndAllowWhileIdle(
                                        AlarmManager.RTC_WAKEUP,
                                        triggerAtMillis,
                                        pendingIntent,
                                    )
                                } else {
                                    alarmManager.setAndAllowWhileIdle(
                                        AlarmManager.RTC_WAKEUP,
                                        triggerAtMillis,
                                        pendingIntent,
                                    )
                                }
                            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                alarmManager.setExactAndAllowWhileIdle(
                                    AlarmManager.RTC_WAKEUP,
                                    triggerAtMillis,
                                    pendingIntent,
                                )
                            } else {
                                alarmManager.setExact(
                                    AlarmManager.RTC_WAKEUP,
                                    triggerAtMillis,
                                    pendingIntent,
                                )
                            }
                            result.success(null)
                        } catch (error: Exception) {
                            result.error("SCHEDULE_FAILED", error.message, null)
                        }
                    }

                    "cancelCountdownNotification" -> {
                        try {
                            val alarmManager =
                                getSystemService(Context.ALARM_SERVICE) as AlarmManager
                            alarmManager.cancel(buildCountdownPendingIntent(null, null))
                            val notificationManager =
                                getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                            notificationManager.cancel(CountdownAlarmReceiver.NOTIFICATION_ID)
                            result.success(null)
                        } catch (error: Exception) {
                            result.error("CANCEL_FAILED", error.message, null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun buildCountdownPendingIntent(title: String?, body: String?): PendingIntent {
        val intent = Intent(applicationContext, CountdownAlarmReceiver::class.java).apply {
            if (title != null) putExtra(CountdownAlarmReceiver.EXTRA_TITLE, title)
            if (body != null) putExtra(CountdownAlarmReceiver.EXTRA_BODY, body)
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        return PendingIntent.getBroadcast(
            applicationContext,
            CountdownAlarmReceiver.NOTIFICATION_ID,
            intent,
            flags,
        )
    }

    companion object {
        private const val NOTIFICATION_PERMISSION_REQUEST_CODE = 1002
    }
}
