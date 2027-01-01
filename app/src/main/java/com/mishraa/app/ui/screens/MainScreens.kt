package com.mishraa.app.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.AudioFile
import androidx.compose.material.icons.rounded.Bedtime
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.DownloadDone
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.Logout
import androidx.compose.material.icons.rounded.Lyrics
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.QueueMusic
import android.content.Intent
import android.net.Uri
import androidx.compose.material.icons.rounded.OpenInNew
import androidx.compose.ui.platform.LocalContext
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Repeat
import androidx.compose.material.icons.rounded.RepeatOne
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Shuffle
import androidx.compose.material.icons.rounded.SkipNext
import androidx.compose.material.icons.rounded.SkipPrevious
import androidx.compose.material.icons.rounded.Speed
import androidx.compose.material.icons.rounded.SystemUpdate
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import com.mishraa.app.BuildConfig
import com.mishraa.app.model.AppThemeId
import com.mishraa.app.model.EQ_PRESETS
import com.mishraa.app.model.Playlist
import com.mishraa.app.model.RepeatMode
import com.mishraa.app.model.Track
import com.mishraa.app.ui.MishraaUiState
import com.mishraa.app.ui.components.MishraaArtwork
import com.mishraa.app.ui.components.YouTubeEmbedPlayer
import com.mishraa.app.ui.components.TrackRow
import com.mishraa.app.ui.components.formatTime
import com.mishraa.app.ui.components.parseHexColor
import com.mishraa.app.ui.theme.LocalAccent
import com.mishraa.app.ui.theme.MishraaColors

@Composable
private fun SectionHeader(title: String, subtitle: String? = null, trailing: (@Composable () -> Unit)? = null) {
    Row(
        modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 6.dp),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically
    ) {
        Column(modifier = Modifier.weight(1f)) {
            Text(title, color = Color.White, fontSize = 19.sp, fontWeight = FontWeight.Bold)
            if (!subtitle.isNullOrBlank()) {
                Text(subtitle, color = MishraaColors.TextSecondary, fontSize = 11.sp)
            }
        }
        trailing?.invoke()
    }
}

