package com.example.timer_app

import android.app.Notification
import android.content.Context
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.Bundle
import org.json.JSONObject

/**
 * 小米澎湃 OS 超级岛（焦点通知）适配工具。
 *
 * 通过向标准 Android Notification 的 extras 注入 `miui.focus.param` 与 `miui.focus.pics`
 * 实现灵动岛/超级岛展示；在非小米设备或未获焦点权限时，系统会自动降级为标准系统通知。
 */
object XiaomiIslandHelper {
    private const val KEY_FOCUS_PARAM = "miui.focus.param"
    private const val KEY_FOCUS_PICS = "miui.focus.pics"
    private const val PIC_APP_ICON = "miui.focus.pic_app_icon"
    private const val MAX_JSON_BYTES = 3072

    data class IslandSupportInfo(
        val isXiaomi: Boolean,
        val hyperOsVersion: String?,
        val canShowFocus: Boolean,
    )

    fun getSupportInfo(context: Context): IslandSupportInfo {
        val manufacturer = Build.MANUFACTURER.orEmpty().lowercase()
        val brand = Build.BRAND.orEmpty().lowercase()
        val hyperOsVersion = readSystemProperty("ro.mi.os.version.name")
            ?.takeIf { it.isNotBlank() }
            ?: readSystemProperty("ro.miui.ui.version.name")?.takeIf { it.isNotBlank() }

        val isXiaomi = manufacturer.contains("xiaomi") ||
            manufacturer.contains("redmi") ||
            manufacturer.contains("poco") ||
            brand.contains("xiaomi") ||
            brand.contains("redmi") ||
            brand.contains("poco") ||
            hyperOsVersion != null

        val canShowFocus = if (isXiaomi) queryCanShowFocus(context) else false
        return IslandSupportInfo(
            isXiaomi = isXiaomi,
            hyperOsVersion = hyperOsVersion,
            canShowFocus = canShowFocus,
        )
    }

    fun attachOngoingIslandExtras(
        context: Context,
        builder: Notification.Builder,
        title: String,
        subtitle: String,
        isRunning: Boolean,
        isCountdown: Boolean,
        isBreakPhase: Boolean,
        baseTimeMillis: Long,
        totalDurationMillis: Long,
        pausedDisplayText: String,
    ) {
        val timerType = when {
            isRunning && isCountdown -> -1
            isRunning && !isCountdown -> 1
            !isRunning && isCountdown -> -2
            else -> 2
        }
        val highlightColor = if (isBreakPhase) "#F2A93B" else "#2D67F6"
        val nowMillis = System.currentTimeMillis()
        val safeWhen = if (isRunning) baseTimeMillis else nowMillis

        val timerInfo = JSONObject().apply {
            put("timerType", timerType)
            put("timerWhen", safeWhen)
            put("timerSystemCurrent", nowMillis)
            if (isCountdown && totalDurationMillis > 0) {
                put("timerTotal", totalDurationMillis)
            }
        }

        val smallIslandArea = JSONObject().apply {
            put(
                "combinePicInfo",
                JSONObject().apply {
                    put("picInfo", JSONObject().apply {
                        put("type", 1)
                        put("pic", PIC_APP_ICON)
                    })
                },
            )
            if (isRunning) {
                put("timerInfo", timerInfo)
            } else {
                put(
                    "sameWidthDigitInfo",
                    JSONObject().apply {
                        put("digit", pausedDisplayText)
                        put("showHighlightColor", true)
                    },
                )
            }
        }

        val bigIslandArea = JSONObject().apply {
            put(
                "imageTextInfoLeft",
                JSONObject().apply {
                    put("type", 1)
                    put(
                        "picInfo",
                        JSONObject().apply {
                            put("type", 1)
                            put("pic", PIC_APP_ICON)
                        },
                    )
                    put(
                        "textInfo",
                        JSONObject().apply {
                            put("title", title)
                            put("content", subtitle)
                            put("showHighlightColor", true)
                        },
                    )
                },
            )
            if (isRunning) {
                put("timerInfo", timerInfo)
            } else {
                put(
                    "sameWidthDigitInfo",
                    JSONObject().apply {
                        put("digit", pausedDisplayText)
                        put("showHighlightColor", true)
                    },
                )
            }
        }

        val paramV2 = JSONObject().apply {
            put("business", "timer")
            put("ticker", title)
            put("tickerPic", PIC_APP_ICON)
            put("updatable", true)
            put("enableFloat", false)
            put(
                "baseInfo",
                JSONObject().apply {
                    put("type", 1)
                    put("title", title)
                    put("content", subtitle)
                    put("colorTitle", highlightColor)
                    put("picFunction", PIC_APP_ICON)
                },
            )
            put("timerInfo", timerInfo)
            put(
                "param_island",
                JSONObject().apply {
                    put("islandProperty", 1)
                    put("highlightColor", highlightColor)
                    put("smallIslandArea", smallIslandArea)
                    put("bigIslandArea", bigIslandArea)
                },
            )
        }

        val payload = JSONObject().apply {
            put("param_v2", paramV2)
        }.toString()

        applyExtras(context, builder, payload)
    }

