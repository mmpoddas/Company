package com.mishraa.app.data

import android.content.Context
import com.mishraa.app.model.Track
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.TimeUnit

class OfflineDownloadManager(private val context: Context) {
    private val client = OkHttpClient.Builder()
        .followRedirects(true)
        .connectTimeout(15, TimeUnit.SECONDS)
        .readTimeout(60, TimeUnit.SECONDS)
        .build()

    private val dir: File
        get() = File(context.filesDir, "downloads").apply { if (!exists()) mkdirs() }

    private fun safeFileName(trackId: String): String =
        trackId.replace(Regex("[^a-zA-Z0-9_-]"), "_") + ".mp3"

    fun fileFor(trackId: String): File = File(dir, safeFileName(trackId))

    fun isDownloaded(trackId: String): Boolean {
        val f = fileFor(trackId)
        return f.exists() && f.length() > 10_000L
    }

    fun deleteDownload(trackId: String): Boolean = fileFor(trackId).delete()

    fun totalSizeMb(): Double {
        val bytes = dir.listFiles()?.sumOf { it.length() } ?: 0L
        return bytes / (1024.0 * 1024.0)
    }

    suspend fun downloadTrack(
        track: Track,
        onProgress: (Float) -> Unit
    ): Result<File> = withContext(Dispatchers.IO) {
        runCatching {
            require(track.downloadable && track.streamUrl.startsWith("https://")) {
                "Only full downloadable tracks can be saved offline."
            }
            val target = fileFor(track.id)
            val tmp = File(dir, "${safeFileName(track.id)}.part")
            val req = Request.Builder().url(track.streamUrl).header("User-Agent", "Mishraa/1.0").build()
            client.newCall(req).execute().use { resp ->
                if (!resp.isSuccessful) throw IllegalStateException("Download HTTP ${resp.code}")
                val body = resp.body ?: throw IllegalStateException("Empty audio stream")
                val total = body.contentLength()
                body.byteStream().use { input ->
                    FileOutputStream(tmp).use { output ->
                        val buf = ByteArray(16 * 1024)
                        var copied = 0L
                        var read: Int
                        while (input.read(buf).also { read = it } != -1) {
                            output.write(buf, 0, read)
                            copied += read
                            if (total > 0) onProgress((copied.toFloat() / total.toFloat()).coerceIn(0f, 1f))
                        }
                        output.flush()
                    }
                }
            }
            if (target.exists()) target.delete()
            tmp.renameTo(target)
            onProgress(1f)
            target
        }
    }
}