@Composable
fun HomeScreen(
    state: MishraaUiState,
    onRefresh: (String) -> Unit,
    onPlay: (Track, List<Track>) -> Unit,
    onLike: (Track) -> Unit,
    onDownload: (Track) -> Unit,
    onAddPlaylist: (Track) -> Unit,
    onOpenUpdate: () -> Unit,
    onImportLocal: () -> Unit
) {
    val accent = LocalAccent.current
    val genres = listOf("All", "Electronic", "Hip-Hop/Rap", "Pop", "R&B/Soul", "Ambient", "Rock")
    val likedIds = remember(state.likedTracks) { state.likedTracks.map { it.id }.toSet() }

    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(top = 14.dp, bottom = 156.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        item {
            Row(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column {
                    Text(
                        "Mishraa",
                        color = Color.White,
                        fontSize = 26.sp,
                        fontWeight = FontWeight.ExtraBold
                    )
                    Text(
                        if (state.session != null) "Hi ${state.session.displayName} • Auto-Synced ☁"
                        else "Global & LK Live Releases",
                        color = MishraaColors.TextSecondary,
                        fontSize = 12.sp
                    )
                }
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    IconButton(onClick = onImportLocal) {
                        Icon(Icons.Rounded.AudioFile, contentDescription = "Import MP3", tint = Color.White)
                    }
                    IconButton(onClick = { onRefresh(state.selectedGenre) }) {
                        if (state.loadingHome) {
                            CircularProgressIndicator(color = accent.primary, strokeWidth = 2.dp, modifier = Modifier.size(20.dp))
                        } else {
                            Icon(Icons.Rounded.Refresh, contentDescription = "Refresh", tint = Color.White)
                        }
                    }
                }
            }
        }

        // Update Banner if newer GitHub Release exists!
        if (state.updateInfo != null) {
            item {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp)
                        .clip(RoundedCornerShape(16.dp))
                        .background(accent.gradient)
                        .clickable { onOpenUpdate() }
                        .padding(14.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.weight(1f)) {
                        Icon(Icons.Rounded.SystemUpdate, contentDescription = null, tint = Color.White)
                        Column {
                            Text("Update v${state.updateInfo.versionName} Available!", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp)
                            Text("Tap to download & install inside Mishraa", color = Color.White.copy(alpha = 0.85f), fontSize = 11.sp)
                        }
                    }
                    Text("UPDATE", color = Color.White, fontWeight = FontWeight.ExtraBold, fontSize = 11.sp)
                }
            }
        }

        // Genre Chips
        item {
            val ytmGenres = listOf("All", "Sinhala", "Hindi", "Tamil", "English", "Rap/EDM", "Acoustic")
            Row(
                modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(horizontal = 16.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                ytmGenres.forEach { g ->
                    val sel = g == state.selectedGenre
                    FilterChip(
                        selected = sel,
                        onClick = { onRefresh(g) },
                        label = { Text(g, fontSize = 12.sp) },
                        colors = FilterChipDefaults.filterChipColors(
                            selectedContainerColor = accent.primary,
                            selectedLabelColor = Color.White,
                            containerColor = MishraaColors.BgElevated,
                            labelColor = MishraaColors.TextSecondary
                        )
                    )
                }
            }
        }

        // YouTube Music Full Songs (no API key — powered by InnerTube WEB_REMIX + official embed player)
        if (state.ytMusicDiscover.isNotEmpty()) {
            item {
                SectionHeader(
                    "▶ YouTube Music • Full Songs",
                    "Live ${state.selectedGenre} hits — plays full inside Mishraa (zero API key!)"
                )
            }
            items(state.ytMusicDiscover.take(8), key = { it.id }) { t ->
                Box(modifier = Modifier.padding(horizontal = 8.dp)) {
                    TrackRow(
                        track = t,
                        isCurrent = state.currentTrack?.id == t.id,
                        isPlaying = state.isPlaying && state.currentTrack?.id == t.id,
                        isLiked = likedIds.contains(t.id),
                        isDownloaded = false,
                        downloadProgress = null,
                        onPlay = { onPlay(t, state.ytMusicDiscover) },
                        onLike = { onLike(t) },
                        onDownload = {},
                        onAddPlaylist = { onAddPlaylist(t) }
                    )
                }
            }
        }

        // Sri Lanka Top Charts (horizontal cards)
        if (state.sriLankaTop.isNotEmpty()) {
            item {
                SectionHeader("🇱🇰 Sri Lanka Top Hits", "Auto-updated live from global charts (30s preview)")
                LazyRow(
                    contentPadding = PaddingValues(horizontal = 16.dp),
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    items(state.sriLankaTop, key = { it.id }) { t ->
                        Column(
                            modifier = Modifier.width(136.dp).clickable { onPlay(t, state.sriLankaTop) },
                            verticalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            MishraaArtwork(track = t, size = 136.dp, cornerRadius = 18.dp)
                            Text(t.title, color = Color.White, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            Text(t.artist, color = MishraaColors.TextSecondary, fontSize = 11.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        }
                    }
                }
            }
        }

        // Global Top Hits
        if (state.globalTop.isNotEmpty()) {
            item {
                SectionHeader("🌍 Global New Releases", "Live worldwide trending songs")
                LazyRow(
                    contentPadding = PaddingValues(horizontal = 16.dp),
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    items(state.globalTop, key = { it.id }) { t ->
                        Column(
                            modifier = Modifier.width(136.dp).clickable { onPlay(t, state.globalTop) },
                            verticalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            MishraaArtwork(track = t, size = 136.dp, cornerRadius = 18.dp)
                            Text(t.title, color = Color.White, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            Text(t.artist, color = MishraaColors.TextSecondary, fontSize = 11.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        }
                    }
                }
            }
        }

        // Full-length Streamable & Downloadable Tracks (Audius)
        item {
            SectionHeader(
                "🔥 Full Songs • Stream & Download",
                "Free legal full-length tracks — zero API key needed!"
            )
        }
        items(state.audiusTrending, key = { it.id }) { t ->
            Box(modifier = Modifier.padding(horizontal = 8.dp)) {
                TrackRow(
                    track = t,
                    isCurrent = state.currentTrack?.id == t.id,
                    isPlaying = state.isPlaying && state.currentTrack?.id == t.id,
                    isLiked = likedIds.contains(t.id),
                    isDownloaded = state.downloadedIds.contains(t.id),
                    downloadProgress = state.downloadProgress[t.id],
                    onPlay = { onPlay(t, state.audiusTrending) },
                    onLike = { onLike(t) },
                    onDownload = { onDownload(t) },
                    onAddPlaylist = { onAddPlaylist(t) }
                )
            }
        }

        if (state.audiusTrending.isEmpty() && state.sriLankaTop.isEmpty() && !state.loadingHome) {
            item {
                Column(
                    modifier = Modifier.fillMaxWidth().padding(32.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Text("No internet connection or charts unavailable.", color = MishraaColors.TextSecondary)
                    Button(onClick = { onRefresh(state.selectedGenre) }, colors = ButtonDefaults.buttonColors(containerColor = accent.primary)) {
                        Text("Retry", color = Color.White)
                    }
                }
            }
        }
    }
}

@Composable
fun SearchScreen(
    state: MishraaUiState,
    onQueryChange: (String) -> Unit,
    onSearch: (String) -> Unit,
    onPlay: (Track, List<Track>) -> Unit,
    onLike: (Track) -> Unit,
    onDownload: (Track) -> Unit,
    onAddPlaylist: (Track) -> Unit
) {
    val accent = LocalAccent.current
    val likedIds = remember(state.likedTracks) { state.likedTracks.map { it.id }.toSet() }
    val quickMoods = listOf(
        "Sinhala" to Color(0xFFFF2E63),
        "Arijit Singh" to Color(0xFF9333EA),
        "Tamil Hits" to Color(0xFFF59E0B),
        "Lo-Fi Chill" to Color(0xFF06B6D4),
        "Workout Mix" to Color(0xFF1DB954),
        "Acoustic" to Color(0xFF3B82F6)
    )

    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(top = 16.dp, bottom = 156.dp, start = 16.dp, end = 16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        item {
            Text("Search", color = Color.White, fontSize = 26.sp, fontWeight = FontWeight.ExtraBold)
            Spacer(Modifier.height(10.dp))
            OutlinedTextField(
                value = state.searchQuery,
                onValueChange = onQueryChange,
                placeholder = { Text("Sinhala, Hindi, English, artists...", color = MishraaColors.TextMuted) },
                leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = null, tint = accent.primary) },
                trailingIcon = {
                    if (state.searching) {
                        CircularProgressIndicator(color = accent.primary, strokeWidth = 2.dp, modifier = Modifier.size(18.dp))
                    } else if (state.searchQuery.isNotBlank()) {
                        IconButton(onClick = { onSearch(state.searchQuery) }) {
                            Icon(Icons.Rounded.PlayArrow, contentDescription = "Go", tint = Color.White)
                        }
                    }
                },
                singleLine = true,
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
                keyboardActions = KeyboardActions(onSearch = { onSearch(state.searchQuery) }),
                shape = RoundedCornerShape(16.dp),
                colors = OutlinedTextFieldDefaults.colors(
                    focusedBorderColor = accent.primary,
                    unfocusedBorderColor = MishraaColors.Border,
                    focusedContainerColor = MishraaColors.BgElevated,
                    unfocusedContainerColor = MishraaColors.BgElevated,
                    focusedTextColor = Color.White,
                    unfocusedTextColor = Color.White
                ),
                modifier = Modifier.fillMaxWidth()
            )
        }

        if (state.searchResults.isEmpty() && !state.searching) {
            item {
                Text("Explore Quick Genres", color = Color.White, fontSize = 16.sp, fontWeight = FontWeight.Bold)
                Spacer(Modifier.height(8.dp))
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    quickMoods.chunked(2).forEach { pair ->
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            pair.forEach { (label, col) ->
                                Box(
                                    modifier = Modifier
                                        .weight(1f)
                                        .height(82.dp)
                                        .clip(RoundedCornerShape(16.dp))
                                        .background(Brush.linearGradient(listOf(col, col.copy(alpha = 0.55f))))
                                        .clickable { onSearch(label) }
                                        .padding(14.dp),
                                    contentAlignment = Alignment.BottomStart
                                ) {
                                    Text(label, color = Color.White, fontWeight = FontWeight.ExtraBold, fontSize = 15.sp)
                                }
                            }
                        }
                    }
                }
            }
        } else {
            item {
                Text("${state.searchResults.size} results (Audius Full + Global)", color = MishraaColors.TextSecondary, fontSize = 12.sp)
            }
            items(state.searchResults, key = { it.id }) { t ->
                TrackRow(
                    track = t,
                    isCurrent = state.currentTrack?.id == t.id,
                    isPlaying = state.isPlaying && state.currentTrack?.id == t.id,
                    isLiked = likedIds.contains(t.id),
                    isDownloaded = state.downloadedIds.contains(t.id),
                    downloadProgress = state.downloadProgress[t.id],
                    onPlay = { onPlay(t, state.searchResults) },
                    onLike = { onLike(t) },
                    onDownload = { onDownload(t) },
                    onAddPlaylist = { onAddPlaylist(t) }
                )
            }
        }
    }
}

