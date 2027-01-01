package com.mishraa.app.ui

import android.app.Application
import android.content.Context
import android.net.Uri
import android.provider.OpenableColumns
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.mishraa.app.BuildConfig
import com.mishraa.app.audio.MishraaAudioEngine
import com.mishraa.app.data.FirebaseRepository
import com.mishraa.app.data.MusicRepository
import com.mishraa.app.data.OfflineDownloadManager
import com.mishraa.app.data.UpdateChecker
import com.mishraa.app.model.AppThemeId
import com.mishraa.app.model.EQ_PRESETS
import com.mishraa.app.model.MainTab
import com.mishraa.app.model.Playlist
import com.mishraa.app.model.RepeatMode
import com.mishraa.app.model.Track
import com.mishraa.app.model.UpdateInfo
import com.mishraa.app.model.UserSession
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.UUID

data class MishraaUiState(
    val themeId: AppThemeId = AppThemeId.CRIMSON,
    val selectedTab: MainTab = MainTab.HOME,
    val showAuthScreen: Boolean = true,
    val guestMode: Boolean = false,
    val session: UserSession? = null,
    val authBusy: Boolean = false,
    val authMessage: String = "",
    val toast: String = "",

    // Live auto-updating catalog
    val loadingHome: Boolean = false,
    val ytMusicDiscover: List<Track> = emptyList(),
    val audiusTrending: List<Track> = emptyList(),
    val sriLankaTop: List<Track> = emptyList(),
    val globalTop: List<Track> = emptyList(),
    val selectedGenre: String = "All",
    val localTracks: List<Track> = emptyList(),

    // Search
    val searchQuery: String = "",
    val searching: Boolean = false,
    val searchResults: List<Track> = emptyList(),

    // Library
    val likedTracks: List<Track> = emptyList(),
    val playlists: List<Playlist> = emptyList(),
    val recentlyPlayed: List<Track> = emptyList(),
    val downloadedIds: Set<String> = emptySet(),
    val downloadProgress: Map<String, Float> = emptyMap(),
    val storageUsedMb: Double = 0.0,

    // Playback
    val queue: List<Track> = emptyList(),
    val currentTrack: Track? = null,
    val isPlaying: Boolean = false,
    val positionMs: Int = 0,
    val durationMs: Int = 0,
    val shuffle: Boolean = false,
    val repeatMode: RepeatMode = RepeatMode.OFF,
    val speed: Float = 1f,
    val eqBands: List<Int> = EQ_PRESETS.first().bands,
    val eqPresetName: String = EQ_PRESETS.first().name,
    val sleepMinutesLeft: Int = 0,
    val nowPlayingOpen: Boolean = false,
    val lyricsText: String = "",
    val lyricsLoading: Boolean = false,

    // Dual-Deck Mix Lab
    val deckATrack: Track? = null,
    val deckBTrack: Track? = null,
    val deckBPlaying: Boolean = false,
    val crossfader: Float = 0f,
    val autoMixRunning: Boolean = false,

    // Custom Spotify-compatible API slot (device-local ONLY, never in git)
    val customApiBaseUrl: String = "",
    val customApiKey: String = "",
    val customApiStatus: String = "",

    // GitHub Auto-Updater
    val updateInfo: UpdateInfo? = null,
    val showUpdateDialog: Boolean = false,
    val checkingUpdate: Boolean = false,
    val updatingApk: Boolean = false,
    val updateProgress: Float = 0f,
    val updateProgressLabel: String = "",
    val downloadedApkFile: File? = null
)

class MishraaViewModel(application: Application) : AndroidViewModel(application) {
    private val prefs = application.getSharedPreferences("mishraa_prefs_v1", Context.MODE_PRIVATE)
    private val musicRepo = MusicRepository()
    private val firebaseRepo = FirebaseRepository()
    private val downloader = OfflineDownloadManager(application)
    private val updater = UpdateChecker(application)
    private val audio = MishraaAudioEngine(application)

    private val _state = MutableStateFlow(MishraaUiState())
    val state: StateFlow<MishraaUiState> = _state.asStateFlow()

    private var tickerJob: Job? = null
    private var sleepJob: Job? = null
    private var autoMixJob: Job? = null
    private var toastJob: Job? = null

    private val allKnownTracks = LinkedHashMap<String, Track>()

