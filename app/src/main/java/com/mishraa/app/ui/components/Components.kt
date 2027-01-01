package com.mishraa.app.ui.components

import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.DownloadDone
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.LibraryMusic
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.PlaylistAdd
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.SystemUpdate
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import coil.compose.AsyncImage
import com.mishraa.app.model.MainTab
import com.mishraa.app.model.Track
import com.mishraa.app.model.UpdateInfo
import com.mishraa.app.ui.theme.LocalAccent
import com.mishraa.app.ui.theme.MishraaColors

fun formatTime(ms: Int): String {
    val totalSec = (ms / 1000).coerceAtLeast(0)
    return "%d:%02d".format(totalSec / 60, totalSec % 60)
}

fun parseHexColor(hex: String, fallback: Color = Color(0xFFFF2E63)): Color = runCatching {
    Color(android.graphics.Color.parseColor(hex))
}.getOrDefault(fallback)

@Composable
fun MishraaArtwork(
    track: Track?,
    size: Dp,
    cornerRadius: Dp = 14.dp,
    modifier: Modifier = Modifier
) {
    val c1 = parseHexColor(track?.accentHex ?: "#FF2E63")
    val c2 = LocalAccent.current.secondary
    Box(
        modifier = modifier
            .size(size)
            .clip(RoundedCornerShape(cornerRadius))
            .background(Brush.linearGradient(listOf(c1, c2))),
        contentAlignment = Alignment.Center
    ) {
        Icon(
            Icons.Rounded.MusicNote,
            contentDescription = null,
            tint = Color.White.copy(alpha = 0.85f),
            modifier = Modifier.size(size * 0.44f)
        )
        if (!track?.artworkUrl.isNullOrBlank()) {
            AsyncImage(
                model = track?.artworkUrl,
                contentDescription = track?.title,
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize()
            )
        }
    }
}

@Composable
fun EqualizerBars(playing: Boolean, color: Color = LocalAccent.current.primary) {
    val inf = rememberInfiniteTransition(label = "eq")
    val b1 by inf.animateFloat(0.25f, 1f, infiniteRepeatable(tween(520, easing = FastOutSlowInEasing), RepeatMode.Reverse), label = "b1")
    val b2 by inf.animateFloat(0.95f, 0.2f, infiniteRepeatable(tween(430, easing = FastOutSlowInEasing), RepeatMode.Reverse), label = "b2")
    val b3 by inf.animateFloat(0.35f, 0.9f, infiniteRepeatable(tween(610, easing = FastOutSlowInEasing), RepeatMode.Reverse), label = "b3")
    Row(
        modifier = Modifier.height(14.dp),
        horizontalArrangement = Arrangement.spacedBy(2.dp),
        verticalAlignment = Alignment.Bottom
    ) {
        listOf(b1, b2, b3).forEach { h ->
            Box(
                modifier = Modifier
                    .width(3.dp)
                    .fillMaxHeight(if (playing) h else 0.3f)
                    .clip(RoundedCornerShape(2.dp))
                    .background(color)
            )
        }
    }
}