    fun attachAlarmIslandExtras(
        context: Context,
        builder: Notification.Builder,
        title: String,
        body: String,
        isRinging: Boolean,
    ) {
        val highlightColor = "#D94F5C"
        val statusText = if (isRinging) "响铃中" else "已完成"

        val smallIslandArea = JSONObject().apply {
            put(
                "combinePicInfo",
                JSONObject().apply {
                    put("picInfo", JSONObject().apply {
                        put("type", 1)
                        put("pic", PIC_APP_ICON)
                    })
                },
            )
            put(
                "sameWidthDigitInfo",
                JSONObject().apply {
                    put("digit", statusText)
                    put("showHighlightColor", true)
                },
            )
        }

        val bigIslandArea = JSONObject().apply {
            put(
                "imageTextInfoLeft",
                JSONObject().apply {
                    put("type", 1)
                    put(
                        "picInfo",
                        JSONObject().apply {
                            put("type", 1)
                            put("pic", PIC_APP_ICON)
                        },
                    )
                    put(
                        "textInfo",
                        JSONObject().apply {
                            put("title", title)
                            put("content", body)
                            put("showHighlightColor", true)
                        },
                    )
                },
            )
            put(
                "sameWidthDigitInfo",
                JSONObject().apply {
                    put("digit", statusText)
                    put("showHighlightColor", true)
                },
            )
        }

        val paramV2 = JSONObject().apply {
            put("business", "timer")
            put("ticker", title)
            put("tickerPic", PIC_APP_ICON)
            put("updatable", true)
            put("enableFloat", isRinging)
            if (isRinging) {
                put("timeout", 10)
            }
            put(
                "baseInfo",
                JSONObject().apply {
                    put("type", 1)
                    put("title", title)
                    put("content", body)
                    put("colorTitle", highlightColor)
                    put("picFunction", PIC_APP_ICON)
                },
            )
            put(
                "param_island",
                JSONObject().apply {
                    put("islandProperty", 1)
                    put("highlightColor", highlightColor)
                    put("smallIslandArea", smallIslandArea)
                    put("bigIslandArea", bigIslandArea)
                },
            )
        }

        val payload = JSONObject().apply {
            put("param_v2", paramV2)
        }.toString()

        applyExtras(context, builder, payload)
    }

    private fun applyExtras(
        context: Context,
        builder: Notification.Builder,
        jsonPayload: String,
    ) {
        if (jsonPayload.toByteArray(Charsets.UTF_8).size > MAX_JSON_BYTES) {
            return
        }
        val extras = Bundle().apply {
            putString(KEY_FOCUS_PARAM, jsonPayload)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && context.applicationInfo.icon != 0) {
                val picsBundle = Bundle().apply {
                    putParcelable(
                        PIC_APP_ICON,
                        Icon.createWithResource(context, context.applicationInfo.icon),
                    )
                }
                putBundle(KEY_FOCUS_PICS, picsBundle)
            }
        }
        builder.addExtras(extras)
    }

    private fun queryCanShowFocus(context: Context): Boolean {
        return try {
            val uri = Uri.parse("content://miui.statusbar.notification.public")
            val args = Bundle().apply {
                putString("package", context.packageName)
            }
            val result = context.contentResolver.call(uri, "canShowFocus", null, args)
            result?.getBoolean("canShowFocus", false) ?: false
        } catch (_: Exception) {
            false
        }
    }

    private fun readSystemProperty(key: String): String? {
        return try {
            val clazz = Class.forName("android.os.SystemProperties")
            val method = clazz.getMethod("get", String::class.java)
            method.invoke(null, key) as? String
        } catch (_: Exception) {
            null
        }
    }
}
