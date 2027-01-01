package com.mishraa.app.data

import com.mishraa.app.model.Track
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import java.net.URLEncoder
import java.util.concurrent.TimeUnit

class MusicRepository {
    private val client = OkHttpClient.Builder()
        .connectTimeout(12, TimeUnit.SECONDS)
        .readTimeout(15, TimeUnit.SECONDS)
        .build()

    private val jsonType = "application/json; charset=utf-8".toMediaType()
    private val audiusBase = "https://api.audius.co/v1"
    private val appTag = "Mishraa"

    private val accentPalette = listOf(
        "#FF2E63", "#9333EA", "#1DB954", "#06B6D4", "#F59E0B", "#EC4899", "#3B82F6", "#10B981"
    )

    private fun pickAccent(seed: String): String =
        accentPalette[kotlin.math.abs(seed.hashCode()) % accentPalette.size]

    private fun httpGet(url: String, headers: Map<String, String> = emptyMap()): String {
        val builder = Request.Builder().url(url).header("User-Agent", "Mishraa/1.1")
        headers.forEach { (k, v) -> builder.header(k, v) }
        client.newCall(builder.build()).execute().use { resp ->
            if (!resp.isSuccessful) throw IllegalStateException("HTTP ${resp.code}")
            return resp.body?.string().orEmpty()
        }
    }

    /**
     * Unofficial YouTube Music InnerTube Search (WEB_REMIX client — same mechanism used by sigma67/ytmusicapi).
     * Requires ZERO API key and returns real playable videoIds for Sinhala, Hindi, Tamil & Global full songs!
     * Playback uses the official visible YouTube IFrame Embed Player (never rips raw audio streams).
     */
    suspend fun searchYouTubeMusic(query: String, limit: Int = 18): List<Track> =
        withContext(Dispatchers.IO) {
            runCatching {
                val payload = JSONObject()
                    .put(
                        "context",
                        JSONObject().put(
                            "client",
                            JSONObject()
                                .put("clientName", "WEB_REMIX")
                                .put("clientVersion", "1.20261201.01.00")
                                .put("hl", "en")
                                .put("gl", "LK")
                        )
                    )
                    .put("query", query.trim())

                val req = Request.Builder()
                    .url("https://music.youtube.com/youtubei/v1/search?prettyPrint=false")
                    .post(payload.toString().toRequestBody(jsonType))
                    .header("User-Agent", "Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/124.0 Mobile Safari/537.36")
                    .header("Origin", "https://music.youtube.com")
                    .header("Referer", "https://music.youtube.com/")
                    .build()

                val body = client.newCall(req).execute().use { resp ->
                    if (!resp.isSuccessful) return@runCatching emptyList()
                    resp.body?.string().orEmpty()
                }
                parseYtMusicSearch(body, limit)
            }.getOrDefault(emptyList())
        }

    suspend fun fetchYtMusicDiscover(category: String = "All", limit: Int = 16): List<Track> {
        val q = when (category) {
            "Sinhala" -> "new sinhala songs 2026 trending"
            "Hindi" -> "latest hindi bollywood songs 2026"
            "Tamil" -> "new tamil hit songs 2026"
            "English" -> "new english pop hits 2026"
            "Rap/EDM" -> "trending rap edm songs 2026"
            "Acoustic" -> "sinhala unplugged acoustic songs"
            else -> "trending songs sri lanka 2026"
        }
        return searchYouTubeMusic(q, limit)
    }

