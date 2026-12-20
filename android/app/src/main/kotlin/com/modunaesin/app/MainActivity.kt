package com.modunaesin.app

import android.app.Activity
import android.app.ActivityManager
import android.app.NotificationManager
import android.content.ClipData
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import android.view.WindowManager
import androidx.annotation.RequiresApi
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val DND_CHANNEL = "com.modunaesin.app/dnd"
        private const val SCREENSHOT_CHANNEL = "com.modunaesin.app/screenshot"
        private const val INSTAGRAM_PACKAGE = "com.instagram.android"
    }

    private var dndManagedByApp: Boolean = false
    private var previousInterruptionFilter: Int? = null
    private var screenshotChannel: MethodChannel? = null
    private var screenCaptureCallback: Any? = null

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

    private fun writeSharedPngFile(bytes: ByteArray, fileName: String): File {
        val safeName = fileName
            .replace(Regex("[^a-zA-Z0-9._-]"), "_")
            .let { if (it.endsWith(".png")) it else "$it.png" }
        val cacheSubdir = File(cacheDir, "shared_cards").apply { mkdirs() }
        val outFile = File(cacheSubdir, safeName)
        outFile.writeBytes(bytes)
        return outFile
    }

    private fun sharePngImage(bytes: ByteArray, fileName: String, caption: String): Boolean {
        return try {
            val outFile = writeSharedPngFile(bytes, fileName)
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

    private fun sharePngToInstagramStory(
        bytes: ByteArray,
        fileName: String,
        caption: String,
    ): String {
        return try {
            val outFile = writeSharedPngFile(bytes, fileName)
            val uri = FileProvider.getUriForFile(
                this,
                "$packageName.share_provider",
                outFile
            )
            val storyIntent = Intent("com.instagram.share.ADD_TO_STORY").apply {
                setDataAndType(uri, "image/png")
                putExtra("source_application", packageName)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            try {
                grantUriPermission(
                    INSTAGRAM_PACKAGE,
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION
                )
            } catch (_: Exception) {
                // Instagram 미설치 시 무시하고 아래에서 일반 공유로 폴백
            }
            if (storyIntent.resolveActivity(packageManager) != null) {
                startActivity(storyIntent)
                "instagram_story"
            } else {
                if (sharePngImage(bytes, fileName, caption)) "system_share" else "failed"
            }
        } catch (_: Exception) {
            if (sharePngImage(bytes, fileName, caption)) "system_share" else "failed"
        }
    }

    private fun savePngToGallery(bytes: ByteArray, fileName: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
        val safeName = fileName
            .replace(Regex("[^a-zA-Z0-9._-]"), "_")
            .let { if (it.endsWith(".png")) it else "$it.png" }
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, safeName)
            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
            put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/모두의시험")
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val resolver = contentResolver
        val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
            ?: return false
        return try {
            resolver.openOutputStream(uri)?.use { stream ->
                stream.write(bytes)
                stream.flush()
            } ?: run {
                resolver.delete(uri, null, null)
                return false
            }
            values.clear()
            values.put(MediaStore.Images.Media.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
            true
        } catch (_: Exception) {
            try {
                resolver.delete(uri, null, null)
            } catch (_: Exception) {
            }
            false
        }
    }

    @RequiresApi(Build.VERSION_CODES.UPSIDE_DOWN_CAKE)
    private fun registerScreenshotObserverApi34() {
        val callback = (screenCaptureCallback as? Activity.ScreenCaptureCallback)
            ?: Activity.ScreenCaptureCallback {
                runOnUiThread {
                    screenshotChannel?.invokeMethod("onScreenshotDetected", null)
                }
            }.also { screenCaptureCallback = it }
        try {
            registerScreenCaptureCallback(mainExecutor, callback)
        } catch (_: Exception) {
        }
    }

    @RequiresApi(Build.VERSION_CODES.UPSIDE_DOWN_CAKE)
    private fun unregisterScreenshotObserverApi34() {
        val callback = screenCaptureCallback as? Activity.ScreenCaptureCallback ?: return
        try {
            unregisterScreenCaptureCallback(callback)
        } catch (_: Exception) {
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        screenshotChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SCREENSHOT_CHANNEL
        )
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
                    "sharePngToInstagramStory" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val fileName = call.argument<String>("fileName") ?: "modu_exam_story.png"
                        val caption = call.argument<String>("caption") ?: ""
                        if (bytes == null || bytes.isEmpty()) {
                            result.success("failed")
                        } else {
                            result.success(sharePngToInstagramStory(bytes, fileName, caption))
                        }
                    }
                    "savePngToGallery" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val fileName = call.argument<String>("fileName") ?: "modu_exam_full.png"
                        if (bytes == null || bytes.isEmpty()) {
                            result.success(false)
                        } else {
                            result.success(savePngToGallery(bytes, fileName))
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onStart() {
        super.onStart()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            registerScreenshotObserverApi34()
        }
    }

    override fun onStop() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            unregisterScreenshotObserverApi34()
        }
        super.onStop()
    }

    override fun onDestroy() {
        restoreDndIfManaged()
        setKeepScreenOn(false)
        stopAppPinning()
        super.onDestroy()
    }
}