@Composable
fun MixLabScreen(
    state: MishraaUiState,
    onToggleMain: () -> Unit,
    onToggleDeckB: () -> Unit,
    onCrossfade: (Float) -> Unit,
    onAutoMix: () -> Unit,
    onLoadDeckA: (Track) -> Unit,
    onLoadDeckB: (Track) -> Unit,
    onSelectEqPreset: (String, List<Int>) -> Unit,
    onChangeEqBand: (Int, Int) -> Unit,
    onSpeedChange: (Float) -> Unit
) {
    val accent = LocalAccent.current
    val pool = remember(state.audiusTrending, state.localTracks, state.likedTracks) {
        (state.localTracks + state.likedTracks + state.audiusTrending).distinctBy { it.id }.take(16)
    }
    val bandLabels = listOf("60Hz", "230Hz", "910Hz", "3.6kHz", "14kHz")

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(start = 16.dp, end = 16.dp, top = 16.dp, bottom = 156.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        Column {
            Text("🎛 Mix Lab", color = Color.White, fontSize = 26.sp, fontWeight = FontWeight.ExtraBold)
            Text("Dual-Deck DJ Crossfader • Auto-Mix • 5-Band EQ", color = MishraaColors.TextSecondary, fontSize = 12.sp)
        }

        // Deck A & Deck B Cards
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            listOf(
                Triple("DECK A", state.deckATrack, state.isPlaying to onToggleMain),
                Triple("DECK B", state.deckBTrack, state.deckBPlaying to onToggleDeckB)
            ).forEach { (label, track, ctrl) ->
                Column(
                    modifier = Modifier
                        .weight(1f)
                        .clip(RoundedCornerShape(18.dp))
                        .background(MishraaColors.BgElevated)
                        .border(1.dp, if (ctrl.first) accent.primary else MishraaColors.Border, RoundedCornerShape(18.dp))
                        .padding(12.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Text(label, color = if (ctrl.first) accent.primary else MishraaColors.TextSecondary, fontSize = 11.sp, fontWeight = FontWeight.ExtraBold)
                    MishraaArtwork(track = track, size = 76.dp, cornerRadius = 14.dp)
                    Text(track?.title ?: "Empty", color = Color.White, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Button(
                        onClick = ctrl.second,
                        colors = ButtonDefaults.buttonColors(containerColor = if (ctrl.first) accent.primary else Color.White.copy(alpha = 0.14f)),
                        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 4.dp),
                        shape = RoundedCornerShape(99.dp)
                    ) {
                        Icon(if (ctrl.first) Icons.Rounded.Pause else Icons.Rounded.PlayArrow, contentDescription = null, tint = Color.White, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(4.dp))
                        Text(if (ctrl.first) "Pause" else "Play", color = Color.White, fontSize = 12.sp)
                    }
                }
            }
        }

        // Crossfader & Auto-Mix
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(18.dp))
                .background(MishraaColors.BgSurface)
                .border(1.dp, MishraaColors.Border, RoundedCornerShape(18.dp))
                .padding(14.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text("Deck A (${((1f - state.crossfader) * 100).toInt()}%)", color = Color.White, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                Text("CROSSFADER", color = accent.primary, fontSize = 11.sp, fontWeight = FontWeight.ExtraBold)
                Text("Deck B (${(state.crossfader * 100).toInt()}%)", color = Color.White, fontSize = 12.sp, fontWeight = FontWeight.Bold)
            }
            Slider(
                value = state.crossfader,
                onValueChange = onCrossfade,
                colors = SliderDefaults.colors(thumbColor = Color.White, activeTrackColor = accent.primary)
            )
            Button(
                onClick = onAutoMix,
                enabled = !state.autoMixRunning,
                colors = ButtonDefaults.buttonColors(containerColor = accent.primary),
                shape = RoundedCornerShape(12.dp),
                modifier = Modifier.fillMaxWidth()
            ) {
                Icon(Icons.Rounded.GraphicEq, contentDescription = null, tint = Color.White)
                Spacer(Modifier.width(8.dp))
                Text(if (state.autoMixRunning) "Auto-Mixing..." else "✨ Auto-Fade Mix Transition", color = Color.White, fontWeight = FontWeight.Bold)
            }
        }

        // Speed + 5-Band EQ
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(18.dp))
                .background(MishraaColors.BgSurface)
                .border(1.dp, MishraaColors.Border, RoundedCornerShape(18.dp))
                .padding(14.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                Text("5-Band Equalizer", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp)
                Text(state.eqPresetName, color = accent.primary, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
            }
            Row(modifier = Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                EQ_PRESETS.forEach { preset ->
                    FilterChip(
                        selected = state.eqPresetName == preset.name,
                        onClick = { onSelectEqPreset(preset.name, preset.bands) },
                        label = { Text(preset.name, fontSize = 11.sp) },
                        colors = FilterChipDefaults.filterChipColors(selectedContainerColor = accent.primary, selectedLabelColor = Color.White)
                    )
                }
            }
            state.eqBands.forEachIndexed { idx, value ->
                Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
                    Text(bandLabels.getOrElse(idx) { "" }, color = MishraaColors.TextSecondary, fontSize = 11.sp, modifier = Modifier.width(50.dp))
                    Slider(
                        value = value.toFloat(),
                        onValueChange = { onChangeEqBand(idx, it.toInt()) },
                        valueRange = -100f..100f,
                        colors = SliderDefaults.colors(thumbColor = accent.primary, activeTrackColor = accent.primary),
                        modifier = Modifier.weight(1f)
                    )
                    Text("${value}%", color = Color.White, fontSize = 10.sp, modifier = Modifier.width(36.dp))
                }
            }
            Spacer(Modifier.height(4.dp))
            Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
                Icon(Icons.Rounded.Speed, contentDescription = null, tint = accent.primary, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(6.dp))
                Text("Speed", color = Color.White, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                Slider(
                    value = state.speed,
                    onValueChange = onSpeedChange,
                    valueRange = 0.75f..1.5f,
                    colors = SliderDefaults.colors(thumbColor = Color.White, activeTrackColor = accent.secondary),
                    modifier = Modifier.weight(1f).padding(horizontal = 8.dp)
                )
                Text(String.format("%.2fx", state.speed), color = accent.primary, fontSize = 12.sp, fontWeight = FontWeight.Bold)
            }
        }

        // Load Track Picker
        Text("Load Songs into Deck A / B", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 15.sp)
        pool.forEach { t ->
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(12.dp))
                    .background(MishraaColors.BgElevated)
                    .padding(horizontal = 10.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                MishraaArtwork(track = t, size = 40.dp, cornerRadius = 8.dp)
                Spacer(Modifier.width(10.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(t.title, color = Color.White, fontSize = 13.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text(t.artist, color = MishraaColors.TextSecondary, fontSize = 11.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
                TextButton(onClick = { onLoadDeckA(t) }) { Text("Deck A", color = accent.primary, fontWeight = FontWeight.Bold, fontSize = 12.sp) }
                TextButton(onClick = { onLoadDeckB(t) }) { Text("Deck B", color = accent.secondary, fontWeight = FontWeight.Bold, fontSize = 12.sp) }
            }
        }
    }
}

@Composable
fun LibraryScreen(
    state: MishraaUiState,
    onPlay: (Track, List<Track>) -> Unit,
    onLike: (Track) -> Unit,
    onDownload: (Track) -> Unit,
    onDeleteDownload: (String) -> Unit,
    onAddPlaylist: (Track) -> Unit,
    onCreatePlaylist: () -> Unit,
    onDeletePlaylist: (String) -> Unit,
    onImportLocal: () -> Unit,
    tracksForIds: (List<String>) -> List<Track>
) {
    val accent = LocalAccent.current
    var section by remember { mutableStateOf("liked") }
    val likedIds = remember(state.likedTracks) { state.likedTracks.map { it.id }.toSet() }
    val downloadedTracks = remember(state.downloadedIds, state.audiusTrending, state.likedTracks, state.searchResults) {
        (state.audiusTrending + state.likedTracks + state.searchResults).distinctBy { it.id }.filter { state.downloadedIds.contains(it.id) }
    }

    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(top = 16.dp, bottom = 156.dp, start = 16.dp, end = 16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        item {
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                Text("Your Library", color = Color.White, fontSize = 26.sp, fontWeight = FontWeight.ExtraBold)
                Row {
                    IconButton(onClick = onImportLocal) {
                        Icon(Icons.Rounded.AudioFile, contentDescription = "Import Local MP3", tint = accent.primary)
                    }
                    IconButton(onClick = onCreatePlaylist) {
                        Icon(Icons.Rounded.Add, contentDescription = "New Playlist", tint = Color.White)
                    }
                }
            }
            Row(modifier = Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                listOf(
                    "liked" to "Liked (${state.likedTracks.size})",
                    "downloads" to "Offline (${downloadedTracks.size})",
                    "playlists" to "Playlists (${state.playlists.size})",
                    "local" to "My Phone (${state.localTracks.size})"
                ).forEach { (k, label) ->
                    FilterChip(
                        selected = section == k,
                        onClick = { section = k },
                        label = { Text(label, fontSize = 12.sp) },
                        colors = FilterChipDefaults.filterChipColors(selectedContainerColor = accent.primary, selectedLabelColor = Color.White)
                    )
                }
            }
        }

        when (section) {
            "liked" -> {
                if (state.likedTracks.isEmpty()) {
                    item { Text("Tap ♥ on any song to save it here (syncs with Firebase!).", color = MishraaColors.TextSecondary, fontSize = 13.sp) }
                }
                items(state.likedTracks, key = { it.id }) { t ->
                    TrackRow(t, state.currentTrack?.id == t.id, state.isPlaying && state.currentTrack?.id == t.id, true, state.downloadedIds.contains(t.id), state.downloadProgress[t.id], { onPlay(t, state.likedTracks) }, { onLike(t) }, { onDownload(t) }, { onAddPlaylist(t) })
                }
            }
            "downloads" -> {
                item {
                    Text(String.format("Offline Vault Storage: %.1f MB", state.storageUsedMb), color = MishraaColors.TextSecondary, fontSize = 12.sp)
                }
                if (downloadedTracks.isEmpty()) {
                    item { Text("Tap ⬇ on any FULL Audius track to listen offline without internet!", color = MishraaColors.TextSecondary, fontSize = 13.sp) }
                }
                items(downloadedTracks, key = { it.id }) { t ->
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Box(modifier = Modifier.weight(1f)) {
                            TrackRow(t, state.currentTrack?.id == t.id, state.isPlaying && state.currentTrack?.id == t.id, likedIds.contains(t.id), true, null, { onPlay(t, downloadedTracks) }, { onLike(t) }, {}, { onAddPlaylist(t) })
                        }
                        IconButton(onClick = { onDeleteDownload(t.id) }) {
                            Icon(Icons.Rounded.Delete, contentDescription = "Delete", tint = MishraaColors.Danger, modifier = Modifier.size(18.dp))
                        }
                    }
                }
            }
            "playlists" -> {
                if (state.playlists.isEmpty()) {
                    item {
                        Button(onClick = onCreatePlaylist, colors = ButtonDefaults.buttonColors(containerColor = accent.primary)) {
                            Icon(Icons.Rounded.Add, contentDescription = null, tint = Color.White)
                            Spacer(Modifier.width(6.dp))
                            Text("Create First Playlist", color = Color.White)
                        }
                    }
                }
                items(state.playlists, key = { it.id }) { p ->
                    val plTracks = tracksForIds(p.trackIds)
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(16.dp))
                            .background(MishraaColors.BgElevated)
                            .clickable { if (plTracks.isNotEmpty()) onPlay(plTracks.first(), plTracks) }
                            .padding(12.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Box(
                            modifier = Modifier.size(52.dp).clip(RoundedCornerShape(12.dp)).background(parseHexColor(p.colorHex)),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(Icons.Rounded.QueueMusic, contentDescription = null, tint = Color.White)
                        }
                        Spacer(Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(p.name, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 15.sp)
                            Text("${p.trackIds.size} songs • ${p.description.ifBlank { "Custom Playlist" }}", color = MishraaColors.TextSecondary, fontSize = 12.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        }
                        IconButton(onClick = { onDeletePlaylist(p.id) }) {
                            Icon(Icons.Rounded.Delete, contentDescription = "Delete", tint = MishraaColors.TextSecondary)
                        }
                    }
                }
            }
            "local" -> {
                item {
                    OutlinedButton(onClick = onImportLocal, modifier = Modifier.fillMaxWidth()) {
                        Icon(Icons.Rounded.AudioFile, contentDescription = null, tint = accent.primary)
                        Spacer(Modifier.width(8.dp))
                        Text("Import MP3 / Audio from Phone", color = Color.White)
                    }
                }
                items(state.localTracks, key = { it.id }) { t ->
                    TrackRow(t, state.currentTrack?.id == t.id, state.isPlaying && state.currentTrack?.id == t.id, likedIds.contains(t.id), false, null, { onPlay(t, state.localTracks) }, { onLike(t) }, {}, { onAddPlaylist(t) })
                }
            }
        }
    }
}

