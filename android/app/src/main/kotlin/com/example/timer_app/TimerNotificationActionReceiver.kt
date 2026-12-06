package com.example.timer_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel

/**
 * 原生通知动作与响铃状态向 Flutter MethodChannel 派发的轻量桥接器。
 */
object TimerNotificationBridge {
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var channel: MethodChannel? = null

    fun attach(methodChannel: MethodChannel) {
        channel = methodChannel
    }

    fun detach(methodChannel: MethodChannel) {
        if (channel === methodChannel) {
            channel = null
        }
    }

    fun dispatchAction(action: String) {
        mainHandler.post {
            channel?.invokeMethod(
                "onNotificationAction",
                mapOf("action" to action),
            )
        }
    }

    fun dispatchAlarmState(isRinging: Boolean, remainingSeconds: Int) {
        mainHandler.post {
            channel?.invokeMethod(
                "onAlarmStateChanged",
                mapOf(
                    "isRinging" to isRinging,
                    "remainingSeconds" to remainingSeconds,
                ),
            )
        }
    }
}

/**
 * 接收系统通知栏的快捷操作广播（停止闹钟、暂停/继续/停止/跳过休息）。
 */
class TimerNotificationActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_STOP_ALARM -> {
                AlarmSoundManager.stop(context)
                TimerNotificationHelper.cancelAlarmNotification(context)
                TimerNotificationBridge.dispatchAction("stop_alarm")
            }

            ACTION_TIMER_PAUSE -> TimerNotificationBridge.dispatchAction("pause")
            ACTION_TIMER_RESUME -> TimerNotificationBridge.dispatchAction("resume")
            ACTION_TIMER_STOP -> TimerNotificationBridge.dispatchAction("stop")
            ACTION_TIMER_SKIP_BREAK -> TimerNotificationBridge.dispatchAction("skip_break")
        }
    }

    companion object {
        const val ACTION_STOP_ALARM = "com.example.timer_app.ACTION_STOP_ALARM"
        const val ACTION_TIMER_PAUSE = "com.example.timer_app.ACTION_TIMER_PAUSE"
        const val ACTION_TIMER_RESUME = "com.example.timer_app.ACTION_TIMER_RESUME"
        const val ACTION_TIMER_STOP = "com.example.timer_app.ACTION_TIMER_STOP"
        const val ACTION_TIMER_SKIP_BREAK = "com.example.timer_app.ACTION_TIMER_SKIP_BREAK"
    }
}