@Composable
fun TrackRow(
    track: Track,
    isCurrent: Boolean,
    isPlaying: Boolean,
    isLiked: Boolean,
    isDownloaded: Boolean,
    downloadProgress: Float?,
    onPlay: () -> Unit,
    onLike: () -> Unit,
    onDownload: () -> Unit,
    onAddPlaylist: () -> Unit
) {
    val accent = LocalAccent.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(14.dp))
            .background(if (isCurrent) accent.primary.copy(alpha = 0.14f) else Color.Transparent)
            .clickable { onPlay() }
            .padding(horizontal = 8.dp, vertical = 7.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box {
            MishraaArtwork(track = track, size = 50.dp, cornerRadius = 11.dp)
            if (isCurrent) {
                Box(
                    modifier = Modifier
                        .size(50.dp)
                        .clip(RoundedCornerShape(11.dp))
                        .background(Color.Black.copy(alpha = 0.45f)),
                    contentAlignment = Alignment.Center
                ) {
                    EqualizerBars(playing = isPlaying)
                }
            }
        }
        Spacer(Modifier.width(12.dp))
        Column(modifier = Modifier.weight(1f)) {
            Text(
                track.title,
                color = if (isCurrent) accent.primary else MishraaColors.TextPrimary,
                fontWeight = FontWeight.SemiBold,
                fontSize = 14.sp,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(
                    track.artist,
                    color = MishraaColors.TextSecondary,
                    fontSize = 12.sp,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f, fill = false)
                )
                val badgeText = when {
                    isDownloaded -> "OFFLINE"
                    track.source == "ytmusic" -> "YT FULL"
                    track.source == "audius" -> "FULL"
                    track.source == "local" -> "LOCAL"
                    else -> "30s"
                }
                Text(
                    badgeText,
                    fontSize = 9.sp,
                    fontWeight = FontWeight.Bold,
                    color = when {
                        isDownloaded || track.source == "audius" -> MishraaColors.Success
                        track.source == "ytmusic" -> accent.primary
                        else -> MishraaColors.TextMuted
                    },
                    modifier = Modifier
                        .clip(RoundedCornerShape(4.dp))
                        .background(Color.White.copy(alpha = 0.08f))
                        .padding(horizontal = 4.dp, vertical = 1.dp)
                )
            }
        }
        IconButton(onClick = onLike, modifier = Modifier.size(34.dp)) {
            Icon(
                if (isLiked) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder,
                contentDescription = "Like",
                tint = if (isLiked) accent.primary else MishraaColors.TextSecondary,
                modifier = Modifier.size(18.dp)
            )
        }
        if (downloadProgress != null) {
            CircularProgressIndicator(
                progress = { downloadProgress },
                color = accent.primary,
                strokeWidth = 2.dp,
                modifier = Modifier.padding(horizontal = 8.dp).size(18.dp)
            )
        } else if (track.downloadable) {
            IconButton(onClick = onDownload, modifier = Modifier.size(34.dp)) {
                Icon(
                    if (isDownloaded) Icons.Rounded.DownloadDone else Icons.Rounded.Download,
                    contentDescription = "Download",
                    tint = if (isDownloaded) MishraaColors.Success else MishraaColors.TextSecondary,
                    modifier = Modifier.size(18.dp)
                )
            }
        }
        IconButton(onClick = onAddPlaylist, modifier = Modifier.size(34.dp)) {
            Icon(
                Icons.Rounded.PlaylistAdd,
                contentDescription = "Add to playlist",
                tint = MishraaColors.TextSecondary,
                modifier = Modifier.size(18.dp)
            )
        }
    }
}