@Composable
fun ProfileScreen(
    state: MishraaUiState,
    onSelectTheme: (AppThemeId) -> Unit,
    onCheckUpdate: () -> Unit,
    onOpenLogin: () -> Unit,
    onSignOut: () -> Unit,
    onSaveCustomApi: (String, String) -> Unit,
    onTestCustomApi: (String, String) -> Unit
) {
    val accent = LocalAccent.current
    var apiBase by remember(state.customApiBaseUrl) { mutableStateOf(state.customApiBaseUrl) }
    var apiKey by remember(state.customApiKey) { mutableStateOf(state.customApiKey) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(start = 16.dp, end = 16.dp, top = 16.dp, bottom = 156.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        Text("Profile & Settings", color = Color.White, fontSize = 26.sp, fontWeight = FontWeight.ExtraBold)

        // Account Card
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(20.dp))
                .background(MishraaColors.BgElevated)
                .border(1.dp, MishraaColors.Border, RoundedCornerShape(20.dp))
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Box(
                    modifier = Modifier.size(52.dp).clip(CircleShape).background(accent.gradient),
                    contentAlignment = Alignment.Center
                ) {
                    Text(
                        (state.session?.displayName?.firstOrNull() ?: 'M').uppercaseChar().toString(),
                        color = Color.White,
                        fontWeight = FontWeight.ExtraBold,
                        fontSize = 22.sp
                    )
                }
                Column(modifier = Modifier.weight(1f)) {
                    Text(state.session?.displayName ?: "Guest Listener", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 16.sp)
                    Text(state.session?.email ?: "Sign in to sync with Firebase", color = MishraaColors.TextSecondary, fontSize = 12.sp)
                }
            }
            if (state.session != null) {
                OutlinedButton(onClick = onSignOut, modifier = Modifier.fillMaxWidth()) {
                    Icon(Icons.Rounded.Logout, contentDescription = null, tint = MishraaColors.Danger)
                    Spacer(Modifier.width(6.dp))
                    Text("Sign Out", color = Color.White)
                }
            } else {
                Button(onClick = onOpenLogin, colors = ButtonDefaults.buttonColors(containerColor = accent.primary), modifier = Modifier.fillMaxWidth()) {
                    Text("Sign In / Register (Firebase)", color = Color.White, fontWeight = FontWeight.Bold)
                }
            }
        }

        // Theme Switcher
        Column(
            modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(MishraaColors.BgSurface).border(1.dp, MishraaColors.Border, RoundedCornerShape(20.dp)).padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Text("Theme Accent", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 15.sp)
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                AppThemeId.entries.forEach { t ->
                    val sel = t == state.themeId
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .height(50.dp)
                            .clip(RoundedCornerShape(14.dp))
                            .background(Brush.linearGradient(listOf(t.accent, t.accent2)))
                            .border(if (sel) 2.5.dp else 0.dp, if (sel) Color.White else Color.Transparent, RoundedCornerShape(14.dp))
                            .clickable { onSelectTheme(t) },
                        contentAlignment = Alignment.Center
                    ) {
                        Text(t.label.split(" ").first(), color = Color.White, fontSize = 10.sp, fontWeight = FontWeight.Bold)
                    }
                }
            }
        }

        // GitHub Auto-Updater Card
        Column(
            modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(MishraaColors.BgSurface).border(1.dp, MishraaColors.Border, RoundedCornerShape(20.dp)).padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            Text("🚀 App Updates (GitHub Auto-Updater)", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 15.sp)
            Text("Installed: v${BuildConfig.VERSION_NAME} (Build ${BuildConfig.VERSION_CODE}) • com.mishraa.app", color = MishraaColors.TextSecondary, fontSize = 12.sp)
            Text("Checks mmpoddas/Company Releases automatically. New APK downloads & installs inside the app!", color = MishraaColors.TextMuted, fontSize = 11.sp)
            Button(
                onClick = onCheckUpdate,
                enabled = !state.checkingUpdate,
                colors = ButtonDefaults.buttonColors(containerColor = accent.primary),
                modifier = Modifier.fillMaxWidth()
            ) {
                Icon(Icons.Rounded.SystemUpdate, contentDescription = null, tint = Color.White)
                Spacer(Modifier.width(8.dp))
                Text(if (state.checkingUpdate) "Checking GitHub..." else "Check for Updates Now", color = Color.White, fontWeight = FontWeight.Bold)
            }
        }

        // Custom Spotify / Trial API Slot (DEVICE-LOCAL ONLY, never committed to GitHub)
        Column(
            modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(MishraaColors.BgSurface).border(1.dp, MishraaColors.Border, RoundedCornerShape(20.dp)).padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            Text("🔑 Custom Spotify / Trial API Key", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 15.sp)
            Text(
                "Saved ONLY on your phone (never sent to GitHub or Firestore). Active fallback feeds: Audius Full Tracks + Apple/iTunes LK & Global Charts.",
                color = MishraaColors.TextSecondary,
                fontSize = 11.sp
            )
            OutlinedTextField(
                value = apiBase,
                onValueChange = { apiBase = it },
                label = { Text("API Base URL (https://...)") },
                singleLine = true,
                modifier = Modifier.fillMaxWidth(),
                shape = RoundedCornerShape(12.dp)
            )
            OutlinedTextField(
                value = apiKey,
                onValueChange = { apiKey = it },
                label = { Text("API Key (e.g. sapi_...)") },
                visualTransformation = PasswordVisualTransformation(),
                singleLine = true,
                modifier = Modifier.fillMaxWidth(),
                shape = RoundedCornerShape(12.dp)
            )
            if (state.customApiStatus.isNotBlank()) {
                Text(state.customApiStatus, color = if (state.customApiStatus.startsWith("✓")) MishraaColors.Success else MishraaColors.TextSecondary, fontSize = 11.sp)
            }
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedButton(onClick = { onTestCustomApi(apiBase, apiKey) }, modifier = Modifier.weight(1f)) {
                    Text("Test", color = Color.White)
                }
                Button(onClick = { onSaveCustomApi(apiBase, apiKey) }, colors = ButtonDefaults.buttonColors(containerColor = accent.primary), modifier = Modifier.weight(1f)) {
                    Text("Save Locally", color = Color.White)
                }
            }
        }
    }
}