    init {
        audio.onMainPrepared = { dur ->
            _state.update { it.copy(durationMs = dur, isPlaying = true) }
            startTicker()
        }
        audio.onMainCompleted = {
            if (_state.value.repeatMode == RepeatMode.ONE) {
                audio.seekTo(0)
                audio.resumeMain()
            } else {
                playNext()
            }
        }
        audio.onMainError = { msg ->
            showToast("⚠ $msg")
            _state.update { it.copy(isPlaying = false) }
        }
        audio.onDeckBStateChanged = { playing ->
            _state.update { it.copy(deckBPlaying = playing) }
        }

        restoreLocalState()
        refreshHomeCatalog()
        checkForAppUpdate(silent = true)
    }

    private fun restoreLocalState() {
        val theme = AppThemeId.fromKey(prefs.getString("theme", "crimson"))
        val guest = prefs.getBoolean("guest_mode", false)
        val uid = prefs.getString("auth_uid", null)
        val email = prefs.getString("auth_email", null)
        val name = prefs.getString("auth_name", null)
        val idTok = prefs.getString("auth_id_token", null)
        val refTok = prefs.getString("auth_refresh_token", null)
        val restoredSession = if (!uid.isNullOrBlank() && !email.isNullOrBlank() && !idTok.isNullOrBlank() && !refTok.isNullOrBlank()) {
            UserSession(uid, email, name ?: email.substringBefore("@"), idTok, refTok)
        } else null

        val localTracks = loadTracksList("local_tracks_json")
        val liked = loadTracksList("liked_tracks_json")
        val playlists = loadPlaylists("playlists_json")
        val recent = loadTracksList("recent_tracks_json")
        (localTracks + liked + recent).forEach { allKnownTracks[it.id] = it }

        val customBase = prefs.getString("custom_api_base", "").orEmpty()
        val customKey = prefs.getString("custom_api_key", "").orEmpty()

        val downloaded = allKnownTracks.keys.filter { downloader.isDownloaded(it) }.toSet()

        _state.update {
            it.copy(
                themeId = theme,
                session = restoredSession,
                guestMode = guest,
                showAuthScreen = restoredSession == null && !guest,
                localTracks = localTracks,
                likedTracks = liked,
                playlists = playlists,
                recentlyPlayed = recent,
                downloadedIds = downloaded,
                storageUsedMb = downloader.totalSizeMb(),
                customApiBaseUrl = customBase,
                customApiKey = customKey
            )
        }

        if (restoredSession != null) {
            viewModelScope.launch {
                val refreshed = firebaseRepo.refreshSession(restoredSession).getOrNull() ?: restoredSession
                saveSession(refreshed)
                syncFromCloud(refreshed)
            }
        }
    }

    private fun saveSession(s: UserSession?) {
        val e = prefs.edit()
        if (s == null) {
            e.remove("auth_uid").remove("auth_email").remove("auth_name").remove("auth_id_token").remove("auth_refresh_token")
        } else {
            e.putString("auth_uid", s.uid)
                .putString("auth_email", s.email)
                .putString("auth_name", s.displayName)
                .putString("auth_id_token", s.idToken)
                .putString("auth_refresh_token", s.refreshToken)
        }
        e.apply()
        _state.update { it.copy(session = s) }
    }

    private fun saveTracksList(key: String, list: List<Track>) {
        val arr = JSONArray()
        list.take(150).forEach { t ->
            arr.put(
                JSONObject()
                    .put("id", t.id)
                    .put("title", t.title)
                    .put("artist", t.artist)
                    .put("album", t.album)
                    .put("genre", t.genre)
                    .put("source", t.source)
                    .put("streamUrl", t.streamUrl)
                    .put("artworkUrl", t.artworkUrl)
                    .put("durationSec", t.durationSec)
                    .put("downloadable", t.downloadable)
                    .put("isPreview", t.isPreview)
                    .put("accentHex", t.accentHex)
            )
        }
        prefs.edit().putString(key, arr.toString()).apply()
    }

