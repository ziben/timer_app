package com.example.timer_app

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.provider.OpenableColumns
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var alertChannel: MethodChannel? = null
    private var pendingSoundPickResult: MethodChannel.Result? = null
    private var notificationPermissionRequestedInSession = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        UpdateInstaller.register(flutterEngine.dartExecutor.binaryMessenger, this)

        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "timer_app/alert")
        alertChannel = channel
        TimerNotificationBridge.attach(channel)
        AlarmSoundManager.onStateChanged = { isRinging, remainingSeconds ->
            TimerNotificationBridge.dispatchAlarmState(isRinging, remainingSeconds)
        }

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "playCountdownFinished" -> {
                    try {
                        AlarmSoundManager.start(
                            context = applicationContext,
                            soundUriString = null,
                            durationMs = AlarmSoundManager.DEFAULT_ALARM_DURATION_MS,
                        )
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("ALERT_FAILED", error.message, null)
                    }
                }

                "playCountdownAlarm" -> {
                    try {
                        val soundUri = call.argument<String>("soundUri")
                        val durationMs = (call.argument<Number>("durationMs"))?.toLong()
                            ?: AlarmSoundManager.DEFAULT_ALARM_DURATION_MS
                        val title = call.argument<String>("title") ?: "倒计时结束"
                        val body = call.argument<String>("body") ?: "本次专注已完成"
                        val showNotification = call.argument<Boolean>("showNotification") ?: false
                        val xiaomiIslandEnabled =
                            call.argument<Boolean>("xiaomiIslandEnabled") ?: true

                        if (showNotification) {
                            ensureNotificationPermissionIfNeeded()
                        }

                        AlarmSoundManager.start(
                            context = applicationContext,
                            soundUriString = soundUri,
                            durationMs = durationMs,
                            onAutoStopped = {
                                if (showNotification) {
                                    TimerNotificationHelper.showAlarmFinishedNotification(
                                        context = applicationContext,
                                        title = title,
                                        body = body,
                                        xiaomiIslandEnabled = xiaomiIslandEnabled,
                                        isRinging = false,
                                    )
                                }
                            },
                        )

                        if (showNotification) {
                            TimerNotificationHelper.showAlarmFinishedNotification(
                                context = applicationContext,
                                title = title,
                                body = body,
                                xiaomiIslandEnabled = xiaomiIslandEnabled,
                                isRinging = true,
                            )
                        }
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("ALARM_FAILED", error.message, null)
                    }
                }

                "stopCountdownAlarm" -> {
                    try {
                        AlarmSoundManager.stop(applicationContext)
                        TimerNotificationHelper.cancelAlarmNotification(applicationContext)
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("STOP_ALARM_FAILED", error.message, null)
                    }
                }

                "getAlarmState" -> {
                    result.success(
                        mapOf(
                            "isRinging" to AlarmSoundManager.isRinging(),
                            "remainingSeconds" to AlarmSoundManager.remainingSeconds(),
                        ),
                    )
                }

                "updateOngoingNotification" -> {
                    try {
                        ensureNotificationPermissionIfNeeded()
                        val title = call.argument<String>("title") ?: "计时助手"
                        val subtitle = call.argument<String>("subtitle") ?: ""
                        val isRunning = call.argument<Boolean>("isRunning") ?: false
                        val isCountdown = call.argument<Boolean>("isCountdown") ?: false
                        val isBreakPhase = call.argument<Boolean>("isBreakPhase") ?: false
                        val baseTimeMillis = (call.argument<Number>("baseTimeMillis"))?.toLong()
                            ?: System.currentTimeMillis()
                        val totalDurationMillis =
                            (call.argument<Number>("totalDurationMillis"))?.toLong() ?: 0L
                        val pausedDisplayText =
                            call.argument<String>("pausedDisplayText") ?: "00:00:00"
                        val xiaomiIslandEnabled =
                            call.argument<Boolean>("xiaomiIslandEnabled") ?: true

                        TimerNotificationHelper.showOngoingTimerNotification(
                            context = applicationContext,
                            title = title,
                            subtitle = subtitle,
                            isRunning = isRunning,
                            isCountdown = isCountdown,
                            isBreakPhase = isBreakPhase,
                            baseTimeMillis = baseTimeMillis,
                            totalDurationMillis = totalDurationMillis,
                            pausedDisplayText = pausedDisplayText,
                            xiaomiIslandEnabled = xiaomiIslandEnabled,
                        )
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("ONGOING_FAILED", error.message, null)
                    }
                }

                "cancelOngoingNotification" -> {
                    try {
                        TimerNotificationHelper.cancelOngoingTimerNotification(applicationContext)
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("CANCEL_ONGOING_FAILED", error.message, null)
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
                        val soundUri = call.argument<String>("soundUri")
                        val xiaomiIslandEnabled =
                            call.argument<Boolean>("xiaomiIslandEnabled") ?: true
                        val notificationEnabled =
                            call.argument<Boolean>("notificationEnabled") ?: true
                        val alarmDurationMs =
                            (call.argument<Number>("alarmDurationMs"))?.toLong()
                                ?: AlarmSoundManager.DEFAULT_ALARM_DURATION_MS

                        if (notificationEnabled) {
                            ensureNotificationPermissionIfNeeded()
                        }

                        val alarmManager =
                            getSystemService(Context.ALARM_SERVICE) as AlarmManager
                        val pendingIntent = buildCountdownPendingIntent(
                            title = title,
                            body = body,
                            soundUri = soundUri,
                            xiaomiIslandEnabled = xiaomiIslandEnabled,
                            notificationEnabled = notificationEnabled,
                            alarmDurationMs = alarmDurationMs,
                        )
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
                        alarmManager.cancel(
                            buildCountdownPendingIntent(
                                title = null,
                                body = null,
                                soundUri = null,
                                xiaomiIslandEnabled = true,
                                notificationEnabled = true,
                                alarmDurationMs = AlarmSoundManager.DEFAULT_ALARM_DURATION_MS,
                            ),
                        )
                        TimerNotificationHelper.cancelAlarmNotification(applicationContext)
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("CANCEL_FAILED", error.message, null)
                    }
                }

                "pickSystemRingtone" -> {
                    if (pendingSoundPickResult != null) {
                        result.error("PICK_IN_PROGRESS", "已有选择器正在打开", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val currentUriString = call.argument<String>("currentUri")
                        val existingUri = currentUriString
                            ?.takeIf { it.isNotBlank() }
                            ?.let { Uri.parse(it) }
                            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)

                        val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER).apply {
                            putExtra(
                                RingtoneManager.EXTRA_RINGTONE_TYPE,
                                RingtoneManager.TYPE_ALARM,
                            )
                            putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "选择闹钟铃声")
                            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
                            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
                            if (existingUri != null) {
                                putExtra(
                                    RingtoneManager.EXTRA_RINGTONE_EXISTING_URI,
                                    existingUri,
                                )
                            }
                        }
                        pendingSoundPickResult = result
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, REQUEST_CODE_PICK_RINGTONE)
                    } catch (error: Exception) {
                        pendingSoundPickResult = null
                        result.error("PICK_RINGTONE_FAILED", error.message, null)
                    }
                }

                "pickAudioFile" -> {
                    if (pendingSoundPickResult != null) {
                        result.error("PICK_IN_PROGRESS", "已有选择器正在打开", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "audio/*"
                            addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
                            )
                        }
                        pendingSoundPickResult = result
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, REQUEST_CODE_PICK_AUDIO_FILE)
                    } catch (error: Exception) {
                        pendingSoundPickResult = null
                        result.error("PICK_AUDIO_FAILED", error.message, null)
                    }
                }

                "getDeviceIslandSupport" -> {
                    val info = XiaomiIslandHelper.getSupportInfo(applicationContext)
                    result.success(
                        mapOf(
                            "isXiaomi" to info.isXiaomi,
                            "hyperOsVersion" to info.hyperOsVersion,
                            "canShowFocus" to info.canShowFocus,
                        ),
                    )
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        alertChannel?.let { TimerNotificationBridge.detach(it) }
        alertChannel = null
        AlarmSoundManager.onStateChanged = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)

        if (requestCode == REQUEST_CODE_PICK_RINGTONE) {
            val callback = pendingSoundPickResult ?: return
            pendingSoundPickResult = null
            if (resultCode != Activity.RESULT_OK || data == null) {
                callback.success(null)
                return
            }
            @Suppress("DEPRECATION")
            val uri: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI, Uri::class.java)
            } else {
                data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
            }
            if (uri == null) {
                callback.success(null)
                return
            }
            val title = try {
                RingtoneManager.getRingtone(applicationContext, uri)?.getTitle(applicationContext)
            } catch (_: Exception) {
                null
            } ?: "系统闹钟铃声"
            callback.success(mapOf("uri" to uri.toString(), "name" to title))
            return
        }

        if (requestCode == REQUEST_CODE_PICK_AUDIO_FILE) {
            val callback = pendingSoundPickResult ?: return
            pendingSoundPickResult = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                callback.success(null)
                return
            }
            val uri = data.data!!
            try {
                contentResolver.takePersistableUriPermission(
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION,
                )
            } catch (_: Exception) {
            }
            val displayName = resolveDisplayName(uri) ?: "自定义音频"
            callback.success(mapOf("uri" to uri.toString(), "name" to displayName))
        }
    }

    private fun resolveDisplayName(uri: Uri): String? {
        return try {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        if (idx >= 0) cursor.getString(idx) else null
                    } else {
                        null
                    }
                }
        } catch (_: Exception) {
            null
        } ?: uri.lastPathSegment
    }

    private fun ensureNotificationPermissionIfNeeded() {
        if (notificationPermissionRequestedInSession) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            notificationPermissionRequestedInSession = true
            requestPermissions(
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                NOTIFICATION_PERMISSION_REQUEST_CODE,
            )
        }
    }

    private fun buildCountdownPendingIntent(
        title: String?,
        body: String?,
        soundUri: String?,
        xiaomiIslandEnabled: Boolean,
        notificationEnabled: Boolean,
        alarmDurationMs: Long,
    ): PendingIntent {
        val intent = Intent(applicationContext, CountdownAlarmReceiver::class.java).apply {
            if (title != null) putExtra(CountdownAlarmReceiver.EXTRA_TITLE, title)
            if (body != null) putExtra(CountdownAlarmReceiver.EXTRA_BODY, body)
            if (soundUri != null) putExtra(CountdownAlarmReceiver.EXTRA_SOUND_URI, soundUri)
            putExtra(CountdownAlarmReceiver.EXTRA_XIAOMI_ISLAND, xiaomiIslandEnabled)
            putExtra(CountdownAlarmReceiver.EXTRA_NOTIFICATION_ENABLED, notificationEnabled)
            putExtra(CountdownAlarmReceiver.EXTRA_ALARM_DURATION_MS, alarmDurationMs)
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
        private const val REQUEST_CODE_PICK_RINGTONE = 1003
        private const val REQUEST_CODE_PICK_AUDIO_FILE = 1004
    }
}
