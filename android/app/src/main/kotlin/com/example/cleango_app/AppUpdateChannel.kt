package com.example.cleango_app

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.Executors

class AppUpdateChannel(private val activity: MainActivity) {
    companion object {
        private val checks = Executors.newSingleThreadExecutor()
        private const val AVAILABLE_CHANNEL = "cleango_update_available"
        private const val AVAILABLE_NOTIFICATION = 4103
        private const val CHECK_INTERVAL_MS = 15 * 60 * 1000L
        private var lastCheck: Long? = null
    }

    fun notifyIfUpdateAvailable() {
        val context = activity.applicationContext
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return
        checks.execute {
            val now = SystemClock.elapsedRealtime()
            val previous = lastCheck
            if (previous != null && now - previous < CHECK_INTERVAL_MS) return@execute
            lastCheck = now
            try {
                val prefs = context.getSharedPreferences("update-settings", Context.MODE_PRIVATE)
                val files = AppUpdateFiles(context)
                val release = files.readRelease()
                val installed = with(files) { installedPackage().version() }
                val manager = context.getSystemService(NotificationManager::class.java)
                if (release.version <= installed) {
                    manager.cancel(AVAILABLE_NOTIFICATION)
                    return@execute
                }
                if (release.version <= prefs.getLong("last-notified-version", 0L)) return@execute
                if (Build.VERSION.SDK_INT >= 26) {
                    manager.createNotificationChannel(NotificationChannel(
                        AVAILABLE_CHANNEL, "Versi baru CleanGo", NotificationManager.IMPORTANCE_DEFAULT,
                    ))
                    if (manager.getNotificationChannel(AVAILABLE_CHANNEL)?.importance ==
                        NotificationManager.IMPORTANCE_NONE) return@execute
                }
                if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return@execute
                val openApp = Intent(context, MainActivity::class.java).addFlags(
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP,
                )
                val open = PendingIntent.getActivity(context, AVAILABLE_NOTIFICATION, openApp,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
                manager.notify(AVAILABLE_NOTIFICATION, NotificationCompat.Builder(context, AVAILABLE_CHANNEL)
                    .setSmallIcon(R.drawable.ic_notification)
                    .setContentTitle("Pembaruan CleanGo tersedia")
                    .setContentText("Buka CleanGo untuk memperbarui ke versi terbaru.")
                    .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                    .setContentIntent(open)
                    .setAutoCancel(true)
                    .build())
                prefs.edit().putLong("last-notified-version", release.version).apply()
            } catch (_: Exception) {
                // A foreground release check must not interrupt normal app use.
            }
        }
    }

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "installedVersionName" -> {
                val files = AppUpdateFiles(activity.applicationContext)
                result.success(files.installedPackage().versionName)
            }
            "check" -> checks.execute {
                try {
                    val files = AppUpdateFiles(activity.applicationContext)
                    val release = files.readRelease()
                    val current = with(files) { installedPackage().version() }
                    activity.runOnUiThread {
                        result.success(mapOf("available" to (release.version > current),
                            "version" to release.version, "size" to release.size))
                    }
                } catch (_: Exception) {
                    activity.runOnUiThread {
                        result.error("update_failed", "Pembaruan belum bisa diperiksa. Coba lagi nanti.", null)
                    }
                }
            }
            "install" -> startUpdate(call.argument<Number>("version")?.toLong(), result)
            else -> result.notImplemented()
        }
    }

    private fun startUpdate(version: Long?, result: MethodChannel.Result) {
        try {
            check(version != null && version in 1..Int.MAX_VALUE.toLong())
            if (Build.VERSION.SDK_INT >= 26 && !activity.packageManager.canRequestPackageInstalls()) {
                activity.startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:${activity.packageName}")))
                result.error("install_permission", "Izinkan pemasangan dari CleanGo, lalu tekan Perbarui lagi.", null)
                return
            }
            val manager = activity.getSystemService(NotificationManager::class.java)
            val channelDisabled = Build.VERSION.SDK_INT >= 26 &&
                manager.getNotificationChannel(AppUpdateService.CHANNEL_ID)?.importance == NotificationManager.IMPORTANCE_NONE
            if (!NotificationManagerCompat.from(activity).areNotificationsEnabled() || channelDisabled) {
                val prefs = activity.getSharedPreferences("update-settings", Context.MODE_PRIVATE)
                if (Build.VERSION.SDK_INT >= 33 && !prefs.getBoolean("notification-requested", false) &&
                    activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                ) {
                    prefs.edit().putBoolean("notification-requested", true).apply()
                    activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1003)
                } else {
                    val settings = if (Build.VERSION.SDK_INT >= 26) {
                        Intent(if (channelDisabled) Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS else Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
                            .putExtra(Settings.EXTRA_CHANNEL_ID, AppUpdateService.CHANNEL_ID)
                    } else {
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${activity.packageName}"))
                    }
                    activity.startActivity(settings)
                }
                result.error("notification_permission", "Aktifkan notifikasi CleanGo, lalu tekan Perbarui lagi.", null)
                return
            }
            ContextCompat.startForegroundService(activity, Intent(activity, AppUpdateService::class.java)
                .putExtra(AppUpdateService.EXTRA_VERSION, version))
            result.success(null)
        } catch (_: Exception) {
            result.error("update_failed", "Unduhan pembaruan belum bisa dimulai. Coba lagi.", null)
        }
    }
}

