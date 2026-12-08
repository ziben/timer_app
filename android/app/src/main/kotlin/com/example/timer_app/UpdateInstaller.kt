package com.example.timer_app

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

object UpdateInstaller {
    fun register(messenger: BinaryMessenger, context: Context) {
        MethodChannel(messenger, "timer_app/update").setMethodCallHandler { call, result ->
            when (call.method) {
                "getUpdateDir" -> {
                    val dir = File(context.cacheDir, "updates")
                    dir.mkdirs()
                    result.success(dir.absolutePath)
                }

                "canInstallPackages" -> {
                    result.success(
                        Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                            context.packageManager.canRequestPackageInstalls()
                    )
                }

                "openInstallSettings" -> {
                    val intent = Intent(
                        Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:${context.packageName}")
                    ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    context.startActivity(intent)
                    result.success(null)
                }

                "installApk" -> {
                    val path = call.argument<String>("path")
                    val updateDir = File(context.cacheDir, "updates").canonicalFile
                    val file = path?.let { File(it).canonicalFile }
                    if (file == null || !file.exists() || file.parentFile != updateDir) {
                        result.error("INVALID_APK", "安装包不存在", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val uri = FileProvider.getUriForFile(
                            context,
                            "${context.packageName}.updates",
                            file
                        )
                        val intent = Intent(Intent.ACTION_VIEW)
                            .setDataAndType(uri, "application/vnd.android.package-archive")
                            .addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_ACTIVITY_NEW_TASK
                            )
                        context.startActivity(intent)
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("INSTALL_FAILED", error.message, null)
                    }
                }

                else -> result.notImplemented()
            }
        }
    }
}
