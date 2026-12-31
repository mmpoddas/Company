package com.mishraa.app.audio

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.audiofx.Equalizer
import android.net.Uri
import android.os.Build
import kotlin.math.cos
import kotlin.math.sin

/**
 * Dual-Deck Audio Engine:
 * - Main Deck (Deck A) for normal playback, queue, seek, speed, 5-band Equalizer
 * - Mix Deck (Deck B) for DJ dual-deck blending with smooth equal-power crossfader
 */
class MishraaAudioEngine(private val context: Context) {
    private var mainPlayer: MediaPlayer? = null
    private var deckBPlayer: MediaPlayer? = null
    private var equalizer: Equalizer? = null

    private var mainVolume = 1f
    private var crossfader = 0f // 0f = full A, 1f = full B
    private var deckMode = false
    private var currentSpeed = 1f
    private var savedBands = listOf(0, 0, 0, 0, 0)

    var onMainPrepared: ((durationMs: Int) -> Unit)? = null
    var onMainCompleted: (() -> Unit)? = null
    var onMainError: ((String) -> Unit)? = null
    var onDeckBStateChanged: ((playing: Boolean) -> Unit)? = null

    private fun attrs(): AudioAttributes = AudioAttributes.Builder()
        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .build()

    fun playMain(source: String, isLocalUri: Boolean = false, isFilePath: Boolean = false) {
        releaseMain()
        val mp = MediaPlayer()
        mainPlayer = mp
        mp.setAudioAttributes(attrs())
        mp.setOnPreparedListener {
            attachEqualizer(it.audioSessionId)
            applyVolumes()
            applySpeed()
            it.start()
            onMainPrepared?.invoke(it.duration.coerceAtLeast(0))
        }
        mp.setOnCompletionListener {
            onMainCompleted?.invoke()
        }
        mp.setOnErrorListener { _, what, extra ->
            onMainError?.invoke("Playback error ($what/$extra)")
            true
        }
        runCatching {
            when {
                isFilePath -> mp.setDataSource(source)
                isLocalUri -> mp.setDataSource(context, Uri.parse(source))
                else -> mp.setDataSource(source)
            }
            mp.prepareAsync()
        }.onFailure {
            onMainError?.invoke(it.message ?: "Unable to load audio stream")
        }
    }

    fun playDeckB(source: String, isLocalUri: Boolean = false, isFilePath: Boolean = false) {
        releaseDeckB()
        val mp = MediaPlayer()
        deckBPlayer = mp
        mp.setAudioAttributes(attrs())
        mp.setOnPreparedListener {
            applyVolumes()
            it.start()
            onDeckBStateChanged?.invoke(true)
        }
        mp.setOnCompletionListener {
            onDeckBStateChanged?.invoke(false)
        }
        mp.setOnErrorListener { _, _, _ ->
            onDeckBStateChanged?.invoke(false)
            true
        }
        runCatching {
            when {
                isFilePath -> mp.setDataSource(source)
                isLocalUri -> mp.setDataSource(context, Uri.parse(source))
                else -> mp.setDataSource(source)
            }
            mp.prepareAsync()
        }.onFailure {
            onDeckBStateChanged?.invoke(false)
        }
    }

    fun pauseMain() {
        runCatching { if (mainPlayer?.isPlaying == true) mainPlayer?.pause() }
    }

    fun resumeMain() {
        runCatching { mainPlayer?.start() }
    }

    fun isMainPlaying(): Boolean = runCatching { mainPlayer?.isPlaying == true }.getOrDefault(false)

    fun isDeckBPlaying(): Boolean = runCatching { deckBPlayer?.isPlaying == true }.getOrDefault(false)

    fun pauseDeckB() {
        runCatching { if (deckBPlayer?.isPlaying == true) deckBPlayer?.pause() }
        onDeckBStateChanged?.invoke(false)
    }

    fun resumeDeckB() {
        runCatching {
            deckBPlayer?.start()
            onDeckBStateChanged?.invoke(true)
        }
    }

    fun positionMs(): Int = runCatching { mainPlayer?.currentPosition ?: 0 }.getOrDefault(0)

    fun durationMs(): Int = runCatching { mainPlayer?.duration ?: 0 }.getOrDefault(0)

    fun seekTo(ms: Int) {
        runCatching { mainPlayer?.seekTo(ms.coerceAtLeast(0)) }
    }

    fun setSpeed(speed: Float) {
        currentSpeed = speed.coerceIn(0.75f, 1.5f)
        applySpeed()
    }

    private fun applySpeed() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            runCatching {
                val mp = mainPlayer ?: return
                val params = mp.playbackParams
                params.speed = currentSpeed
                mp.playbackParams = params
            }
        }
    }

    fun setMixMode(enabled: Boolean, fader: Float) {
        deckMode = enabled
        crossfader = fader.coerceIn(0f, 1f)
        applyVolumes()
    }

    fun setCrossfader(value: Float) {
        crossfader = value.coerceIn(0f, 1f)
        applyVolumes()
    }

    private fun applyVolumes() {
        if (deckMode) {
            // Equal-power DJ crossfade curve (smooth constant perceived loudness)
            val angle = (crossfader * Math.PI / 2.0)
            val volA = cos(angle).toFloat().coerceIn(0f, 1f) * mainVolume
            val volB = sin(angle).toFloat().coerceIn(0f, 1f)
            runCatching { mainPlayer?.setVolume(volA, volA) }
            runCatching { deckBPlayer?.setVolume(volB, volB) }
        } else {
            runCatching { mainPlayer?.setVolume(mainVolume, mainVolume) }
            runCatching { deckBPlayer?.setVolume(0f, 0f) }
        }
    }

    private fun attachEqualizer(sessionId: Int) {
        runCatching {
            equalizer?.release()
            val eq = Equalizer(0, sessionId)
            eq.enabled = true
            equalizer = eq
            applyEqBands(savedBands)
        }
    }

    fun applyEqBands(bands: List<Int>) {
        savedBands = bands
        runCatching {
            val eq = equalizer ?: return
            val range = eq.bandLevelRange
            val minLv = range[0].toInt()
            val maxLv = range[1].toInt()
            val count = eq.numberOfBands.toInt()
            for (i in 0 until minOf(count, bands.size)) {
                val norm = bands[i].coerceIn(-100, 100) / 100f
                val target = if (norm >= 0) (norm * maxLv).toInt() else (-norm * minLv).toInt()
                eq.setBandLevel(i.toShort(), target.toShort())
            }
        }
    }

    fun releaseMain() {
        runCatching {
            equalizer?.release()
            equalizer = null
        }
        runCatching {
            mainPlayer?.stop()
            mainPlayer?.release()
        }
        mainPlayer = null
    }

    fun releaseDeckB() {
        runCatching {
            deckBPlayer?.stop()
            deckBPlayer?.release()
        }
        deckBPlayer = null
        onDeckBStateChanged?.invoke(false)
    }

    fun releaseAll() {
        releaseMain()
        releaseDeckB()
    }
}