@Composable
fun NowPlayingSheet(
    state: MishraaUiState,
    onClose: () -> Unit,
    onTogglePlay: () -> Unit,
    onSeek: (Int) -> Unit,
    onPrev: () -> Unit,
    onNext: () -> Unit,
    onShuffle: () -> Unit,
    onRepeat: () -> Unit,
    onLike: (Track) -> Unit,
    onDownload: (Track) -> Unit,
    onLoadLyrics: () -> Unit,
    onSetSleep: (Int) -> Unit,
    onSendToMix: () -> Unit
) {
    val t = state.currentTrack ?: return
    val accent = LocalAccent.current
    val liked = state.likedTracks.any { it.id == t.id }
    val downloaded = state.downloadedIds.contains(t.id)
    var modalTab by remember { mutableStateOf<String?>(null) }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(
                Brush.verticalGradient(
                    listOf(parseHexColor(t.accentHex).copy(alpha = 0.45f), MishraaColors.BgBase, MishraaColors.BgBase)
                )
            )
            .padding(horizontal = 22.dp, vertical = 18.dp)
    ) {
        Column(modifier = Modifier.fillMaxSize(), verticalArrangement = Arrangement.SpaceBetween) {
            // Header
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                IconButton(onClick = onClose) {
                    Icon(Icons.Rounded.KeyboardArrowDown, contentDescription = "Close", tint = Color.White, modifier = Modifier.size(30.dp))
                }
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Text("NOW PLAYING", color = MishraaColors.TextSecondary, fontSize = 10.sp, fontWeight = FontWeight.Bold, letterSpacing = 2.sp)
                    Text(
                        when {
                            downloaded -> "Offline Vault"
                            t.source == "ytmusic" -> "YouTube Music Full Song"
                            t.source == "audius" -> "Mishraa Full Stream"
                            t.source == "local" -> "Local Audio"
                            else -> "30s Live Preview"
                        },
                        color = Color.White,
                        fontSize = 12.sp,
                        fontWeight = FontWeight.SemiBold
                    )
                }
                IconButton(onClick = { onDownload(t) }, enabled = t.downloadable) {
                    Icon(
                        if (downloaded) Icons.Rounded.DownloadDone else Icons.Rounded.Download,
                        contentDescription = "Download",
                        tint = if (downloaded) MishraaColors.Success else if (t.downloadable) Color.White else MishraaColors.TextMuted
                    )
                }
            }

            // Official YouTube IFrame Player for ytmusic tracks, HD Artwork for all other tracks
            Box(modifier = Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                if (t.source == "ytmusic") {
                    YouTubeEmbedPlayer(videoId = t.streamUrl)
                } else {
                    MishraaArtwork(
                        track = t,
                        size = 285.dp,
                        cornerRadius = 28.dp,
                        modifier = Modifier.aspectRatio(1f)
                    )
                }
            }

            // Info + Controls
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(t.title, color = Color.White, fontSize = 21.sp, fontWeight = FontWeight.Bold, maxLines = 2, overflow = TextOverflow.Ellipsis)
                        Text(t.artist, color = MishraaColors.TextSecondary, fontSize = 14.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    }
                    IconButton(onClick = { onLike(t) }) {
                        Icon(
                            if (liked) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder,
                            contentDescription = "Like",
                            tint = if (liked) accent.primary else Color.White,
                            modifier = Modifier.size(28.dp)
                        )
                    }
                }

                if (t.source != "ytmusic") {
                    Column {
                        val dur = state.durationMs.coerceAtLeast(1000)
                        Slider(
                            value = state.positionMs.coerceIn(0, dur).toFloat(),
                            onValueChange = { onSeek(it.toInt()) },
                            valueRange = 0f..dur.toFloat(),
                            colors = SliderDefaults.colors(thumbColor = Color.White, activeTrackColor = accent.primary)
                        )
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            Text(formatTime(state.positionMs), color = MishraaColors.TextSecondary, fontSize = 11.sp)
                            Text(formatTime(dur), color = MishraaColors.TextSecondary, fontSize = 11.sp)
                        }
                    }
                } else {
                    Text(
                        "Use the YouTube player controls above to seek/pause. If a video blocks embedding, tap 'Full Song' below!",
                        color = MishraaColors.TextMuted,
                        fontSize = 11.sp
                    )
                }

                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    IconButton(onClick = onShuffle) {
                        Icon(Icons.Rounded.Shuffle, contentDescription = "Shuffle", tint = if (state.shuffle) accent.primary else MishraaColors.TextSecondary)
                    }
                    IconButton(onClick = onPrev) {
                        Icon(Icons.Rounded.SkipPrevious, contentDescription = "Prev", tint = Color.White, modifier = Modifier.size(34.dp))
                    }
                    Box(
                        modifier = Modifier.size(68.dp).clip(CircleShape).background(accent.gradient).clickable { onTogglePlay() },
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(
                            if (state.isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                            contentDescription = "Play/Pause",
                            tint = Color.White,
                            modifier = Modifier.size(36.dp)
                        )
                    }
                    IconButton(onClick = onNext) {
                        Icon(Icons.Rounded.SkipNext, contentDescription = "Next", tint = Color.White, modifier = Modifier.size(34.dp))
                    }
                    IconButton(onClick = onRepeat) {
                        Icon(
                            if (state.repeatMode == RepeatMode.ONE) Icons.Rounded.RepeatOne else Icons.Rounded.Repeat,
                            contentDescription = "Repeat",
                            tint = if (state.repeatMode != RepeatMode.OFF) accent.primary else MishraaColors.TextSecondary
                        )
                    }
                }

                // Bottom Utility Row
                val ctx = LocalContext.current
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceEvenly) {
                    TextButton(onClick = { modalTab = "lyrics"; onLoadLyrics() }) {
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            Icon(Icons.Rounded.Lyrics, contentDescription = null, tint = Color.White, modifier = Modifier.size(20.dp))
                            Text("Lyrics", color = MishraaColors.TextSecondary, fontSize = 10.sp)
                        }
                    }
                    TextButton(onClick = { onClose(); onSendToMix() }) {
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            Icon(Icons.Rounded.Tune, contentDescription = null, tint = Color.White, modifier = Modifier.size(20.dp))
                            Text("Mix/EQ", color = MishraaColors.TextSecondary, fontSize = 10.sp)
                        }
                    }
                    if (t.isPreview || t.source == "ytmusic") {
                        TextButton(onClick = {
                            val targetUrl = if (t.source == "ytmusic") {
                                "https://music.youtube.com/watch?v=${Uri.encode(t.streamUrl)}"
                            } else {
                                "https://music.youtube.com/search?q=${Uri.encode("${t.title} ${t.artist}")}"
                            }
                            runCatching { ctx.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(targetUrl))) }
                        }) {
                            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                Icon(Icons.Rounded.OpenInNew, contentDescription = null, tint = accent.primary, modifier = Modifier.size(20.dp))
                                Text("YT Music", color = accent.primary, fontSize = 10.sp, fontWeight = FontWeight.Bold)
                            }
                        }
                    }
                    TextButton(onClick = { modalTab = "sleep" }) {
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            Icon(Icons.Rounded.Bedtime, contentDescription = null, tint = if (state.sleepMinutesLeft > 0) accent.primary else Color.White, modifier = Modifier.size(20.dp))
                            Text(if (state.sleepMinutesLeft > 0) "${state.sleepMinutesLeft}m" else "Sleep", color = MishraaColors.TextSecondary, fontSize = 10.sp)
                        }
                    }
                }
            }
        }
    }

    if (modalTab == "lyrics") {
        Dialog(onDismissRequest = { modalTab = null }) {
            Column(
                modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(MishraaColors.BgElevated).padding(18.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Text("Lyrics — ${t.title}", color = Color.White, fontWeight = FontWeight.Bold, maxLines = 1, modifier = Modifier.weight(1f))
                    IconButton(onClick = { modalTab = null }) { Icon(Icons.Rounded.Close, contentDescription = null, tint = Color.White) }
                }
                Box(modifier = Modifier.height(280.dp).verticalScroll(rememberScrollState())) {
                    if (state.lyricsLoading) {
                        CircularProgressIndicator(color = accent.primary, modifier = Modifier.align(Alignment.Center))
                    } else {
                        Text(state.lyricsText.ifBlank { "Fetching lyrics..." }, color = Color.White.copy(alpha = 0.9f), fontSize = 14.sp, lineHeight = 22.sp)
                    }
                }
            }
        }
    }

    if (modalTab == "sleep") {
        Dialog(onDismissRequest = { modalTab = null }) {
            Column(
                modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(MishraaColors.BgElevated).padding(18.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text("Sleep Timer", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 17.sp)
                listOf(0 to "Off", 10 to "10 minutes", 20 to "20 minutes", 30 to "30 minutes", 60 to "60 minutes").forEach { (m, lbl) ->
                    Button(
                        onClick = { onSetSleep(m); modalTab = null },
                        colors = ButtonDefaults.buttonColors(containerColor = if (state.sleepMinutesLeft == m && m > 0) accent.primary else MishraaColors.BgSurface),
                        modifier = Modifier.fillMaxWidth()
                    ) { Text(lbl, color = Color.White) }
                }
            }
        }
    }
}

