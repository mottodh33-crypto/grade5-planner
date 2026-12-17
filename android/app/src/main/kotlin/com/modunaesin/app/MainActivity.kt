package com.modunaesin.app

import android.app.ActivityManager
import android.app.NotificationManager
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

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

    private fun sharePngImage(bytes: ByteArray, fileName: String, caption: String): Boolean {
        return try {
            val safeName = fileName
                .replace(Regex("[^a-zA-Z0-9._-]"), "_")
                .let { if (it.endsWith(".png")) it else "$it.png" }
            val cacheSubdir = File(cacheDir, "shared_cards").apply { mkdirs() }
            val outFile = File(cacheSubdir, safeName)
            outFile.writeBytes(bytes)

            val uri = FileProvider.getUriForFile(
                this,
                "$packageName.share_provider",
                outFile
            )
            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                type = "image/png"
                putExtra(Intent.EXTRA_STREAM, uri)
                if (caption.isNotBlank()) {
                    putExtra(Intent.EXTRA_TEXT, caption)
                }
                clipData = ClipData.newRawUri("study_card", uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            val chooser = Intent.createChooser(sendIntent, "공부 인증샷 공유").apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(chooser)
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
                    "sharePngImage" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val fileName = call.argument<String>("fileName") ?: "modu_exam_card.png"
                        val caption = call.argument<String>("caption") ?: ""
                        if (bytes == null || bytes.isEmpty()) {
                            result.success(false)
                        } else {
                            result.success(sharePngImage(bytes, fileName, caption))
                        }
                    }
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