    private fun parseYtMusicSearch(jsonStr: String, limit: Int): List<Track> {
        val root = JSONObject(jsonStr)
        val out = mutableListOf<Track>()
        val seenIds = mutableSetOf<String>()

        fun extractRunsText(runs: JSONArray?): String {
            if (runs == null) return ""
            val sb = StringBuilder()
            for (i in 0 until runs.length()) {
                sb.append(runs.optJSONObject(i)?.optString("text").orEmpty())
            }
            return sb.toString().trim()
        }

        fun visit(node: Any?) {
            if (out.size >= limit || node == null) return
            when (node) {
                is JSONObject -> {
                    val renderer = node.optJSONObject("musicResponsiveListItemRenderer")
                    if (renderer != null) {
                        var videoId = renderer.optJSONObject("playlistItemData")?.optString("videoId").orEmpty()
                        if (videoId.isBlank()) {
                            videoId = renderer.optJSONObject("overlay")
                                ?.optJSONObject("musicItemThumbnailOverlayRenderer")
                                ?.optJSONObject("content")
                                ?.optJSONObject("musicPlayButtonRenderer")
                                ?.optJSONObject("playNavigationEndpoint")
                                ?.optJSONObject("watchEndpoint")
                                ?.optString("videoId").orEmpty()
                        }
                        if (videoId.length == 11 && seenIds.add(videoId)) {
                            val cols = renderer.optJSONArray("flexColumns")
                            val title = extractRunsText(
                                cols?.optJSONObject(0)
                                    ?.optJSONObject("musicResponsiveListItemFlexColumnRenderer")
                                    ?.optJSONObject("text")
                                    ?.optJSONArray("runs")
                            ).ifBlank { "YT Music Track" }
                            val subRaw = extractRunsText(
                                cols?.optJSONObject(1)
                                    ?.optJSONObject("musicResponsiveListItemFlexColumnRenderer")
                                    ?.optJSONObject("text")
                                    ?.optJSONArray("runs")
                            )
                            val artist = subRaw
                                .split("•")
                                .map { it.trim() }
                                .firstOrNull { it.isNotBlank() && !it.equals("Video", true) && !it.equals("Song", true) && !it.equals("Episode", true) }
                                ?: "YouTube Music"
                            val thumb = "https://i.ytimg.com/vi/$videoId/hqdefault.jpg"
                            out += Track(
                                id = "ytm_$videoId",
                                title = title,
                                artist = artist,
                                album = "YouTube Music",
                                genre = "YT Music",
                                source = "ytmusic",
                                streamUrl = videoId,
                                artworkUrl = thumb,
                                durationSec = 0,
                                downloadable = false,
                                isPreview = false,
                                accentHex = pickAccent(videoId)
                            )
                        }
                    }
                    val keys = node.keys()
                    while (keys.hasNext() && out.size < limit) {
                        visit(node.opt(keys.next()))
                    }
                }
                is JSONArray -> {
                    for (i in 0 until node.length()) {
                        if (out.size >= limit) break
                        visit(node.opt(i))
                    }
                }
            }
        }
        visit(root)
        return out
    }

    /** Full-length, free, legal MP3 tracks from Audius — updates automatically with global releases. */
    suspend fun fetchAudiusTrending(genre: String? = null, limit: Int = 18): List<Track> =
        withContext(Dispatchers.IO) {
            runCatching {
                val allowed = setOf("Electronic", "Hip-Hop/Rap", "Pop", "R&B/Soul", "Ambient", "Rock")
                val gParam = if (!genre.isNullOrBlank() && allowed.contains(genre)) {
                    "&genre=${URLEncoder.encode(genre, "UTF-8")}"
                } else ""
                val body = httpGet("$audiusBase/tracks/trending?limit=$limit$gParam&app_name=$appTag")
                parseAudiusTracks(body)
            }.getOrDefault(emptyList())
        }

    suspend fun searchAudius(query: String, limit: Int = 15): List<Track> =
        withContext(Dispatchers.IO) {
            runCatching {
                val q = URLEncoder.encode(query.trim(), "UTF-8")
                val body = httpGet("$audiusBase/tracks/search?query=$q&limit=$limit&app_name=$appTag")
                parseAudiusTracks(body)
            }.getOrDefault(emptyList())
        }

    private fun parseAudiusTracks(jsonStr: String): List<Track> {
        val out = mutableListOf<Track>()
        val data = JSONObject(jsonStr).optJSONArray("data") ?: return out
        for (i in 0 until data.length()) {
            val t = data.optJSONObject(i) ?: continue
            val id = t.optString("id").takeIf { it.isNotBlank() } ?: continue
            val title = t.optString("title").trim().ifBlank { "Untitled" }
            val user = t.optJSONObject("user")
            val artist = user?.optString("name")?.trim().orEmpty().ifBlank { "Independent Artist" }
            val artworkObj = t.optJSONObject("artwork")
            val art = artworkObj?.optString("480x480")
                ?.ifBlank { artworkObj.optString("150x150") }
                ?.ifBlank { artworkObj.optString("1000x1000") }
                .orEmpty()
            val streamUrl = "$audiusBase/tracks/$id/stream?app_name=$appTag"
            out += Track(
                id = "audius_$id",
                title = title,
                artist = artist,
                album = t.optString("mood").ifBlank { "Audius Live" },
                genre = t.optString("genre").ifBlank { "Electronic" },
                source = "audius",
                streamUrl = streamUrl,
                artworkUrl = art,
                durationSec = t.optInt("duration", 0),
                downloadable = true,
                isPreview = false,
                accentHex = pickAccent(id)
            )
        }
        return out
    }