    private fun loadTracksList(key: String): List<Track> = runCatching {
        val arr = JSONArray(prefs.getString(key, "[]") ?: "[]")
        val out = mutableListOf<Track>()
        for (i in 0 until arr.length()) {
            val o = arr.optJSONObject(i) ?: continue
            out += Track(
                id = o.optString("id"),
                title = o.optString("title"),
                artist = o.optString("artist"),
                album = o.optString("album"),
                genre = o.optString("genre"),
                source = o.optString("source"),
                streamUrl = o.optString("streamUrl"),
                artworkUrl = o.optString("artworkUrl"),
                durationSec = o.optInt("durationSec", 0),
                downloadable = o.optBoolean("downloadable", false),
                isPreview = o.optBoolean("isPreview", false),
                accentHex = o.optString("accentHex", "#FF2E63")
            )
        }
        out
    }.getOrDefault(emptyList())

    private fun savePlaylists(list: List<Playlist>) {
        val arr = JSONArray()
        list.forEach { p ->
            val tids = JSONArray()
            p.trackIds.forEach { tids.put(it) }
            arr.put(
                JSONObject()
                    .put("id", p.id)
                    .put("name", p.name)
                    .put("description", p.description)
                    .put("trackIds", tids)
                    .put("colorHex", p.colorHex)
            )
        }
        prefs.edit().putString("playlists_json", arr.toString()).apply()
    }

    private fun loadPlaylists(key: String): List<Playlist> = runCatching {
        val arr = JSONArray(prefs.getString(key, "[]") ?: "[]")
        val out = mutableListOf<Playlist>()
        for (i in 0 until arr.length()) {
            val o = arr.optJSONObject(i) ?: continue
            val tArr = o.optJSONArray("trackIds") ?: JSONArray()
            val ids = (0 until tArr.length()).mapNotNull { tArr.optString(it).takeIf(String::isNotBlank) }
            out += Playlist(
                id = o.optString("id"),
                name = o.optString("name"),
                description = o.optString("description"),
                trackIds = ids,
                colorHex = o.optString("colorHex", "#FF2E63")
            )
        }
        out
    }.getOrDefault(emptyList())

    fun showToast(msg: String) {
        _state.update { it.copy(toast = msg) }
        toastJob?.cancel()
        toastJob = viewModelScope.launch {
            delay(2800)
            _state.update { it.copy(toast = "") }
        }
    }

    fun selectTab(tab: MainTab) {
        _state.update { it.copy(selectedTab = tab) }
        if (tab == MainTab.MIX) {
            audio.setMixMode(true, _state.value.crossfader)
        }
    }

    fun setTheme(themeId: AppThemeId) {
        prefs.edit().putString("theme", themeId.key).apply()
        _state.update { it.copy(themeId = themeId) }
        val s = _state.value.session
        if (s != null) {
            viewModelScope.launch { firebaseRepo.saveUserProfile(s, themeId.key) }
        }
    }

    // ---- Firebase Auth Actions ----
    fun signIn(email: String, pass: String) {
        if (email.isBlank() || pass.isBlank()) {
            _state.update { it.copy(authMessage = "Email සහ Password දෙකම දාන්න.") }
            return
        }
        viewModelScope.launch {
            _state.update { it.copy(authBusy = true, authMessage = "") }
            firebaseRepo.signIn(email, pass)
                .onSuccess { session ->
                    saveSession(session)
                    prefs.edit().putBoolean("guest_mode", false).apply()
                    _state.update { it.copy(authBusy = false, showAuthScreen = false, guestMode = false) }
                    showToast("Welcome back, ${session.displayName}! 🎵")
                    syncFromCloud(session)
                }
                .onFailure { err ->
                    _state.update { it.copy(authBusy = false, authMessage = err.message ?: "Login failed") }
                }
        }
    }

    fun signUp(name: String, email: String, pass: String) {
        if (email.isBlank() || pass.length < 6) {
            _state.update { it.copy(authMessage = "Valid email සහ අකුරු 6+ password එකක් දාන්න.") }
            return
        }
        viewModelScope.launch {
            _state.update { it.copy(authBusy = true, authMessage = "") }
            firebaseRepo.signUp(name, email, pass)
                .onSuccess { session ->
                    saveSession(session)
                    prefs.edit().putBoolean("guest_mode", false).apply()
                    _state.update { it.copy(authBusy = false, showAuthScreen = false, guestMode = false) }
                    showToast("Mishraa account created! ☁ Synced")
                }
                .onFailure { err ->
                    _state.update { it.copy(authBusy = false, authMessage = err.message ?: "Sign up failed") }
                }
        }
    }

