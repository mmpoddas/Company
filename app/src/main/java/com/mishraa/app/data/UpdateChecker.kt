package com.mishraa.app.data

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.Settings
import androidx.core.content.FileProvider
import com.mishraa.app.BuildConfig
import com.mishraa.app.model.UpdateInfo
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.TimeUnit

/**
 * Checks GitHub Releases API (and GitHub Pages version.json fallback) for new Mishraa APK versions.
 * Downloads the APK right inside the app with live progress and launches Android's package installer.
 */
class UpdateChecker(private val context: Context) {
    private val client = OkHttpClient.Builder()
        .followRedirects(true)
        .connectTimeout(12, TimeUnit.SECONDS)
        .readTimeout(90, TimeUnit.SECONDS)
        .build()

    suspend fun checkForUpdate(): Result<UpdateInfo?> = withContext(Dispatchers.IO) {
        runCatching {
            // 1. Primary: GitHub Releases latest
            val ghInfo = runCatching { fetchFromGitHubRelease() }.getOrNull()
            // 2. Fallback: GitHub Pages version.json (fast CDN, zero rate limit)
            val jsonInfo = runCatching { fetchFromVersionJson() }.getOrNull()

            val best = listOfNotNull(ghInfo, jsonInfo).maxByOrNull { it.versionCode }
            if (best != null && best.versionCode > BuildConfig.VERSION_CODE && best.apkUrl.isNotBlank()) {
                best
            } else {
                null
            }
        }
    }

    private fun fetchFromGitHubRelease(): UpdateInfo? {
        val req = Request.Builder()
            .url(BuildConfig.RELEASES_API_URL)
            .header("Accept", "application/vnd.github+json")
            .header("User-Agent", "Mishraa-Updater/${BuildConfig.VERSION_NAME}")
            .build()
        client.newCall(req).execute().use { resp ->
            if (!resp.isSuccessful) return null
            val obj = JSONObject(resp.body?.string().orEmpty())
            val tag = obj.optString("tag_name").removePrefix("v").trim()
            val assets = obj.optJSONArray("assets") ?: return null
            var apkUrl = ""
            for (i in 0 until assets.length()) {
                val a = assets.optJSONObject(i) ?: continue
                if (a.optString("name").endsWith(".apk", true)) {
                    apkUrl = a.optString("browser_download_url")
                    break
                }
            }
            if (apkUrl.isBlank()) return null
            val code = semverToCode(tag)
            return UpdateInfo(
                versionCode = code,
                versionName = tag.ifBlank { "latest" },
                apkUrl = apkUrl,
                notes = obj.optString("body").ifBlank { "Bug fixes and improvements." },
                publishedAt = obj.optString("published_at").take(10)
            )
        }
    }

    private fun fetchFromVersionJson(): UpdateInfo? {
        val req = Request.Builder()
            .url("${BuildConfig.UPDATE_JSON_URL}?t=${System.currentTimeMillis()}")
            .header("User-Agent", "Mishraa-Updater/${BuildConfig.VERSION_NAME}")
            .build()
        client.newCall(req).execute().use { resp ->
            if (!resp.isSuccessful) return null
            val obj = JSONObject(resp.body?.string().orEmpty())
            val apkUrl = obj.optString("apkUrl")
            if (apkUrl.isBlank()) return null
            return UpdateInfo(
                versionCode = obj.optInt("versionCode", 1),
                versionName = obj.optString("versionName", "1.0.0"),
                apkUrl = apkUrl,
                notes = obj.optString("notes", "New Mishraa update available!"),
                publishedAt = obj.optString("publishedAt", "")
            )
        }
    }

    private fun semverToCode(ver: String): Int {
        val parts = ver.split(".").mapNotNull { it.filter(Char::isDigit).toIntOrNull() }
        val major = parts.getOrElse(0) { 1 }
        val minor = parts.getOrElse(1) { 0 }
        val patch = parts.getOrElse(2) { 0 }
        return major * 10000 + minor * 100 + patch
    }

    suspend fun downloadApk(
        url: String,
        onProgress: (percent: Float, downloadedMb: Float, totalMb: Float) -> Unit
    ): Result<File> = withContext(Dispatchers.IO) {
        runCatching {
            val outDir = context.getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS) ?: context.cacheDir
            if (!outDir.exists()) outDir.mkdirs()
            val apkFile = File(outDir, "mishraa-update.apk")
            if (apkFile.exists()) apkFile.delete()

            val req = Request.Builder().url(url).header("User-Agent", "Mishraa-Updater/${BuildConfig.VERSION_NAME}").build()
            client.newCall(req).execute().use { resp ->
                if (!resp.isSuccessful) throw IllegalStateException("APK download HTTP ${resp.code}")
                val body = resp.body ?: throw IllegalStateException("Empty APK download")
                val total = body.contentLength()
                body.byteStream().use { input ->
                    FileOutputStream(apkFile).use { output ->
                        val buf = ByteArray(32 * 1024)
                        var copied = 0L
                        var read: Int
                        while (input.read(buf).also { read = it } != -1) {
                            output.write(buf, 0, read)
                            copied += read
                            val pct = if (total > 0) (copied.toFloat() / total.toFloat()).coerceIn(0f, 1f) else 0f
                            onProgress(pct, copied / (1024f * 1024f), if (total > 0) total / (1024f * 1024f) else 0f)
                        }
                        output.flush()
                    }
                }
            }
            apkFile
        }
    }

    fun installApk(apkFile: File): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !context.packageManager.canRequestPackageInstalls()) {
            val permIntent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
                data = Uri.parse("package:${context.packageName}")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(permIntent)
            return false
        }
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", apkFile)
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(intent)
        return true
    }
}
