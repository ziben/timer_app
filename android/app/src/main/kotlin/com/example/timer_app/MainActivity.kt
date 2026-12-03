package com.example.timer_app

import android.media.RingtoneManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "timer_app/alert")
            .setMethodCallHandler { call, result ->
                if (call.method != "playCountdownFinished") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                    RingtoneManager.getRingtone(applicationContext, uri)?.play()
                    result.success(null)
                } catch (error: Exception) {
                    result.error("ALERT_FAILED", error.message, null)
                }
            }
    }
}