internal class AppUpdateFiles(private val context: Context) {
    companion object {
        private const val RELEASES = "https://cleango.my.id/android/"
        private const val MAX_APK_BYTES = 128L * 1024 * 1024
    }

    data class Release(val version: Long, val size: Long, val digest: String)

    fun readRelease(): Release = request("latest.json") { connection ->
        val json = connection.inputStream.buffered().use { stream ->
            val buffer = ByteArray(4097)
            var used = 0
            while (used < buffer.size) {
                val count = stream.read(buffer, used, buffer.size - used)
                if (count < 0) break
                used += count
            }
            check(used <= 4096)
            JSONObject(String(buffer, 0, used, Charsets.UTF_8))
        }
        check(json.getString("packageId") == context.packageName)
        val release = Release(json.getLong("versionCode"), json.getLong("size"), json.getString("sha256"))
        check(release.version in 1..Int.MAX_VALUE.toLong())
        check(release.size in 1..MAX_APK_BYTES && release.digest.matches(Regex("[0-9a-f]{64}")))
        release
    }

    fun download(
        release: Release,
        installed: PackageInfo,
        progress: (Long, Boolean) -> Unit,
    ): File {
        val dir = File(context.cacheDir, "updates").apply { mkdirs() }
        val staging = File.createTempFile("incoming-", ".apk", dir)
        try {
            val hash = MessageDigest.getInstance("SHA-256")
            var size = 0L
            var lastUpdate = SystemClock.elapsedRealtime()
            progress(0L, false)
            request("cleango-${release.version}.apk") { connection ->
                connection.inputStream.buffered().use { input ->
                    staging.outputStream().buffered().use { output ->
                        val buffer = ByteArray(65536)
                        while (true) {
                            check(!Thread.currentThread().isInterrupted)
                            val count = input.read(buffer)
                            if (count < 0) break
                            size += count
                            check(size <= release.size)
                            hash.update(buffer, 0, count)
                            output.write(buffer, 0, count)
                            val now = SystemClock.elapsedRealtime()
                            if (now - lastUpdate >= 300) {
                                lastUpdate = now
                                progress(size, false)
                            }
                        }
                    }
                }
            }
            check(size == release.size && hash.digest().toHex() == release.digest)
            progress(size, true)
            val candidate = archivePackage(staging)
            check(candidate.packageName == installed.packageName &&
                candidate.version() == release.version &&
                candidate.signers().isNotEmpty() && candidate.signers() == installed.signers())
            val verified = File(dir, "verified-${release.version}.apk")
            check(staging.renameTo(verified))
            dir.listFiles()?.filter { it.name.startsWith("verified-") && it != verified }?.forEach { it.delete() }
            return verified
        } finally {
            staging.delete()
        }
    }

    private fun <T> request(resource: String, read: (HttpURLConnection) -> T): T {
        val connection = URL(RELEASES + resource).openConnection() as HttpURLConnection
        try {
            connection.instanceFollowRedirects = false
            connection.connectTimeout = 12000
            connection.readTimeout = 20000
            connection.useCaches = false
            check(connection.responseCode == HttpURLConnection.HTTP_OK)
            return read(connection)
        } finally {
            connection.disconnect()
        }
    }

    @Suppress("DEPRECATION")
    private fun signedFlags() = if (Build.VERSION.SDK_INT >= 28)
        PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES

    @Suppress("DEPRECATION")
    fun installedPackage() = context.packageManager.getPackageInfo(context.packageName, signedFlags())

    @Suppress("DEPRECATION")
    private fun archivePackage(file: File) =
        checkNotNull(context.packageManager.getPackageArchiveInfo(file.absolutePath, signedFlags()))

    @Suppress("DEPRECATION")
    fun PackageInfo.version(): Long =
        if (Build.VERSION.SDK_INT >= 28) longVersionCode else versionCode.toLong()

    @Suppress("DEPRECATION")
    private fun PackageInfo.signers(): Set<String> =
        (if (Build.VERSION.SDK_INT >= 28) signingInfo?.apkContentsSigners else signatures)
            .orEmpty().map { MessageDigest.getInstance("SHA-256").digest(it.toByteArray()).toHex() }.toSet()

    private fun ByteArray.toHex() = joinToString("") { "%02x".format(it.toInt() and 255) }
}
