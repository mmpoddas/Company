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
 * Checks GitHub Releases API (and GitHub Pages version.json fallback) for newer Mishraa APK versions.
 * Uses consistent semver comparison + versionCode (major*10000 + minor*100 + patch) so installed
 * releases never trigger a false "Update Available" loop.
 */
class UpdateChecker(private val context: Context) {
    private val client = OkHttpClient.Builder()
        .followRedirects(true)
        .connectTimeout(12, TimeUnit.SECONDS)
        .readTimeout(90, TimeUnit.SECONDS)
        .build()

    suspend fun checkForUpdate(): Result<UpdateInfo?> = withContext(Dispatchers.IO) {
        runCatching {
            val ghInfo = runCatching { fetchFromGitHubRelease() }.getOrNull()
            val jsonInfo = runCatching { fetchFromVersionJson() }.getOrNull()

            val best = listOfNotNull(ghInfo, jsonInfo)
                .filter { isStrictlyNewer(it) && it.apkUrl.isNotBlank() }
                .maxByOrNull { semverToCode(it.versionName).coerceAtLeast(it.versionCode) }
            best
        }
    }

    private fun isStrictlyNewer(info: UpdateInfo): Boolean {
        val remoteSemver = normalizeSemver(info.versionName)
        val localSemver = normalizeSemver(BuildConfig.VERSION_NAME)
        val cmp = compareSemver(remoteSemver, localSemver)
        if (cmp != 0) return cmp > 0
        // Same semver string: never prompt again
        return false
    }

    private fun normalizeSemver(raw: String): String =
        raw.trim().removePrefix("v").removePrefix("V").substringBefore("-").trim()

    private fun semverParts(raw: String): List<Int> {
        val parts = normalizeSemver(raw).split(".").mapNotNull { it.filter(Char::isDigit).toIntOrNull() }
        return listOf(
            parts.getOrElse(0) { 0 },
            parts.getOrElse(1) { 0 },
            parts.getOrElse(2) { 0 }
        )
    }

    private fun compareSemver(a: String, b: String): Int {
        val pa = semverParts(a)
        val pb = semverParts(b)
        for (i in 0..2) {
            if (pa[i] != pb[i]) return pa[i].compareTo(pb[i])
        }
        return 0
    }

    private fun semverToCode(ver: String): Int {
        val p = semverParts(ver)
        return p[0] * 10000 + p[1] * 100 + p[2]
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
            val tag = normalizeSemver(obj.optString("tag_name"))
            val assets = obj.optJSONArray("assets") ?: return null
            var apkUrl = ""
            for (i in 0 until assets.length()) {
                val a = assets.optJSONObject(i) ?: continue
                if (a.optString("name").endsWith(".apk", true)) {
                    apkUrl = a.optString("browser_download_url")
                    break
                }
            }
            if (tag.isBlank() || apkUrl.isBlank()) return null
            return UpdateInfo(
                versionCode = semverToCode(tag),
                versionName = tag,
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
            val verName = normalizeSemver(obj.optString("versionName"))
            if (verName.isBlank() || apkUrl.isBlank()) return null
            return UpdateInfo(
                versionCode = obj.optInt("versionCode", semverToCode(verName)),
                versionName = verName,
                apkUrl = apkUrl,
                notes = obj.optString("notes", "New Mishraa update available!"),
                publishedAt = obj.optString("publishedAt", "")
            )
        }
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

            val req = Request.Builder()
                .url(url)
                .header("User-Agent", "Mishraa-Updater/${BuildConfig.VERSION_NAME}")
                .build()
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
            if (!apkFile.exists() || apkFile.length() < 500_000L) {
                throw IllegalStateException("Downloaded APK appears incomplete. Please try again.")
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
