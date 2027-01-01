package com.mishraa.app

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import okhttp3.OkHttpClient
import okhttp3.RequestBody.Companion.toRequestBody
import org.schabi.newpipe.extractor.NewPipe
import org.schabi.newpipe.extractor.ServiceList
import org.schabi.newpipe.extractor.downloader.Downloader
import org.schabi.newpipe.extractor.downloader.Request as NpRequest
import org.schabi.newpipe.extractor.downloader.Response as NpResponse
import org.schabi.newpipe.extractor.exceptions.ReCaptchaException
import org.schabi.newpipe.extractor.localization.ContentCountry
import org.schabi.newpipe.extractor.localization.Localization
import org.schabi.newpipe.extractor.stream.DeliveryMethod
import org.schabi.newpipe.extractor.stream.StreamInfo
import java.io.IOException
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

object NewPipeBridge {
    const val CHANNEL = "com.mishraa.app/newpipe"
    private const val USER_AGENT =
        "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36"

    private val executor = Executors.newCachedThreadPool()
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile
    private var initialized = false

    private val httpClient: OkHttpClient by lazy {
        OkHttpClient.Builder()
            .connectTimeout(15, TimeUnit.SECONDS)
            .readTimeout(25, TimeUnit.SECONDS)
            .followRedirects(true)
            .build()
    }

    private fun ensureInit() {
        if (initialized) return
        synchronized(this) {
            if (!initialized) {
                NewPipe.init(OkHttpDownloader(httpClient), Localization.DEFAULT, ContentCountry("LK"))
                initialized = true
            }
        }
    }

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getAudioStream" -> {
                val videoId = call.argument<String>("videoId")?.trim().orEmpty()
                if (videoId.isEmpty()) {
                    result.error("INVALID_ID", "Missing videoId", null)
                    return
                }
                executor.execute {
                    try {
                        ensureInit()
                        val info = StreamInfo.getInfo(
                            ServiceList.YouTube,
                            "https://www.youtube.com/watch?v=$videoId",
                        )
                        val audioStreams = info.audioStreams
                            .filter { it.isUrl && it.content.startsWith("http") }

                        val progressive = audioStreams.filter {
                            it.deliveryMethod == DeliveryMethod.PROGRESSIVE_HTTP
                        }
                        val pool = if (progressive.isNotEmpty()) progressive else audioStreams
                        val sorted = pool.sortedWith(
                            compareByDescending<org.schabi.newpipe.extractor.stream.AudioStream> {
                                val fmt = it.format?.mimeType.orEmpty().lowercase()
                                if (fmt.contains("mp4") || fmt.contains("m4a")) 1 else 0
                            }.thenByDescending { it.averageBitrate },
                        )

                        val streamHeaders = hashMapOf("User-Agent" to USER_AGENT)
                        var fallbackChosen: org.schabi.newpipe.extractor.stream.AudioStream? = null
                        for (candidate in sorted.take(4)) {
                            if (fallbackChosen == null) fallbackChosen = candidate
                            if (candidate.deliveryMethod == DeliveryMethod.PROGRESSIVE_HTTP) {
                                if (probeStream(candidate.content, streamHeaders)) {
                                    val payload = hashMapOf<String, Any>(
                                        "url" to candidate.content,
                                        "headers" to streamHeaders,
                                        "mimeType" to (candidate.format?.mimeType ?: "audio/mp4"),
                                        "bitrate" to candidate.averageBitrate,
                                        "isHls" to false,
                                        "durationSec" to info.duration.toInt(),
                                    )
                                    mainHandler.post { result.success(payload) }
                                    return@execute
                                }
                            }
                        }

                        val hlsUrl = info.hlsUrl.orEmpty()
                        if (hlsUrl.startsWith("http")) {
                            val payload = hashMapOf<String, Any>(
                                "url" to hlsUrl,
                                "headers" to streamHeaders,
                                "mimeType" to "application/x-mpegURL",
                                "bitrate" to 128,
                                "isHls" to true,
                                "durationSec" to info.duration.toInt(),
                            )
                            mainHandler.post { result.success(payload) }
                            return@execute
                        }

                        if (fallbackChosen != null) {
                            val payload = hashMapOf<String, Any>(
                                "url" to fallbackChosen.content,
                                "headers" to streamHeaders,
                                "mimeType" to (fallbackChosen.format?.mimeType ?: "audio/mp4"),
                                "bitrate" to fallbackChosen.averageBitrate,
                                "isHls" to (fallbackChosen.deliveryMethod == DeliveryMethod.HLS),
                                "durationSec" to info.duration.toInt(),
                            )
                            mainHandler.post { result.success(payload) }
                            return@execute
                        }

                        mainHandler.post {
                            result.error("NO_AUDIO", "No native audio stream found for $videoId", null)
                        }
                    } catch (e: Exception) {
                        mainHandler.post {
                            result.error("EXTRACT_ERROR", e.message ?: e.javaClass.simpleName, null)
                        }
                    }
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun probeStream(url: String, headers: Map<String, String>): Boolean {
        return try {
            val builder = okhttp3.Request.Builder()
                .url(url)
                .get()
                .addHeader("Range", "bytes=0-1023")
            headers.forEach { (k, v) -> builder.header(k, v) }
            httpClient.newCall(builder.build()).execute().use { resp ->
                resp.code == 200 || resp.code == 206
            }
        } catch (_: Exception) {
            false
        }
    }

    private class OkHttpDownloader(private val client: OkHttpClient) : Downloader() {
        @Throws(IOException::class, ReCaptchaException::class)
        override fun execute(request: NpRequest): NpResponse {
            val httpMethod = request.httpMethod()
            val url = request.url()
            val headers = request.headers()
            val dataToSend = request.dataToSend()

            val body = if (dataToSend != null) {
                dataToSend.toRequestBody(null)
            } else if (httpMethod == "POST" || httpMethod == "PUT") {
                ByteArray(0).toRequestBody(null)
            } else {
                null
            }

            val builder = okhttp3.Request.Builder()
                .method(httpMethod, body)
                .url(url)

            val hasUa = headers.keys.any { it.equals("User-Agent", ignoreCase = true) }
            if (!hasUa) {
                builder.addHeader("User-Agent", USER_AGENT)
            }

            headers.forEach { (name, values) ->
                builder.removeHeader(name)
                values.forEach { value ->
                    builder.addHeader(name, value)
                }
            }

            client.newCall(builder.build()).execute().use { response ->
                if (response.code == 429) {
                    throw ReCaptchaException("reCaptcha Challenge requested", url)
                }
                val responseBody = response.body?.string()
                val latestUrl = response.request.url.toString()
                return NpResponse(
                    response.code,
                    response.message,
                    response.headers.toMultimap(),
                    responseBody,
                    latestUrl,
                )
            }
        }
    }
}