    fun forgotPassword(email: String) {
        if (email.isBlank()) {
            _state.update { it.copy(authMessage = "Reset link එවන්න email එක type කරන්න.") }
            return
        }
        viewModelScope.launch {
            _state.update { it.copy(authBusy = true) }
            firebaseRepo.resetPassword(email)
                .onSuccess { _state.update { it.copy(authBusy = false, authMessage = "✓ Reset link sent to $email") } }
                .onFailure { err -> _state.update { it.copy(authBusy = false, authMessage = err.message ?: "Error") } }
        }
    }

    fun continueAsGuest() {
        prefs.edit().putBoolean("guest_mode", true).apply()
        _state.update { it.copy(guestMode = true, showAuthScreen = false) }
        showToast("Guest mode — Login later to cloud sync!")
    }

    fun openLoginScreen() {
        _state.update { it.copy(showAuthScreen = true) }
    }

    fun signOut() {
        saveSession(null)
        prefs.edit().putBoolean("guest_mode", false).apply()
        _state.update { it.copy(showAuthScreen = true, guestMode = false) }
        showToast("Signed out")
    }

    private fun syncFromCloud(session: UserSession) {
        viewModelScope.launch {
            val remoteTheme = firebaseRepo.fetchUserTheme(session)
            if (!remoteTheme.isNullOrBlank()) {
                val tid = AppThemeId.fromKey(remoteTheme)
                prefs.edit().putString("theme", tid.key).apply()
                _state.update { it.copy(themeId = tid) }
            }
            val remoteLiked = firebaseRepo.fetchLikedTracks(session)
            if (remoteLiked.isNotEmpty()) {
                remoteLiked.forEach { allKnownTracks[it.id] = it }
                val merged = (remoteLiked + _state.value.likedTracks).distinctBy { it.id }
                saveTracksList("liked_tracks_json", merged)
                _state.update { it.copy(likedTracks = merged) }
            }
            val remotePlaylists = firebaseRepo.fetchPlaylists(session)
            if (remotePlaylists.isNotEmpty()) {
                val mergedPl = (remotePlaylists + _state.value.playlists).distinctBy { it.id }
                savePlaylists(mergedPl)
                _state.update { it.copy(playlists = mergedPl) }
            }
        }
    }

    // ---- Catalog & Search ----
    fun refreshHomeCatalog(genre: String = _state.value.selectedGenre) {
        viewModelScope.launch {
            _state.update { it.copy(loadingHome = true, selectedGenre = genre) }
            val ytm = musicRepo.fetchYtMusicDiscover(category = genre, limit = 16)
            val audius = musicRepo.fetchAudiusTrending(genre = genre, limit = 18)
            val lk = musicRepo.fetchItunesTopCharts(country = "lk", limit = 15)
            val global = musicRepo.fetchItunesTopCharts(country = "us", limit = 15)
            (ytm + audius + lk + global).forEach { allKnownTracks[it.id] = it }
            val dl = allKnownTracks.keys.filter { downloader.isDownloaded(it) }.toSet()
            _state.update {
                it.copy(
                    loadingHome = false,
                    ytMusicDiscover = ytm,
                    audiusTrending = audius,
                    sriLankaTop = lk,
                    globalTop = global,
                    downloadedIds = dl,
                    deckATrack = it.deckATrack ?: audius.firstOrNull(),
                    deckBTrack = it.deckBTrack ?: audius.getOrNull(1)
                )
            }
        }
    }

    fun updateSearchQuery(q: String) {
        _state.update { it.copy(searchQuery = q) }
    }

    fun runSearch(customQuery: String = _state.value.searchQuery) {
        val q = customQuery.trim()
        if (q.isBlank()) return
        _state.update { it.copy(searchQuery = q, searching = true) }
        viewModelScope.launch {
            val ytmRes = musicRepo.searchYouTubeMusic(q, limit = 16)
            val audiusRes = musicRepo.searchAudius(q, limit = 12)
            val itunesRes = musicRepo.searchItunes(q, limit = 10)
            val combined = ytmRes + audiusRes + itunesRes
            combined.forEach { allKnownTracks[it.id] = it }
            _state.update { it.copy(searching = false, searchResults = combined) }
        }
    }

