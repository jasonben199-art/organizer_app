package com.example.organizer_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.FileObserver
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import android.view.Gravity
import android.view.WindowManager
import android.widget.TextView
import java.io.File
import java.util.concurrent.Executors
import org.json.JSONObject

class SorterService : Service() {
    private val executor = Executors.newSingleThreadExecutor()
    private val handler = Handler(Looper.getMainLooper())
    private val pending = mutableMapOf<String, Runnable>()
    private var observer: FileObserver? = null
    private var overlayView: TextView? = null
    private var folderPath: String = "/storage/emulated/0/Download"

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        prefs().edit().putBoolean("background_running", true).apply()
        createNotificationChannel()
        startForegroundNow("Watching Downloads")
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == "STOP") {
            prefs().edit().putBoolean("background_enabled", false).apply()
            stopSelf()
            return START_NOT_STICKY
        }
        folderPath = prefs().getString("watcher_folder", "/storage/emulated/0/Download") ?: "/storage/emulated/0/Download"
            ?: "/storage/emulated/0/Download"
        prefs().edit().putBoolean("background_running", true).apply()
        createNotificationChannel()
        startForegroundNow("Watching ${File(folderPath).name}")
        startObserver()
        executor.execute { scanFolder() }
        return START_STICKY
    }

    override fun onTimeout(startId: Int) {
        stopSelf()
    }

    override fun onDestroy() {
        observer?.stopWatching()
        observer = null
        synchronized(pending) {
            pending.values.forEach { handler.removeCallbacks(it) }
            pending.clear()
        }
        removeOverlay()
        executor.shutdown()
        prefs().edit().putBoolean("background_running", false).apply()
        super.onDestroy()
    }

    private fun prefs() = getSharedPreferences("organizer_settings", Context.MODE_PRIVATE)

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channel = NotificationChannel(
                "organizer_watcher",
                "Downloads Watcher",
                NotificationManager.IMPORTANCE_LOW
            )
            channel.description = "Shows while background sorting is running"
            manager.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(text: String): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val openPending = PendingIntent.getActivity(this, 2001, openIntent, pendingFlags)
        val stopIntent = Intent(this, SorterService::class.java).setAction("STOP")
        val stopPending = PendingIntent.getService(this, 2002, stopIntent, pendingFlags)
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, "organizer_watcher")
        } else {
            Notification.Builder(this)
        }
        return builder
            .setContentTitle("Downloads Organizer")
            .setContentText(text)
            .setSmallIcon(android.R.drawable.stat_sys_download_done)
            .setOngoing(true)
            .setContentIntent(openPending)
            .addAction(android.R.drawable.ic_menu_close_clear_cancel, "Stop", stopPending)
            .build()
    }

    private fun startForegroundNow(text: String) {
        val notification = buildNotification(text)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                1001,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
            )
        } else {
            startForeground(1001, notification)
        }
    }

    private fun updateNotification(text: String) {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(1001, buildNotification(text))
    }

    private fun startObserver() {
        observer?.stopWatching()
        val folder = File(folderPath)
        if (!folder.exists()) folder.mkdirs()
        observer = object : FileObserver(folderPath) {
            override fun onEvent(event: Int, path: String?) {
                if (path == null) return
                val masked = event and FileObserver.ALL_EVENTS
                val watched = FileObserver.CREATE or
                    FileObserver.MOVED_TO or
                    FileObserver.CLOSE_WRITE
                if (masked and watched != 0) {
                    scheduleSort(path)
                }
            }
        }
        observer?.startWatching()
    }

    private fun scheduleSort(name: String) {
        synchronized(pending) {
            pending[name]?.let { handler.removeCallbacks(it) }
            lateinit var runnable: Runnable
            runnable = Runnable {
                synchronized(pending) { pending.remove(name) }
                executor.execute { waitStableAndSort(File(folderPath, name)) }
            }
            pending[name] = runnable
            handler.postDelayed(runnable, 1500)
        }
    }

    private fun scanFolder() {
        val folder = File(folderPath)
        val files = folder.listFiles() ?: return
        files.filter { it.isFile }.forEach { waitStableAndSort(it) }
    }

    private fun isTemporary(name: String): Boolean {
        val lower = name.lowercase()
        return lower.startsWith(".") ||
            lower.endsWith(".part") ||
            lower.endsWith(".crdownload") ||
            lower.endsWith(".tmp") ||
            lower.endsWith(".temp") ||
            lower.endsWith(".download")
    }

    private fun waitStableAndSort(file: File) {
        try {
            if (!file.exists() || !file.isFile || isTemporary(file.name)) return
            val age = System.currentTimeMillis() - file.lastModified()
            if (age < 2500) {
                var lastSize = -1L
                for (i in 0 until 6) {
                    if (!file.exists()) return
                    val size = file.length()
                    if (size == lastSize) break
                    lastSize = size
                    Thread.sleep(700)
                }
            }
            sortFile(file)
        } catch (e: InterruptedException) {
            Thread.currentThread().interrupt()
        } catch (e: Exception) {
        }
    }

    private fun categoryFor(file: File): String {
        val extension = file.extension.lowercase()
        val customJson = prefs().getString("custom_categories_json", null)
        if (!customJson.isNullOrEmpty()) {
            try {
                val json = JSONObject(customJson)
                val keys = json.keys()
                while (keys.hasNext()) {
                    val category = keys.next()
                    val array = json.optJSONArray(category) ?: continue
                    for (i in 0 until array.length()) {
                        if (array.optString(i).lowercase() == extension) {
                            return category
                        }
                    }
                }
            } catch (e: Exception) {
            }
        }
        val defaults = mapOf(
            "Music" to setOf("mp3", "wav", "m4a", "flac", "aac", "ogg"),
            "Videos" to setOf("mp4", "mkv", "mov", "avi", "webm"),
            "Pictures" to setOf("jpg", "jpeg", "png", "gif", "webp", "heic"),
            "Documents" to setOf(
                "pdf", "doc", "docx", "txt", "xls", "xlsx", "ppt", "pptx"
            ),
            "Archives" to setOf("zip", "rar", "7z", "tar", "gz")
        )
        for ((category, extensions) in defaults) {
            if (extensions.contains(extension)) return category
        }
        return "Others"
    }

    private fun uniqueDestination(directory: File, file: File): File {
        var destination = File(directory, file.name)
        if (!destination.exists()) return destination
        val base = file.nameWithoutExtension
        val extension = file.extension
        var index = 1
        while (destination.exists()) {
            val newName = if (extension.isEmpty()) {
                "$base ($index)"
            } else {
                "$base ($index).$extension"
            }
            destination = File(directory, newName)
            index++
        }
        return destination
    }

    private fun sortFile(file: File) {
        try {
            if (!file.exists() || !file.isFile) return
            val parentPath = file.parentFile?.canonicalPath ?: return
            val rootPath = File(folderPath).canonicalPath
            if (parentPath != rootPath) return
            val category = categoryFor(file)
            val destinationDirectory = File(folderPath, category)
            if (!destinationDirectory.exists()) destinationDirectory.mkdirs()
            val destination = uniqueDestination(destinationDirectory, file)
            var moved = file.renameTo(destination)
            if (!moved) {
                file.inputStream().use { input ->
                    destination.outputStream().use { output ->
                        input.copyTo(output)
                    }
                }
                moved = file.delete()
            }
            if (moved) {
                val current = prefs().getString("sorted_count", "0")?.toIntOrNull() ?: 0
                prefs().edit().putString("sorted_count", (current + 1).toString()).apply()
                updateNotification("Sorted ${file.name} to $category")
                showOverlay("Sorted to $category\n${file.name}")
            }
        } catch (e: Exception) {
        }
    }

    private fun showOverlay(message: String) {
        if (prefs().getString("overlay_enabled", "false") != "true") return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
            !Settings.canDrawOverlays(this)
        ) {
            return
        }
        handler.post {
            try {
                removeOverlayInternal()
                val textView = TextView(this).apply {
                    text = message
                    setTextColor(Color.WHITE)
                    textSize = 15f
                    setPadding(36, 24, 36, 24)
                    background = GradientDrawable().apply {
                        cornerRadius = 36f
                        setColor(Color.rgb(124, 58, 237))
                    }
                }
                val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
                } else {
                    WindowManager.LayoutParams.TYPE_PHONE
                }
                val params = WindowManager.LayoutParams(
                    WindowManager.LayoutParams.WRAP_CONTENT,
                    WindowManager.LayoutParams.WRAP_CONTENT,
                    type,
                    WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                        WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE,
                    PixelFormat.TRANSLUCENT
                ).apply {
                    gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
                    y = 90
                }
                val manager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
                manager.addView(textView, params)
                overlayView = textView
                handler.postDelayed({ removeOverlay() }, 3500)
            } catch (e: Exception) {
            }
        }
    }

    private fun removeOverlay() {
        handler.post { removeOverlayInternal() }
    }

    private fun removeOverlayInternal() {
        val view = overlayView ?: return
        try {
            val manager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
            manager.removeView(view)
        } catch (e: Exception) {
        }
        overlayView = null
    }
}
