package com.mishraa.app.data

import com.mishraa.app.BuildConfig
import com.mishraa.app.model.Playlist
import com.mishraa.app.model.Track
import com.mishraa.app.model.UserSession
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import java.net.URLEncoder
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.TimeUnit

/**
 * Lightweight Firebase Auth + Cloud Firestore REST client targeting ms-dev-os-2026.
 * Zero extra Play Services / google-services.json bloat, 100% compatible with firestore.rules.
 */
class FirebaseRepository {
    private val client = OkHttpClient.Builder()
        .connectTimeout(12, TimeUnit.SECONDS)
        .readTimeout(15, TimeUnit.SECONDS)
        .build()

    private val jsonType = "application/json; charset=utf-8".toMediaType()
    private val apiKey = BuildConfig.FIREBASE_API_KEY
    private val projectId = BuildConfig.FIREBASE_PROJECT_ID
    private val fsBase = "https://firestore.googleapis.com/v1/projects/$projectId/databases/(default)/documents"

    private fun nowIso(): String {
        val sdf = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.US)
        sdf.timeZone = TimeZone.getTimeZone("UTC")
        return sdf.format(Date())
    }

    private fun friendlyAuthError(rawMsg: String): String = when {
        rawMsg.contains("EMAIL_EXISTS") -> "මේ email එක දැනටමත් register වෙලා! Sign In tab එකට යන්න."
        rawMsg.contains("INVALID_LOGIN_CREDENTIALS") || rawMsg.contains("INVALID_PASSWORD") || rawMsg.contains("EMAIL_NOT_FOUND") ->
            "Email හෝ Password වැරදියි. නැවත check කරන්න."
        rawMsg.contains("WEAK_PASSWORD") -> "Password එක අඩුම අකුරු 6ක් දාන්න."
        rawMsg.contains("INVALID_EMAIL") -> "Valid email address එකක් දාන්න."
        rawMsg.contains("OPERATION_NOT_ALLOWED") ->
            "Firebase Console → Authentication → Sign-in method → Email/Password Enable කරන්න."
        else -> rawMsg
    }

    suspend fun signIn(email: String, password: String): Result<UserSession> =
        withContext(Dispatchers.IO) {
            runCatching {
                val payload = JSONObject()
                    .put("email", email.trim())
                    .put("password", password)
                    .put("returnSecureToken", true)
                val req = Request.Builder()
                    .url("https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=$apiKey")
                    .post(payload.toString().toRequestBody(jsonType))
                    .build()
                client.newCall(req).execute().use { resp ->
                    val body = resp.body?.string().orEmpty()
                    val obj = JSONObject(body.ifBlank { "{}" })
                    if (!resp.isSuccessful) {
                        val msg = obj.optJSONObject("error")?.optString("message").orEmpty().ifBlank { "Auth error ${resp.code}" }
                        throw IllegalStateException(friendlyAuthError(msg))
                    }
                    UserSession(
                        uid = obj.getString("localId"),
                        email = obj.optString("email", email.trim()),
                        displayName = obj.optString("displayName").ifBlank { email.substringBefore("@") },
                        idToken = obj.getString("idToken"),
                        refreshToken = obj.optString("refreshToken")
                    )
                }
            }
        }

    suspend fun signUp(name: String, email: String, password: String): Result<UserSession> =
        withContext(Dispatchers.IO) {
            runCatching {
                val payload = JSONObject()
                    .put("email", email.trim())
                    .put("password", password)
                    .put("returnSecureToken", true)
                val req = Request.Builder()
                    .url("https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=$apiKey")
                    .post(payload.toString().toRequestBody(jsonType))
                    .build()
                val session = client.newCall(req).execute().use { resp ->
                    val body = resp.body?.string().orEmpty()
                    val obj = JSONObject(body.ifBlank { "{}" })
                    if (!resp.isSuccessful) {
                        val msg = obj.optJSONObject("error")?.optString("message").orEmpty().ifBlank { "Auth error ${resp.code}" }
                        throw IllegalStateException(friendlyAuthError(msg))
                    }
                    UserSession(
                        uid = obj.getString("localId"),
                        email = obj.optString("email", email.trim()),
                        displayName = name.trim().ifBlank { email.substringBefore("@") },
                        idToken = obj.getString("idToken"),
                        refreshToken = obj.optString("refreshToken")
                    )
                }
                // Update display name + create profile doc in Firestore
                runCatching {
                    val upd = JSONObject()
                        .put("idToken", session.idToken)
                        .put("displayName", session.displayName)
                        .put("returnSecureToken", false)
                    val r2 = Request.Builder()
                        .url("https://identitytoolkit.googleapis.com/v1/accounts:update?key=$apiKey")
                        .post(upd.toString().toRequestBody(jsonType))
                        .build()
                    client.newCall(r2).execute().close()
                }
                saveUserProfile(session, "crimson")
                session
            }
        }

    suspend fun resetPassword(email: String): Result<Unit> =
        withContext(Dispatchers.IO) {
            runCatching {
                val payload = JSONObject()
                    .put("requestType", "PASSWORD_RESET")
                    .put("email", email.trim())
                val req = Request.Builder()
                    .url("https://identitytoolkit.googleapis.com/v1/accounts:sendOobCode?key=$apiKey")
                    .post(payload.toString().toRequestBody(jsonType))
                    .build()
                client.newCall(req).execute().use { resp ->
                    if (!resp.isSuccessful) {
                        val body = resp.body?.string().orEmpty()
                        val msg = JSONObject(body.ifBlank { "{}" }).optJSONObject("error")?.optString("message").orEmpty()
                        throw IllegalStateException(friendlyAuthError(msg.ifBlank { "HTTP ${resp.code}" }))
                    }
                }
            }
        }

    suspend fun refreshSession(old: UserSession): Result<UserSession> =
        withContext(Dispatchers.IO) {
            runCatching {
                val body = "grant_type=refresh_token&refresh_token=${URLEncoder.encode(old.refreshToken, "UTF-8")}"
                    .toRequestBody("application/x-www-form-urlencoded".toMediaType())
                val req = Request.Builder()
                    .url("https://securetoken.googleapis.com/v1/token?key=$apiKey")
                    .post(body)
                    .build()
                client.newCall(req).execute().use { resp ->
                    val raw = resp.body?.string().orEmpty()
                    if (!resp.isSuccessful) throw IllegalStateException("Session expired")
                    val obj = JSONObject(raw)
                    old.copy(
                        idToken = obj.getString("id_token"),
                        refreshToken = obj.optString("refresh_token", old.refreshToken)
                    )
                }
            }
        }

    // ---- Firestore Helpers ----
    private fun strVal(v: String) = JSONObject().put("stringValue", v)
    private fun intVal(v: Int) = JSONObject().put("integerValue", v.toString())
    private fun boolVal(v: Boolean) = JSONObject().put("booleanValue", v)
    private fun arrVal(items: List<String>): JSONObject {
        val arr = JSONArray()
        items.forEach { arr.put(strVal(it)) }
        return JSONObject().put("arrayValue", JSONObject().put("values", arr))
    }

    private fun patchDoc(session: UserSession, path: String, fields: JSONObject) {
        val body = JSONObject().put("fields", fields).toString().toRequestBody(jsonType)
        val req = Request.Builder()
            .url("$fsBase/$path")
            .header("Authorization", "Bearer ${session.idToken}")
            .patch(body)
            .build()
        client.newCall(req).execute().use { resp ->
            if (!resp.isSuccessful) throw IllegalStateException("Firestore HTTP ${resp.code}")
        }
    }

    private fun deleteDoc(session: UserSession, path: String) {
        val req = Request.Builder()
            .url("$fsBase/$path")
            .header("Authorization", "Bearer ${session.idToken}")
            .delete()
            .build()
        client.newCall(req).execute().close()
    }

    private fun listDocs(session: UserSession, path: String): JSONArray {
        val req = Request.Builder()
            .url("$fsBase/$path?pageSize=200")
            .header("Authorization", "Bearer ${session.idToken}")
            .get()
            .build()
        client.newCall(req).execute().use { resp ->
            if (!resp.isSuccessful) return JSONArray()
            val raw = resp.body?.string().orEmpty()
            return JSONObject(raw.ifBlank { "{}" }).optJSONArray("documents") ?: JSONArray()
        }
    }

    suspend fun saveUserProfile(session: UserSession, themeKey: String) =
        withContext(Dispatchers.IO) {
            runCatching {
                val fields = JSONObject()
                    .put("displayName", strVal(session.displayName.take(80)))
                    .put("email", strVal(session.email.take(120)))
                    .put("theme", strVal(themeKey))
                    .put("updatedAt", strVal(nowIso()))
                patchDoc(session, "mishraa_users/${session.uid}", fields)
            }
        }

    suspend fun fetchUserTheme(session: UserSession): String? =
        withContext(Dispatchers.IO) {
            runCatching {
                val req = Request.Builder()
                    .url("$fsBase/mishraa_users/${session.uid}")
                    .header("Authorization", "Bearer ${session.idToken}")
                    .get()
                    .build()
                client.newCall(req).execute().use { resp ->
                    if (!resp.isSuccessful) return@runCatching null
                    JSONObject(resp.body?.string().orEmpty())
                        .optJSONObject("fields")
                        ?.optJSONObject("theme")
                        ?.optString("stringValue")
                }
            }.getOrNull()
        }

    suspend fun saveLikedTrack(session: UserSession, t: Track) =
        withContext(Dispatchers.IO) {
            runCatching {
                val safeId = t.id.replace(Regex("[^a-zA-Z0-9_-]"), "_").take(110)
                val fields = JSONObject()
                    .put("id", strVal(t.id.take(120)))
                    .put("title", strVal(t.title.take(200)))
                    .put("artist", strVal(t.artist.take(200)))
                    .put("album", strVal(t.album.take(200)))
                    .put("genre", strVal(t.genre.take(80)))
                    .put("source", strVal(if (t.source in listOf("audius", "itunes", "local", "custom", "ytmusic")) t.source else "custom"))
                    .put("streamUrl", strVal(t.streamUrl.take(1000)))
                    .put("artworkUrl", strVal(t.artworkUrl.take(1000)))
                    .put("duration", intVal(t.durationSec.coerceIn(0, 36000)))
                    .put("downloadable", boolVal(t.downloadable))
                    .put("likedAt", strVal(nowIso()))
                patchDoc(session, "mishraa_users/${session.uid}/liked/$safeId", fields)
            }
        }

    suspend fun removeLikedTrack(session: UserSession, trackId: String) =
        withContext(Dispatchers.IO) {
            runCatching {
                val safeId = trackId.replace(Regex("[^a-zA-Z0-9_-]"), "_").take(110)
                deleteDoc(session, "mishraa_users/${session.uid}/liked/$safeId")
            }
        }

    suspend fun fetchLikedTracks(session: UserSession): List<Track> =
        withContext(Dispatchers.IO) {
            runCatching {
                val docs = listDocs(session, "mishraa_users/${session.uid}/liked")
                val out = mutableListOf<Track>()
                for (i in 0 until docs.length()) {
                    val f = docs.optJSONObject(i)?.optJSONObject("fields") ?: continue
                    val id = f.optJSONObject("id")?.optString("stringValue").orEmpty()
                    val title = f.optJSONObject("title")?.optString("stringValue").orEmpty()
                    val stream = f.optJSONObject("streamUrl")?.optString("stringValue").orEmpty()
                    if (id.isBlank() || title.isBlank() || stream.isBlank()) continue
                    val src = f.optJSONObject("source")?.optString("stringValue").orEmpty().ifBlank { "audius" }
                    out += Track(
                        id = id,
                        title = title,
                        artist = f.optJSONObject("artist")?.optString("stringValue").orEmpty(),
                        album = f.optJSONObject("album")?.optString("stringValue").orEmpty(),
                        genre = f.optJSONObject("genre")?.optString("stringValue").orEmpty(),
                        source = src,
                        streamUrl = stream,
                        artworkUrl = f.optJSONObject("artworkUrl")?.optString("stringValue").orEmpty(),
                        durationSec = f.optJSONObject("duration")?.optString("integerValue")?.toIntOrNull() ?: 0,
                        downloadable = f.optJSONObject("downloadable")?.optBoolean("booleanValue") ?: (src == "audius"),
                        isPreview = src == "itunes"
                    )
                }
                out
            }.getOrDefault(emptyList())
        }

    suspend fun savePlaylist(session: UserSession, p: Playlist) =
        withContext(Dispatchers.IO) {
            runCatching {
                val safeId = p.id.replace(Regex("[^a-zA-Z0-9_-]"), "_").take(80)
                val fields = JSONObject()
                    .put("id", strVal(safeId))
                    .put("name", strVal(p.name.take(120)))
                    .put("description", strVal(p.description.take(400)))
                    .put("trackIds", arrVal(p.trackIds.take(500)))
                    .put("colorHex", strVal(p.colorHex.take(20)))
                    .put("updatedAt", strVal(nowIso()))
                patchDoc(session, "mishraa_users/${session.uid}/playlists/$safeId", fields)
            }
        }

    suspend fun deletePlaylist(session: UserSession, playlistId: String) =
        withContext(Dispatchers.IO) {
            runCatching {
                val safeId = playlistId.replace(Regex("[^a-zA-Z0-9_-]"), "_").take(80)
                deleteDoc(session, "mishraa_users/${session.uid}/playlists/$safeId")
            }
        }

    suspend fun fetchPlaylists(session: UserSession): List<Playlist> =
        withContext(Dispatchers.IO) {
            runCatching {
                val docs = listDocs(session, "mishraa_users/${session.uid}/playlists")
                val out = mutableListOf<Playlist>()
                for (i in 0 until docs.length()) {
                    val f = docs.optJSONObject(i)?.optJSONObject("fields") ?: continue
                    val id = f.optJSONObject("id")?.optString("stringValue").orEmpty()
                    val name = f.optJSONObject("name")?.optString("stringValue").orEmpty()
                    if (id.isBlank() || name.isBlank()) continue
                    val vals = f.optJSONObject("trackIds")?.optJSONObject("arrayValue")?.optJSONArray("values")
                    val ids = mutableListOf<String>()
                    if (vals != null) {
                        for (j in 0 until vals.length()) {
                            vals.optJSONObject(j)?.optString("stringValue")?.takeIf { it.isNotBlank() }?.let { ids += it }
                        }
                    }
                    out += Playlist(
                        id = id,
                        name = name,
                        description = f.optJSONObject("description")?.optString("stringValue").orEmpty(),
                        trackIds = ids,
                        colorHex = f.optJSONObject("colorHex")?.optString("stringValue").orEmpty().ifBlank { "#FF2E63" },
                        updatedAt = f.optJSONObject("updatedAt")?.optString("stringValue").orEmpty()
                    )
                }
                out
            }.getOrDefault(emptyList())
        }

    suspend fun recordHistory(session: UserSession, t: Track) =
        withContext(Dispatchers.IO) {
            runCatching {
                val safeId = t.id.replace(Regex("[^a-zA-Z0-9_-]"), "_").take(110)
                val fields = JSONObject()
                    .put("trackId", strVal(t.id.take(120)))
                    .put("title", strVal(t.title.take(200)))
                    .put("artist", strVal(t.artist.take(200)))
                    .put("source", strVal(t.source.take(40)))
                    .put("artworkUrl", strVal(t.artworkUrl.take(1000)))
                    .put("playedAt", strVal(nowIso()))
                patchDoc(session, "mishraa_users/${session.uid}/history/$safeId", fields)
            }
        }
}