    // ---- Playback ----
    fun playTrack(track: Track, newQueue: List<Track>? = null) {
        allKnownTracks[track.id] = track
        val q = newQueue ?: _state.value.queue.ifEmpty { listOf(track) }
        val recent = (listOf(track) + _state.value.recentlyPlayed.filterNot { it.id == track.id }).take(30)
        saveTracksList("recent_tracks_json", recent)

        if (track.source == "ytmusic") {
            // Stop native MediaPlayer and display the visible official YouTube IFrame Player
            audio.pauseMain()
            audio.pauseDeckB()
            _state.update {
                it.copy(
                    currentTrack = track,
                    queue = q,
                    positionMs = 0,
                    durationMs = 0,
                    isPlaying = true,
                    recentlyPlayed = recent,
                    nowPlayingOpen = true,
                    lyricsText = ""
                )
            }
            _state.value.session?.let { s ->
                viewModelScope.launch { firebaseRepo.recordHistory(s, track) }
            }
            return
        }

        val localDownloaded = downloader.isDownloaded(track.id)
        val sourceToPlay = when {
            localDownloaded -> downloader.fileFor(track.id).absolutePath
            else -> track.streamUrl
        }

        _state.update {
            it.copy(
                currentTrack = track,
                deckATrack = track,
                queue = q,
                positionMs = 0,
                durationMs = track.durationSec * 1000,
                isPlaying = true,
                recentlyPlayed = recent,
                lyricsText = ""
            )
        }
        audio.setMixMode(_state.value.selectedTab == MainTab.MIX, _state.value.crossfader)
        audio.playMain(
            source = sourceToPlay,
            isLocalUri = track.source == "local" && !localDownloaded,
            isFilePath = localDownloaded
        )
        _state.value.session?.let { s ->
            viewModelScope.launch { firebaseRepo.recordHistory(s, track) }
        }
    }

    fun togglePlayPause() {
        val st = _state.value
        val cur = st.currentTrack
        if (cur == null) {
            val first = st.ytMusicDiscover.firstOrNull() ?: st.audiusTrending.firstOrNull() ?: st.sriLankaTop.firstOrNull()
            if (first != null) playTrack(first, st.ytMusicDiscover.ifEmpty { st.audiusTrending })
            return
        }
        if (cur.source == "ytmusic") {
            _state.update { it.copy(nowPlayingOpen = true) }
            return
        }
        if (audio.isMainPlaying()) {
            audio.pauseMain()
            _state.update { it.copy(isPlaying = false) }
        } else {
            audio.resumeMain()
            _state.update { it.copy(isPlaying = true) }
            startTicker()
        }
    }

    fun seekTo(ms: Int) {
        audio.seekTo(ms)
        _state.update { it.copy(positionMs = ms) }
    }

    fun playNext() {
        val st = _state.value
        val q = st.queue
        if (q.isEmpty()) return
        val next = if (st.shuffle && q.size > 1) {
            q.filterNot { it.id == st.currentTrack?.id }.random()
        } else {
            val idx = q.indexOfFirst { it.id == st.currentTrack?.id }
            val nextIdx = idx + 1
            if (nextIdx >= q.size) {
                if (st.repeatMode == RepeatMode.ALL) 0 else return
            } else nextIdx
            q[if (nextIdx >= q.size) 0 else nextIdx]
        }
        playTrack(next, q)
    }

    fun playPrev() {
        val st = _state.value
        if (st.positionMs > 4000) { seekTo(0); return }
        val q = st.queue
        if (q.isEmpty()) return
        val idx = q.indexOfFirst { it.id == st.currentTrack?.id }
        val prevIdx = if (idx <= 0) q.lastIndex else idx - 1
        playTrack(q[prevIdx], q)
    }

    fun toggleShuffle() {
        _state.update { it.copy(shuffle = !it.shuffle) }
    }

    fun cycleRepeat() {
        _state.update {
            val next = when (it.repeatMode) {
                RepeatMode.OFF -> RepeatMode.ALL
                RepeatMode.ALL -> RepeatMode.ONE
                RepeatMode.ONE -> RepeatMode.OFF
            }
            it.copy(repeatMode = next)
        }
    }

    fun setNowPlayingOpen(open: Boolean) {
        _state.update { it.copy(nowPlayingOpen = open) }
    }

