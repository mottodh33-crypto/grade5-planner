package com.modunaesin.app

import android.app.ActivityManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val DND_CHANNEL = "com.modunaesin.app/dnd"
    }

    private var dndManagedByApp: Boolean = false
    private var previousInterruptionFilter: Int? = null

    private fun notificationManager(): NotificationManager? {
        return getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
    }

    private fun isDndSupported(): Boolean {
        return Build.VERSION.SDK_INT >= Build.VERSION_CODES.M
    }

    private fun hasPolicyAccess(): Boolean {
        if (!isDndSupported()) return false
        val manager = notificationManager() ?: return false
        return manager.isNotificationPolicyAccessGranted
    }

    private fun enableDndIfPermitted(): Boolean {
        if (!hasPolicyAccess()) return false
        val manager = notificationManager() ?: return false
        return try {
            if (!dndManagedByApp) {
                previousInterruptionFilter = manager.currentInterruptionFilter
            }
            manager.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_PRIORITY)
            dndManagedByApp = true
            true
        } catch (_: SecurityException) {
            false
        }
    }

    private fun restoreDndIfManaged(): Boolean {
        if (!dndManagedByApp || !hasPolicyAccess()) {
            dndManagedByApp = false
            previousInterruptionFilter = null
            return false
        }
        val manager = notificationManager() ?: return false
        val restoreFilter = previousInterruptionFilter
            ?: NotificationManager.INTERRUPTION_FILTER_ALL
        return try {
            manager.setInterruptionFilter(restoreFilter)
            dndManagedByApp = false
            previousInterruptionFilter = null
            true
        } catch (_: SecurityException) {
            false
        }
    }

    private fun openPolicyAccessSettings(): Boolean {
        if (!isDndSupported()) return false
        return try {
            val intent = Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun setKeepScreenOn(enabled: Boolean): Boolean {
        runOnUiThread {
            if (enabled) {
                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            } else {
                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            }
        }
        return true
    }

    private fun isAppPinningSupported(): Boolean {
        return Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP
    }

    private fun isAppPinned(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        val am = getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager ?: return false
        return am.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE
    }

    private fun startAppPinning(): Boolean {
        if (!isAppPinningSupported()) return false
        return try {
            startLockTask()
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun stopAppPinning(): Boolean {
        if (!isAppPinningSupported()) return false
        return try {
            if (isAppPinned()) {
                stopLockTask()
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DND_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isSupported" -> result.success(isDndSupported())
                    "hasPolicyAccess" -> result.success(hasPolicyAccess())
                    "openPolicyAccessSettings" -> result.success(openPolicyAccessSettings())
                    "enableDnd" -> result.success(enableDndIfPermitted())
                    "restoreDnd" -> result.success(restoreDndIfManaged())
                    "setKeepScreenOn" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        result.success(setKeepScreenOn(enabled))
                    }
                    "isAppPinningSupported" -> result.success(isAppPinningSupported())
                    "isAppPinned" -> result.success(isAppPinned())
                    "startAppPinning" -> result.success(startAppPinning())
                    "stopAppPinning" -> result.success(stopAppPinning())
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        restoreDndIfManaged()
        setKeepScreenOn(false)
        stopAppPinning()
        super.onDestroy()
    }
}
