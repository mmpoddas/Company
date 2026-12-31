package com.mishraa.app

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mishraa.app.model.MainTab
import com.mishraa.app.model.Track
import com.mishraa.app.ui.MishraaViewModel
import com.mishraa.app.ui.components.FloatingMiniPlayer
import com.mishraa.app.ui.components.MishraaBottomNav
import com.mishraa.app.ui.components.UpdateAvailableDialog
import com.mishraa.app.ui.screens.AddToPlaylistDialog
import com.mishraa.app.ui.screens.AuthScreen
import com.mishraa.app.ui.screens.CreatePlaylistDialog
import com.mishraa.app.ui.screens.HomeScreen
import com.mishraa.app.ui.screens.LibraryScreen
import com.mishraa.app.ui.screens.MixLabScreen
import com.mishraa.app.ui.screens.NowPlayingSheet
import com.mishraa.app.ui.screens.ProfileScreen
import com.mishraa.app.ui.screens.SearchScreen
import com.mishraa.app.ui.theme.MishraaColors
import com.mishraa.app.ui.theme.MishraaTheme

class MainActivity : ComponentActivity() {
    private val vm: MishraaViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()

        setContent {
            val state by vm.state.collectAsState()
            var showCreatePlaylist by remember { mutableStateOf(false) }
            var trackForPlaylist by remember { mutableStateOf<Track?>(null) }

            val audioPicker = rememberLauncherForActivityResult(
                contract = ActivityResultContracts.OpenDocument()
            ) { uri ->
                if (uri != null) {
                    runCatching {
                        contentResolver.takePersistableUriPermission(
                            uri,
                            android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION
                        )
                    }
                    vm.importLocalAudio(uri)
                }
            }

            MishraaTheme(themeId = state.themeId) {
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(MishraaColors.BgBase)
                        .statusBarsPadding()
                        .navigationBarsPadding()
                ) {
                    if (state.showAuthScreen) {
                        AuthScreen(
                            busy = state.authBusy,
                            message = state.authMessage,
                            onSignIn = vm::signIn,
                            onSignUp = vm::signUp,
                            onForgot = vm::forgotPassword,
                            onGuest = vm::continueAsGuest
                        )
                    } else {
                        when (state.selectedTab) {
                            MainTab.HOME -> HomeScreen(
                                state = state,
                                onRefresh = vm::refreshHomeCatalog,
                                onPlay = vm::playTrack,
                                onLike = vm::toggleLike,
                                onDownload = vm::downloadTrack,
                                onAddPlaylist = { trackForPlaylist = it },
                                onOpenUpdate = { vm.checkForAppUpdate(silent = false) },
                                onImportLocal = { audioPicker.launch(arrayOf("audio/*")) }
                            )
                            MainTab.SEARCH -> SearchScreen(
                                state = state,
                                onQueryChange = vm::updateSearchQuery,
                                onSearch = vm::runSearch,
                                onPlay = vm::playTrack,
                                onLike = vm::toggleLike,
                                onDownload = vm::downloadTrack,
                                onAddPlaylist = { trackForPlaylist = it }
                            )
                            MainTab.MIX -> MixLabScreen(
                                state = state,
                                onToggleMain = vm::togglePlayPause,
                                onToggleDeckB = vm::toggleDeckB,
                                onCrossfade = vm::setCrossfader,
                                onAutoMix = vm::triggerAutoMixFade,
                                onLoadDeckA = vm::loadDeckA,
                                onLoadDeckB = vm::loadDeckB,
                                onSelectEqPreset = vm::setEqPreset,
                                onChangeEqBand = vm::setEqBand,
                                onSpeedChange = vm::setSpeed
                            )
                            MainTab.LIBRARY -> LibraryScreen(
                                state = state,
                                onPlay = vm::playTrack,
                                onLike = vm::toggleLike,
                                onDownload = vm::downloadTrack,
                                onDeleteDownload = vm::deleteDownload,
                                onAddPlaylist = { trackForPlaylist = it },
                                onCreatePlaylist = { showCreatePlaylist = true },
                                onDeletePlaylist = vm::deletePlaylist,
                                onImportLocal = { audioPicker.launch(arrayOf("audio/*")) },
                                tracksForIds = vm::tracksForIds
                            )
                            MainTab.PROFILE -> ProfileScreen(
                                state = state,
                                onSelectTheme = vm::setTheme,
                                onCheckUpdate = { vm.checkForAppUpdate(silent = false) },
                                onOpenLogin = vm::openLoginScreen,
                                onSignOut = vm::signOut,
                                onSaveCustomApi = vm::saveCustomApiConfig,
                                onTestCustomApi = vm::testCustomApi
                            )
                        }

                        // Persistent Floating Mini-Player + Bottom Nav
                        Column(modifier = Modifier.align(Alignment.BottomCenter).fillMaxWidth()) {
                            val current = state.currentTrack
                            if (current != null) {
                                val pct = if (state.durationMs > 0) state.positionMs.toFloat() / state.durationMs.toFloat() else 0f
                                FloatingMiniPlayer(
                                    track = current,
                                    isPlaying = state.isPlaying,
                                    isLiked = state.likedTracks.any { it.id == current.id },
                                    progress = pct,
                                    onOpen = { vm.setNowPlayingOpen(true) },
                                    onTogglePlay = vm::togglePlayPause,
                                    onLike = { vm.toggleLike(current) },
                                    modifier = Modifier.padding(bottom = 8.dp)
                                )
                            }
                            MishraaBottomNav(
                                selectedTab = state.selectedTab,
                                onSelect = vm::selectTab
                            )
                        }

                        // Full-screen Now Playing Overlay
                        AnimatedVisibility(
                            visible = state.nowPlayingOpen && state.currentTrack != null,
                            enter = slideInVertically(initialOffsetY = { it }),
                            exit = slideOutVertically(targetOffsetY = { it })
                        ) {
                            NowPlayingSheet(
                                state = state,
                                onClose = { vm.setNowPlayingOpen(false) },
                                onTogglePlay = vm::togglePlayPause,
                                onSeek = vm::seekTo,
                                onPrev = vm::playPrev,
                                onNext = vm::playNext,
                                onShuffle = vm::toggleShuffle,
                                onRepeat = vm::cycleRepeat,
                                onLike = vm::toggleLike,
                                onDownload = vm::downloadTrack,
                                onLoadLyrics = vm::loadLyricsForCurrent,
                                onSetSleep = vm::setSleepTimer,
                                onSendToMix = { vm.selectTab(MainTab.MIX) }
                            )
                        }
                    }

                    // GitHub Auto-Updater Dialog
                    val upd = state.updateInfo
                    if (state.showUpdateDialog && upd != null) {
                        UpdateAvailableDialog(
                            info = upd,
                            updating = state.updatingApk,
                            progress = state.updateProgress,
                            progressLabel = state.updateProgressLabel,
                            readyToInstall = state.downloadedApkFile != null,
                            onUpdate = vm::downloadAndInstallUpdate,
                            onInstallNow = vm::retryInstallDownloadedApk,
                            onDismiss = vm::dismissUpdateDialog
                        )
                    }

                    if (showCreatePlaylist) {
                        CreatePlaylistDialog(
                            onCreate = vm::createPlaylist,
                            onDismiss = { showCreatePlaylist = false }
                        )
                    }

                    val pendingTrack = trackForPlaylist
                    if (pendingTrack != null) {
                        AddToPlaylistDialog(
                            playlists = state.playlists,
                            onSelect = { pid -> vm.addTrackToPlaylist(pid, pendingTrack) },
                            onCreateNew = { showCreatePlaylist = true },
                            onDismiss = { trackForPlaylist = null }
                        )
                    }

                    // Toast
                    if (state.toast.isNotBlank()) {
                        Box(
                            modifier = Modifier
                                .align(Alignment.TopCenter)
                                .padding(top = 12.dp, start = 20.dp, end = 20.dp)
                                .clip(RoundedCornerShape(16.dp))
                                .background(MishraaColors.BgElevated.copy(alpha = 0.96f))
                                .padding(horizontal = 16.dp, vertical = 10.dp)
                        ) {
                            Text(state.toast, color = Color.White, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                        }
                    }
                }
            }
        }
    }
}
