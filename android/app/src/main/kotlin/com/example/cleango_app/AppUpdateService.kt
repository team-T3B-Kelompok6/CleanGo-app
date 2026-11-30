package com.example.cleango_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.FileProvider
import java.util.concurrent.Executors
import kotlin.math.ceil

class AppUpdateService : Service() {
    companion object {
        const val CHANNEL_ID = "cleango_updates"
        const val EXTRA_VERSION = "version"
        private const val PROGRESS_ID = 4101
        private const val RESULT_ID = 4102
    }

    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val manager by lazy { getSystemService(NotificationManager::class.java) }
    private var running = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (running) return START_NOT_STICKY
        running = true
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel(
                CHANNEL_ID, "Pembaruan CleanGo", NotificationManager.IMPORTANCE_LOW,
            ))
        }
        ServiceCompat.startForeground(this, PROGRESS_ID,
            notification("Menyiapkan unduhan…").setOngoing(true).setProgress(100, 0, true).build(),
            if (Build.VERSION.SDK_INT >= 34) ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC else 0)
        manager.cancel(RESULT_ID)

        val version = intent?.getLongExtra(EXTRA_VERSION, -1L) ?: -1L
        worker.execute {
            try {
                val files = AppUpdateFiles(applicationContext)
                val release = files.readRelease()
                val installed = files.installedPackage()
                check(release.version == version && version > with(files) { installed.version() })
                val startedAt = SystemClock.elapsedRealtime()
                val apk = files.download(release, installed) { received, verifying ->
                    val elapsed = SystemClock.elapsedRealtime() - startedAt
                    val percent = (received * 100 / release.size).toInt()
                    val detail = if (verifying) "100% · Memverifikasi APK…"
                        else "Mengunduh $percent%${estimate(remainingSeconds(elapsed, received, release.size))}"
                    manager.notify(PROGRESS_ID, notification(detail)
                        .setOngoing(true).setProgress(100, percent, false).build())
                }
                val uri = FileProvider.getUriForFile(this, "$packageName.updates", apk)
                val install = Intent(Intent.ACTION_VIEW).setDataAndType(uri, "application/vnd.android.package-archive")
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                val pending = PendingIntent.getActivity(this, RESULT_ID, install,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
                finish(notification("Unduhan 100% · Ketuk untuk memasang.")
                    .setContentIntent(pending).setAutoCancel(true).build())
            } catch (_: Exception) {
                val pending = PendingIntent.getActivity(this, RESULT_ID, Intent(this, MainActivity::class.java),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
                finish(notification("Unduhan atau verifikasi gagal. Buka CleanGo untuk mencoba lagi.")
                    .setContentIntent(pending).setAutoCancel(true).build())
            }
        }
        return START_NOT_STICKY
    }

    private fun notification(text: String) = NotificationCompat.Builder(this, CHANNEL_ID)
        .setSmallIcon(R.drawable.ic_notification)
        .setContentTitle("Pembaruan CleanGo")
        .setContentText(text)
        .setOnlyAlertOnce(true)
        .setPriority(NotificationCompat.PRIORITY_LOW)

    private fun remainingSeconds(elapsed: Long, received: Long, total: Long): Long {
        if (elapsed < 1500 || received <= 0) return 0
        return ceil(elapsed / 1000.0 * (total - received) / received).toLong()
    }

    private fun estimate(seconds: Long): String = when {
        seconds <= 0 -> ""
        seconds < 60 -> " · sekitar $seconds dtk lagi"
        else -> " · sekitar ${(seconds + 59) / 60} mnt lagi"
    }

    private fun finish(result: Notification) {
        main.post {
            if (running) {
                stopForeground(STOP_FOREGROUND_REMOVE)
                manager.notify(RESULT_ID, result)
                stopSelf()
            }
        }
    }

    override fun onDestroy() {
        running = false
        worker.shutdownNow()
        super.onDestroy()
    }
}
