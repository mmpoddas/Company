package com.mishraa.app.model

import androidx.compose.ui.graphics.Color

data class Track(
    val id: String,
    val title: String,
    val artist: String,
    val album: String = "",
    val genre: String = "Music",
    val source: String, // "audius" | "itunes" | "local" | "custom"
    val streamUrl: String,
    val artworkUrl: String = "",
    val durationSec: Int = 0,
    val downloadable: Boolean = false,
    val isPreview: Boolean = false,
    val accentHex: String = "#FF2E63"
)

data class Playlist(
    val id: String,
    val name: String,
    val description: String = "",
    val trackIds: List<String> = emptyList(),
    val colorHex: String = "#FF2E63",
    val updatedAt: String = ""
)

data class UserSession(
    val uid: String,
    val email: String,
    val displayName: String,
    val idToken: String,
    val refreshToken: String
)

data class UpdateInfo(
    val versionCode: Int,
    val versionName: String,
    val apkUrl: String,
    val notes: String,
    val publishedAt: String = ""
)

enum class AppThemeId(
    val key: String,
    val label: String,
    val accent: Color,
    val accent2: Color
) {
    CRIMSON("crimson", "Crimson Rose", Color(0xFFFF2E63), Color(0xFF9333EA)),
    EMERALD("emerald", "Spotify Emerald", Color(0xFF1DB954), Color(0xFF059669)),
    PURPLE("purple", "Electric Purple", Color(0xFFA855F7), Color(0xFFEC4899)),
    CYAN("cyan", "Ocean Cyan", Color(0xFF06B6D4), Color(0xFF3B82F6));

    companion object {
        fun fromKey(key: String?): AppThemeId =
            entries.firstOrNull { it.key.equals(key, ignoreCase = true) } ?: CRIMSON
    }
}

enum class RepeatMode { OFF, ALL, ONE }

enum class MainTab(val label: String) {
    HOME("Home"),
    SEARCH("Search"),
    MIX("Mix"),
    LIBRARY("Library"),
    PROFILE("Profile")
}

data class EqPreset(
    val name: String,
    val bands: List<Int> // -100..100 mapped to equalizer millibels
)

val EQ_PRESETS = listOf(
    EqPreset("Flat", listOf(0, 0, 0, 0, 0)),
    EqPreset("Bass Boost", listOf(80, 50, 0, -10, 10)),
    EqPreset("Club Mix", listOf(70, 35, -15, 35, 65)),
    EqPreset("Vocal", listOf(-20, 10, 55, 40, 10)),
    EqPreset("Acoustic", listOf(25, 15, 25, 30, 35))
)