    /** Live Sri Lanka & Global Top Charts via iTunes RSS + Search (auto-updates, zero API key needed). */
    suspend fun fetchItunesTopCharts(country: String = "lk", limit: Int = 15): List<Track> =
        withContext(Dispatchers.IO) {
            runCatching {
                val url = "https://itunes.apple.com/$country/rss/topsongs/limit=$limit/json"
                val entries = JSONObject(httpGet(url)).optJSONObject("feed")?.optJSONArray("entry")
                    ?: return@runCatching emptyList()
                val out = mutableListOf<Track>()
                for (i in 0 until entries.length()) {
                    val e = entries.optJSONObject(i) ?: continue
                    val id = e.optJSONObject("id")?.optJSONObject("attributes")?.optString("im:id").orEmpty()
                    val title = e.optJSONObject("im:name")?.optString("label").orEmpty()
                    val artist = e.optJSONObject("im:artist")?.optString("label").orEmpty()
                    val album = e.optJSONObject("im:collection")?.optJSONObject("im:name")?.optString("label").orEmpty()
                    val genre = e.optJSONObject("category")?.optJSONObject("attributes")?.optString("label").orEmpty()
                    val images = e.optJSONArray("im:image")
                    val artRaw = images?.optJSONObject(images.length() - 1)?.optString("label").orEmpty()
                    val art = artRaw.replace("170x170", "600x600").replace("100x100", "600x600")
                    var previewUrl = ""
                    val links = e.optJSONArray("link")
                    if (links != null) {
                        for (j in 0 until links.length()) {
                            val attrs = links.optJSONObject(j)?.optJSONObject("attributes") ?: continue
                            if (attrs.optString("rel") == "enclosure") {
                                previewUrl = attrs.optString("href")
                                break
                            }
                        }
                    }
                    if (id.isNotBlank() && title.isNotBlank() && previewUrl.isNotBlank()) {
                        out += Track(
                            id = "itunes_$id",
                            title = title,
                            artist = artist.ifBlank { "Artist" },
                            album = album,
                            genre = genre.ifBlank { if (country == "lk") "Sri Lanka Top" else "Global Top" },
                            source = "itunes",
                            streamUrl = previewUrl,
                            artworkUrl = art,
                            durationSec = 30,
                            downloadable = false,
                            isPreview = true,
                            accentHex = pickAccent(id)
                        )
                    }
                }
                out
            }.getOrDefault(emptyList())
        }

    suspend fun searchItunes(query: String, limit: Int = 12): List<Track> =
        withContext(Dispatchers.IO) {
            runCatching {
                val q = URLEncoder.encode(query.trim(), "UTF-8")
                val body = httpGet("https://itunes.apple.com/search?term=$q&entity=song&limit=$limit")
                val results = JSONObject(body).optJSONArray("results") ?: return@runCatching emptyList()
                val out = mutableListOf<Track>()
                for (i in 0 until results.length()) {
                    val r = results.optJSONObject(i) ?: continue
                    val id = r.optLong("trackId", 0L).toString()
                    val previewUrl = r.optString("previewUrl")
                    if (id == "0" || previewUrl.isBlank()) continue
                    val art = r.optString("artworkUrl100").replace("100x100", "600x600")
                    out += Track(
                        id = "itunes_$id",
                        title = r.optString("trackName").ifBlank { "Track" },
                        artist = r.optString("artistName").ifBlank { "Artist" },
                        album = r.optString("collectionName"),
                        genre = r.optString("primaryGenreName").ifBlank { "Pop" },
                        source = "itunes",
                        streamUrl = previewUrl,
                        artworkUrl = art,
                        durationSec = 30,
                        downloadable = false,
                        isPreview = true,
                        accentHex = pickAccent(id)
                    )
                }
                out
            }.getOrDefault(emptyList())
        }

    /** Optional user-supplied custom Spotify/proxy API test (configured ONLY locally in Settings). */
    suspend fun testCustomApi(baseUrl: String, apiKey: String): Result<String> =
        withContext(Dispatchers.IO) {
            runCatching {
                val cleanBase = baseUrl.trim().trimEnd('/')
                require(cleanBase.startsWith("https://")) { "Base URL must start with https://" }
                val headers = if (apiKey.isNotBlank()) mapOf("Authorization" to "Bearer ${apiKey.trim()}", "x-api-key" to apiKey.trim()) else emptyMap()
                val body = httpGet(cleanBase, headers)
                "Connected (${body.length} bytes)"
            }
        }

    /** Free public synced lyrics lookup via LRCLIB (graceful fallback when unavailable). */
    suspend fun fetchLyrics(title: String, artist: String): String =
        withContext(Dispatchers.IO) {
            runCatching {
                val t = URLEncoder.encode(title.trim(), "UTF-8")
                val a = URLEncoder.encode(artist.trim(), "UTF-8")
                val body = httpGet("https://lrclib.net/api/get?track_name=$t&artist_name=$a")
                val obj = JSONObject(body)
                obj.optString("plainLyrics").ifBlank {
                    obj.optString("syncedLyrics").replace(Regex("\\[\\d+:\\d+(?:\\.\\d+)?]"), "").trim()
                }
            }.getOrDefault("")
        }
}
