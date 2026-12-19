package com.example.organizer_app

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.PowerManager
import android.provider.Settings
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val channelName = "organizer/native"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getPermissionStatus" -> result.success(permissionStatus())
                    "requestAllFiles" -> {
                        requestAllFiles()
                        result.success(true)
                    }
                    "requestNotifications" -> {
                        requestNotifications()
                        result.success(true)
                    }
                    "requestOverlay" -> {
                        requestOverlay()
                        result.success(true)
                    }
                    "requestBattery" -> {
                        requestBattery()
                        result.success(true)
                    }
                    "openAppSettings" -> {
                        openAppSettings()
                        result.success(true)
                    }
                    "getSetting" -> {
                        val key = call.argument<String>("key") ?: ""
                        result.success(prefs().getString(key, null))
                    }
                    "setSetting" -> {
                        val key = call.argument<String>("key") ?: ""
                        val value = call.argument<String>("value") ?: ""
                        prefs().edit().putString(key, value).apply()
                        result.success(true)
                    }
                    "openFile" -> {
                        val path = call.argument<String>("path") ?: ""
                        result.success(openFile(path))
                    }
                    "startBackgroundWatcher" -> {
                        val folder = call.argument<String>("folder") ?: ""
                        result.success(startBackgroundWatcher(folder))
                    }
                    "stopBackgroundWatcher" -> result.success(stopBackgroundWatcher())
                    else -> result.notImplemented()
                }
            }
    }

    private fun prefs() = getSharedPreferences("organizer_settings", Context.MODE_PRIVATE)

    private fun permissionStatus(): Map<String, Boolean> {
        val allFiles = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            Environment.isExternalStorageManager()
        } else {
            true
        }
        val notifications = if (Build.VERSION.SDK_INT >= 33) {
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
        val overlay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.canDrawOverlays(this)
        } else {
            true
        }
        val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
        val battery = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            powerManager.isIgnoringBatteryOptimizations(packageName)
        } else {
            true
        }
        return mapOf(
            "allFiles" to allFiles,
            "notifications" to notifications,
            "overlay" to overlay,
            "battery" to battery,
            "backgroundRunning" to prefs().getBoolean("background_running", false)
        )
    }

    private fun requestAllFiles() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            try {
                val intent = Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION)
                intent.data = Uri.parse("package:$packageName")
                startActivity(intent)
            } catch (e: Exception) {
                startActivity(Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION))
            }
        }
    }

    private fun requestNotifications() {
        if (Build.VERSION.SDK_INT >= 33) {
            if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
            ) {
                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1001)
            }
        }
    }

    private fun requestOverlay() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val intent = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION)
            intent.data = Uri.parse("package:$packageName")
            startActivity(intent)
        }
    }

    private fun requestBattery() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
                intent.data = Uri.parse("package:$packageName")
                startActivity(intent)
            } catch (e: Exception) {
                openAppSettings()
            }
        }
    }

    private fun openAppSettings() {
        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
        intent.data = Uri.parse("package:$packageName")
        startActivity(intent)
    }

    private fun openFile(path: String): Boolean {
        return try {
            val file = File(path)
            if (!file.exists()) return false
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            val extension = file.extension.lowercase()
            val mime = MimeTypeMap.getSingleton().getMimeTypeFromExtension(extension) ?: "*/*"
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, mime)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(Intent.createChooser(intent, "Open file"))
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun startBackgroundWatcher(folder: String): Boolean {
        prefs().edit()
            .putString("watcher_folder", folder)
            .putBoolean("background_enabled", true)
            .apply()
        val intent = Intent()
            .setClassName(packageName, "$packageName.SorterService")
            .setAction("START")
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun stopBackgroundWatcher(): Boolean {
        prefs().edit().putBoolean("background_enabled", false).apply()
        val intent = Intent().setClassName(packageName, "$packageName.SorterService")
        return try {
            stopService(intent)
            true
        } catch (e: Exception) {
            false
        }
    }
}