@Composable
fun FloatingMiniPlayer(
    track: Track,
    isPlaying: Boolean,
    isLiked: Boolean,
    progress: Float,
    onOpen: () -> Unit,
    onTogglePlay: () -> Unit,
    onLike: () -> Unit,
    modifier: Modifier = Modifier
) {
    val accent = LocalAccent.current
    Box(
        modifier = modifier
            .fillMaxWidth()
            .padding(horizontal = 12.dp)
            .clip(RoundedCornerShape(18.dp))
            .background(MishraaColors.BgElevated.copy(alpha = 0.94f))
            .border(1.dp, MishraaColors.Border, RoundedCornerShape(18.dp))
            .clickable { onOpen() }
    ) {
        Column {
            Row(
                modifier = Modifier.padding(horizontal = 10.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                MishraaArtwork(track = track, size = 44.dp, cornerRadius = 11.dp)
                Spacer(Modifier.width(10.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        track.title,
                        color = Color.White,
                        fontSize = 13.sp,
                        fontWeight = FontWeight.SemiBold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Text(
                        track.artist,
                        color = MishraaColors.TextSecondary,
                        fontSize = 11.sp,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
                IconButton(onClick = onLike, modifier = Modifier.size(36.dp)) {
                    Icon(
                        if (isLiked) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder,
                        contentDescription = "Like",
                        tint = if (isLiked) accent.primary else Color.White.copy(alpha = 0.8f),
                        modifier = Modifier.size(20.dp)
                    )
                }
                Box(
                    modifier = Modifier
                        .size(38.dp)
                        .clip(CircleShape)
                        .background(accent.gradient)
                        .clickable { onTogglePlay() },
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        if (isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                        contentDescription = "Play/Pause",
                        tint = Color.White,
                        modifier = Modifier.size(22.dp)
                    )
                }
            }
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(2.5.dp)
                    .background(Color.White.copy(alpha = 0.1f))
            ) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth(progress.coerceIn(0f, 1f))
                        .fillMaxHeight()
                        .background(accent.gradient)
                )
            }
        }
    }
}

@Composable
fun MishraaBottomNav(
    selectedTab: MainTab,
    onSelect: (MainTab) -> Unit
) {
    val accent = LocalAccent.current
    Surface(
        color = MishraaColors.BgSurface.copy(alpha = 0.96f),
        modifier = Modifier.fillMaxWidth().border(width = 1.dp, color = MishraaColors.Border)
    ) {
        Row(
            modifier = Modifier.fillMaxWidth().height(66.dp).padding(horizontal = 4.dp),
            horizontalArrangement = Arrangement.SpaceAround,
            verticalAlignment = Alignment.CenterVertically
        ) {
            MainTab.entries.forEach { tab ->
                val active = tab == selectedTab
                val icon = when (tab) {
                    MainTab.HOME -> Icons.Rounded.Home
                    MainTab.SEARCH -> Icons.Rounded.Search
                    MainTab.MIX -> Icons.Rounded.GraphicEq
                    MainTab.LIBRARY -> Icons.Rounded.LibraryMusic
                    MainTab.PROFILE -> Icons.Rounded.Person
                }
                Column(
                    modifier = Modifier
                        .clip(RoundedCornerShape(12.dp))
                        .clickable { onSelect(tab) }
                        .padding(horizontal = 12.dp, vertical = 6.dp),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Icon(
                        icon,
                        contentDescription = tab.label,
                        tint = if (active) accent.primary else MishraaColors.TextSecondary,
                        modifier = Modifier.size(22.dp)
                    )
                    Text(
                        tab.label,
                        fontSize = 10.sp,
                        fontWeight = if (active) FontWeight.Bold else FontWeight.Medium,
                        color = if (active) accent.primary else MishraaColors.TextSecondary
                    )
                }
            }
        }
    }
}

@Composable
fun UpdateAvailableDialog(
    info: UpdateInfo,
    updating: Boolean,
    progress: Float,
    progressLabel: String,
    readyToInstall: Boolean,
    onUpdate: () -> Unit,
    onInstallNow: () -> Unit,
    onDismiss: () -> Unit
) {
    val accent = LocalAccent.current
    Dialog(onDismissRequest = { if (!updating) onDismiss() }) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(24.dp))
                .background(MishraaColors.BgElevated)
                .border(1.dp, accent.primary.copy(alpha = 0.5f), RoundedCornerShape(24.dp))
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                Box(
                    modifier = Modifier.size(44.dp).clip(RoundedCornerShape(12.dp)).background(accent.gradient),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.SystemUpdate, contentDescription = null, tint = Color.White)
                }
                Column {
                    Text("New Update Ready! 🚀", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 17.sp)
                    Text("Mishraa v${info.versionName} (${info.publishedAt.ifBlank { "GitHub Release" }})", color = accent.primary, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                }
            }
            Text(
                info.notes.take(400),
                color = MishraaColors.TextSecondary,
                fontSize = 13.sp
            )
            if (updating || progressLabel.isNotBlank()) {
                LinearProgressIndicator(
                    progress = { progress },
                    color = accent.primary,
                    trackColor = Color.White.copy(alpha = 0.12f),
                    modifier = Modifier.fillMaxWidth().height(7.dp).clip(RoundedCornerShape(6.dp))
                )
                Text(progressLabel, color = MishraaColors.TextPrimary, fontSize = 12.sp)
            }
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                TextButton(onClick = onDismiss, enabled = !updating) {
                    Text("Later", color = MishraaColors.TextSecondary)
                }
                Spacer(Modifier.width(8.dp))
                Button(
                    onClick = if (readyToInstall) onInstallNow else onUpdate,
                    enabled = !updating,
                    colors = ButtonDefaults.buttonColors(containerColor = accent.primary),
                    shape = RoundedCornerShape(12.dp)
                ) {
                    Text(
                        when {
                            updating -> "Downloading..."
                            readyToInstall -> "Install APK"
                            else -> "Update Now"
                        },
                        color = Color.White,
                        fontWeight = FontWeight.Bold
                    )
                }
            }
        }
    }
}