    fun setSpeed(speed: Float) {
        audio.setSpeed(speed)
        _state.update { it.copy(speed = speed) }
    }

    fun setEqPreset(name: String, bands: List<Int>) {
        audio.applyEqBands(bands)
        _state.update { it.copy(eqPresetName = name, eqBands = bands) }
    }

    fun setEqBand(index: Int, value: Int) {
        val next = _state.value.eqBands.toMutableList()
        if (index in next.indices) {
            next[index] = value.coerceIn(-100, 100)
            audio.applyEqBands(next)
            _state.update { it.copy(eqBands = next, eqPresetName = "Custom") }
        }
    }

    fun setSleepTimer(minutes: Int) {
        sleepJob?.cancel()
        _state.update { it.copy(sleepMinutesLeft = minutes) }
        if (minutes <= 0) { showToast("Sleep timer off"); return }
        showToast("Sleep timer: ${minutes}m")
        sleepJob = viewModelScope.launch {
            var left = minutes
            while (left > 0) {
                delay(60_000L)
                left--
                _state.update { it.copy(sleepMinutesLeft = left) }
            }
            audio.pauseMain()
            audio.pauseDeckB()
            _state.update { it.copy(isPlaying = false, sleepMinutesLeft = 0) }
            showToast("Good night! Sleep timer paused playback.")
        }
    }

    fun loadLyricsForCurrent() {
        val t = _state.value.currentTrack ?: return
        _state.update { it.copy(lyricsLoading = true) }
        viewModelScope.launch {
            val lyr = musicRepo.fetchLyrics(t.title, t.artist)
            _state.update {
                it.copy(
                    lyricsLoading = false,
                    lyricsText = lyr.ifBlank { "No synced lyrics found for \"${t.title}\".\nEnjoy the music on Mishraa! 🎵" }
                )
            }
        }
    }

    private fun startTicker() {
        tickerJob?.cancel()
        tickerJob = viewModelScope.launch {
            while (true) {
                if (audio.isMainPlaying()) {
                    _state.update {
                        it.copy(
                            positionMs = audio.positionMs(),
                            durationMs = audio.durationMs().coerceAtLeast(it.durationMs)
                        )
                    }
                }
                delay(500L)
            }
        }
    }

    // ---- Dual-Deck DJ Mix Lab ----
    fun loadDeckA(track: Track) {
        playTrack(track)
        _state.update { it.copy(deckATrack = track) }
    }

    fun loadDeckB(track: Track) {
        allKnownTracks[track.id] = track
        val dl = downloader.isDownloaded(track.id)
        val src = if (dl) downloader.fileFor(track.id).absolutePath else track.streamUrl
        _state.update { it.copy(deckBTrack = track, deckBPlaying = true) }
        audio.setMixMode(true, _state.value.crossfader)
        audio.playDeckB(src, isLocalUri = track.source == "local" && !dl, isFilePath = dl)
        showToast("Deck B loaded: ${track.title}")
    }

    fun toggleDeckB() {
        if (audio.isDeckBPlaying()) {
            audio.pauseDeckB()
        } else if (_state.value.deckBTrack != null) {
            audio.setMixMode(true, _state.value.crossfader)
            audio.resumeDeckB()
        } else {
            val fallback = _state.value.audiusTrending.getOrNull(1)
            if (fallback != null) loadDeckB(fallback)
        }
    }

    fun setCrossfader(v: Float) {
        val clamped = v.coerceIn(0f, 1f)
        audio.setMixMode(true, clamped)
        _state.update { it.copy(crossfader = clamped) }
    }

    fun triggerAutoMixFade() {
        autoMixJob?.cancel()
        val target = if (_state.value.crossfader < 0.5f) 1f else 0f
        if (target == 1f && !audio.isDeckBPlaying() && _state.value.deckBTrack != null) {
            audio.resumeDeckB()
        }
        if (target == 0f && !audio.isMainPlaying() && _state.value.deckATrack != null) {
            audio.resumeMain()
        }
        autoMixJob = viewModelScope.launch {
            _state.update { it.copy(autoMixRunning = true) }
            val start = _state.value.crossfader
            val steps = 30
            for (i in 1..steps) {
                val f = start + (target - start) * (i.toFloat() / steps)
                setCrossfader(f)
                delay(120L)
            }
            _state.update { it.copy(autoMixRunning = false) }
            showToast(if (target == 1f) "Auto-Mix → Deck B 🎛" else "Auto-Mix → Deck A 🎛")
        }
    }

