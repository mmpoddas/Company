package com.mishraa.app.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import com.mishraa.app.model.AppThemeId

object MishraaColors {
    val BgBase = Color(0xFF09090D)
    val BgSurface = Color(0xFF14141C)
    val BgElevated = Color(0xFF1D1D28)
    val Border = Color(0x22FFFFFF)
    val TextPrimary = Color(0xFFF8FAFC)
    val TextSecondary = Color(0xFF94A3B8)
    val TextMuted = Color(0xFF64748B)
    val Success = Color(0xFF22C55E)
    val Warning = Color(0xFFF59E0B)
    val Danger = Color(0xFFEF4444)
}

@Immutable
data class AccentPalette(
    val id: AppThemeId,
    val primary: Color,
    val secondary: Color
) {
    val gradient: Brush get() = Brush.linearGradient(listOf(primary, secondary))
    val glow: Color get() = primary.copy(alpha = 0.28f)
}

val LocalAccent = staticCompositionLocalOf {
    AccentPalette(AppThemeId.CRIMSON, AppThemeId.CRIMSON.accent, AppThemeId.CRIMSON.accent2)
}

@Composable
fun MishraaTheme(themeId: AppThemeId, content: @Composable () -> Unit) {
    val accent = AccentPalette(themeId, themeId.accent, themeId.accent2)
    val scheme = darkColorScheme(
        primary = themeId.accent,
        secondary = themeId.accent2,
        background = MishraaColors.BgBase,
        surface = MishraaColors.BgSurface,
        surfaceVariant = MishraaColors.BgElevated,
        onPrimary = Color.White,
        onSecondary = Color.White,
        onBackground = MishraaColors.TextPrimary,
        onSurface = MishraaColors.TextPrimary,
        onSurfaceVariant = MishraaColors.TextSecondary,
        error = MishraaColors.Danger
    )
    CompositionLocalProvider(LocalAccent provides accent) {
        MaterialTheme(colorScheme = scheme, content = content)
    }
}