@Composable
fun CreatePlaylistDialog(onCreate: (String, String) -> Unit, onDismiss: () -> Unit) {
    val accent = LocalAccent.current
    var name by remember { mutableStateOf("") }
    var desc by remember { mutableStateOf("") }
    Dialog(onDismissRequest = onDismiss) {
        Column(
            modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(MishraaColors.BgElevated).padding(18.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Text("New Playlist", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 17.sp)
            OutlinedTextField(value = name, onValueChange = { name = it }, label = { Text("Playlist Name") }, singleLine = true, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(value = desc, onValueChange = { desc = it }, label = { Text("Description (optional)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                TextButton(onClick = onDismiss) { Text("Cancel", color = MishraaColors.TextSecondary) }
                Button(onClick = { onCreate(name, desc); onDismiss() }, enabled = name.isNotBlank(), colors = ButtonDefaults.buttonColors(containerColor = accent.primary)) {
                    Text("Create", color = Color.White)
                }
            }
        }
    }
}

@Composable
fun AddToPlaylistDialog(
    playlists: List<Playlist>,
    onSelect: (String) -> Unit,
    onCreateNew: () -> Unit,
    onDismiss: () -> Unit
) {
    val accent = LocalAccent.current
    Dialog(onDismissRequest = onDismiss) {
        Column(
            modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(MishraaColors.BgElevated).padding(18.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Text("Add to Playlist", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 17.sp)
            if (playlists.isEmpty()) {
                Text("No playlists yet.", color = MishraaColors.TextSecondary, fontSize = 13.sp)
            } else {
                playlists.forEach { p ->
                    Row(
                        modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(MishraaColors.BgSurface).clickable { onSelect(p.id); onDismiss() }.padding(12.dp),
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Text(p.name, color = Color.White, fontWeight = FontWeight.SemiBold)
                        Text("${p.trackIds.size}", color = MishraaColors.TextSecondary)
                    }
                }
            }
            Button(onClick = { onDismiss(); onCreateNew() }, colors = ButtonDefaults.buttonColors(containerColor = accent.primary), modifier = Modifier.fillMaxWidth()) {
                Text("+ Create New Playlist", color = Color.White)
            }
        }
    }
}