    // ---- Likes & Playlists ----
    fun toggleLike(track: Track) {
        allKnownTracks[track.id] = track
        val current = _state.value.likedTracks
        val exists = current.any { it.id == track.id }
        val next = if (exists) current.filterNot { it.id == track.id } else listOf(track) + current
        saveTracksList("liked_tracks_json", next)
        _state.update { it.copy(likedTracks = next) }
        showToast(if (exists) "Removed from Liked" else "♥ Added to Liked Songs")
        _state.value.session?.let { s ->
            viewModelScope.launch {
                if (exists) firebaseRepo.removeLikedTrack(s, track.id)
                else firebaseRepo.saveLikedTrack(s, track)
            }
        }
    }

    fun createPlaylist(name: String, desc: String) {
        if (name.isBlank()) return
        val p = Playlist(
            id = "pl_${UUID.randomUUID().toString().take(8)}",
            name = name.trim(),
            description = desc.trim(),
            colorHex = "#FF2E63"
        )
        val next = listOf(p) + _state.value.playlists
        savePlaylists(next)
        _state.update { it.copy(playlists = next) }
        showToast("Playlist created: ${p.name}")
        _state.value.session?.let { s ->
            viewModelScope.launch { firebaseRepo.savePlaylist(s, p) }
        }
    }

    fun addTrackToPlaylist(playlistId: String, track: Track) {
        allKnownTracks[track.id] = track
        val next = _state.value.playlists.map { p ->
            if (p.id == playlistId && !p.trackIds.contains(track.id)) p.copy(trackIds = p.trackIds + track.id)
            else p
        }
        savePlaylists(next)
        _state.update { it.copy(playlists = next) }
        showToast("Added to playlist")
        val updated = next.firstOrNull { it.id == playlistId }
        val s = _state.value.session
        if (s != null && updated != null) {
            viewModelScope.launch { firebaseRepo.savePlaylist(s, updated) }
        }
    }

    fun deletePlaylist(playlistId: String) {
        val next = _state.value.playlists.filterNot { it.id == playlistId }
        savePlaylists(next)
        _state.update { it.copy(playlists = next) }
        _state.value.session?.let { s ->
            viewModelScope.launch { firebaseRepo.deletePlaylist(s, playlistId) }
        }
    }

    fun tracksForIds(ids: List<String>): List<Track> = ids.mapNotNull { allKnownTracks[it] }

    // ---- Offline Downloads & Local Audio Import ----
    fun downloadTrack(track: Track) {
        if (!track.downloadable) {
            showToast("30s preview tracks download කරන්න බැහැ — Full Audius track එකක් තෝරන්න!")
            return
        }
        if (downloader.isDownloaded(track.id)) {
            showToast("Already saved offline ✓")
            return
        }
        allKnownTracks[track.id] = track
        _state.update { it.copy(downloadProgress = it.downloadProgress + (track.id to 0.05f)) }
        viewModelScope.launch {
            downloader.downloadTrack(track) { pct ->
                _state.update { it.copy(downloadProgress = it.downloadProgress + (track.id to pct)) }
            }.onSuccess {
                _state.update {
                    it.copy(
                        downloadedIds = it.downloadedIds + track.id,
                        downloadProgress = it.downloadProgress - track.id,
                        storageUsedMb = downloader.totalSizeMb()
                    )
                }
                showToast("⬇ Downloaded offline: ${track.title}")
            }.onFailure { err ->
                _state.update { it.copy(downloadProgress = it.downloadProgress - track.id) }
                showToast("✕ Download failed: ${err.message}")
            }
        }
    }

    fun deleteDownload(trackId: String) {
        downloader.deleteDownload(trackId)
        _state.update {
            it.copy(
                downloadedIds = it.downloadedIds - trackId,
                storageUsedMb = downloader.totalSizeMb()
            )
        }
        showToast("Removed offline copy")
    }

    fun importLocalAudio(uri: Uri) {
        val app = getApplication<Application>()
        var fileName = "My Local Song"
        app.contentResolver.query(uri, null, null, null, null)?.use { cursor ->
            val nameIdx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
            if (cursor.moveToFirst() && nameIdx >= 0) {
                fileName = cursor.getString(nameIdx)?.substringBeforeLast(".") ?: fileName
            }
        }
        val t = Track(
            id = "local_${UUID.randomUUID().toString().take(8)}",
            title = fileName,
            artist = "Local Device Audio",
            album = "My Phone",
            genre = "Local",
            source = "local",
            streamUrl = uri.toString(),
            downloadable = false,
            isPreview = false,
            accentHex = "#06B6D4"
        )
        allKnownTracks[t.id] = t
        val next = listOf(t) + _state.value.localTracks
        saveTracksList("local_tracks_json", next)
        _state.update { it.copy(localTracks = next) }
        playTrack(t, next)
        showToast("Imported: ${t.title}")
    }

    // ---- Custom Spotify-compatible API Slot (Local-Only) ----
    fun saveCustomApiConfig(baseUrl: String, apiKey: String) {
        prefs.edit()
            .putString("custom_api_base", baseUrl.trim())
            .putString("custom_api_key", apiKey.trim())
            .apply()
        _state.update { it.copy(customApiBaseUrl = baseUrl.trim(), customApiKey = apiKey.trim(), customApiStatus = "Saved locally on device (never uploaded to GitHub).") }
    }

    fun testCustomApi(baseUrl: String, apiKey: String) {
        viewModelScope.launch {
            _state.update { it.copy(customApiStatus = "Testing...") }
            musicRepo.testCustomApi(baseUrl, apiKey)
                .onSuccess { msg -> _state.update { it.copy(customApiStatus = "✓ $msg") } }
                .onFailure { err -> _state.update { it.copy(customApiStatus = "✕ ${err.message}") } }
        }
    }

    // ---- In-App GitHub Auto-Updater ----
    fun checkForAppUpdate(silent: Boolean = false) {
        if (_state.value.checkingUpdate) return
        _state.update { it.copy(checkingUpdate = true) }
        viewModelScope.launch {
            updater.checkForUpdate()
                .onSuccess { info ->
                    _state.update {
                        it.copy(
                            checkingUpdate = false,
                            updateInfo = info,
                            showUpdateDialog = info != null
                        )
                    }
                    if (!silent) {
                        if (info == null) showToast("Mishraa v${BuildConfig.VERSION_NAME} is up to date! ✓")
                        else showToast("🚀 Update v${info.versionName} available!")
                    }
                }
                .onFailure {
                    _state.update { it.copy(checkingUpdate = false) }
                    if (!silent) showToast("Could not check GitHub updates right now.")
                }
        }
    }

    fun dismissUpdateDialog() {
        _state.update { it.copy(showUpdateDialog = false) }
    }

    fun downloadAndInstallUpdate() {
        val info = _state.value.updateInfo ?: return
        if (_state.value.updatingApk) return
        _state.update { it.copy(updatingApk = true, updateProgress = 0f, updateProgressLabel = "Starting download...") }
        viewModelScope.launch {
            updater.downloadApk(info.apkUrl) { pct, dlMb, totalMb ->
                val lbl = if (totalMb > 0f) {
                    String.format("%.1f / %.1f MB (%.0f%%)", dlMb, totalMb, pct * 100f)
                } else {
                    String.format("%.1f MB downloaded...", dlMb)
                }
                _state.update { it.copy(updateProgress = pct, updateProgressLabel = lbl) }
            }.onSuccess { file ->
                _state.update {
                    it.copy(
                        updatingApk = false,
                        updateProgress = 1f,
                        updateProgressLabel = "Ready to install!",
                        downloadedApkFile = file
                    )
                }
                val launched = updater.installApk(file)
                if (!launched) {
                    showToast("Allow \"Install unknown apps\" for Mishraa, then tap Install again.")
                }
            }.onFailure { err ->
                _state.update { it.copy(updatingApk = false, updateProgressLabel = "✕ ${err.message}") }
                showToast("Update download failed: ${err.message}")
            }
        }
    }

    fun retryInstallDownloadedApk() {
        val file = _state.value.downloadedApkFile ?: return
        val launched = updater.installApk(file)
        if (!launched) showToast("Please enable \"Install unknown apps\" first.")
    }

    override fun onCleared() {
        audio.releaseAll()
        super.onCleared()
    }
}
