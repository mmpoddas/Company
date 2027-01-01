package com.mishraa.app

import android.Manifest
import android.app.Activity
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Build
import android.support.v4.media.MediaMetadataCompat
import android.support.v4.media.session.MediaSessionCompat
import android.support.v4.media.session.PlaybackStateCompat
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import androidx.media.app.NotificationCompat.MediaStyle
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import okhttp3.OkHttpClient
import okhttp3.Request
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

object MediaNotificationBridge {
    const val CHANNEL = "com.mishraa.app/media"
    private const val NOTIF_CHANNEL_ID = "mishraa_playback"
    private const val NOTIF_ID = 20400

    const val ACTION_PREV = "com.mishraa.app.ACTION_PREV"
    const val ACTION_TOGGLE = "com.mishraa.app.ACTION_TOGGLE"
    const val ACTION_NEXT = "com.mishraa.app.ACTION_NEXT"
    const val ACTION_DISMISS = "com.mishraa.app.ACTION_DISMISS"

    private val executor = Executors.newSingleThreadExecutor()
    private val httpClient: OkHttpClient by lazy {
        OkHttpClient.Builder()
            .connectTimeout(10, TimeUnit.SECONDS)
            .readTimeout(15, TimeUnit.SECONDS)
            .build()
    }

    private var appContext: Context? = null
    private var methodChannel: MethodChannel? = null
    private var mediaSession: MediaSessionCompat? = null
    private var receiverRegistered = false
    private var lastArtUrl: String = ""
    private var lastArtBitmap: Bitmap? = null

    private var currentTitle: String = "Mishraa"
    private var currentArtist: String = ""
    private var currentPlaying: Boolean = false
    private var currentPosMs: Long = 0L
    private var currentDurMs: Long = 0L
    private var currentBuffering: Boolean = false

    private val actionReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            val action = intent?.action ?: return
            when (action) {
                ACTION_PREV -> sendToFlutter("prev")
                ACTION_TOGGLE -> sendToFlutter("toggle")
                ACTION_NEXT -> sendToFlutter("next")
                ACTION_DISMISS -> {
                    dismiss()
                    sendToFlutter("pause")
                }
            }
        }
    }

    private fun sendToFlutter(action: String) {
        val ch = methodChannel ?: return
        val ctx = appContext ?: return
        ctx.mainExecutor.execute {
            ch.invokeMethod("onMediaAction", action)
        }
    }

    fun init(activity: Activity, channel: MethodChannel) {
        val ctx = activity.applicationContext
        appContext = ctx
        methodChannel = channel
        createChannel(ctx)

        if (mediaSession == null) {
            mediaSession = MediaSessionCompat(ctx, "MishraaMediaSession").apply {
                isActive = true
                setCallback(object : MediaSessionCompat.Callback() {
                    override fun onPlay() = sendToFlutter("play")
                    override fun onPause() = sendToFlutter("pause")
                    override fun onSkipToNext() = sendToFlutter("next")
                    override fun onSkipToPrevious() = sendToFlutter("prev")
                    override fun onSeekTo(pos: Long) {
                        val ch = methodChannel ?: return
                        ctx.mainExecutor.execute {
                            ch.invokeMethod("onMediaSeek", pos)
                        }
                    }
                })
            }
        }

        if (!receiverRegistered) {
            val filter = IntentFilter().apply {
                addAction(ACTION_PREV)
                addAction(ACTION_TOGGLE)
                addAction(ACTION_NEXT)
                addAction(ACTION_DISMISS)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                ctx.registerReceiver(actionReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                @Suppress("UnspecifiedRegisterReceiverFlag")
                ctx.registerReceiver(actionReceiver, filter)
            }
            receiverRegistered = true
        }
    }

    fun handle(activity: Activity, call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "updateNowPlaying" -> {
                requestNotifPermissionIfNeeded(activity)
                val title = call.argument<String>("title")?.takeIf { it.isNotBlank() } ?: "Mishraa"
                val artist = call.argument<String>("artist") ?: "YouTube Music"
                val artUrl = call.argument<String>("artworkUrl") ?: ""
                val playing = call.argument<Boolean>("isPlaying") ?: false
                val buffering = call.argument<Boolean>("buffering") ?: false
                val posMs = (call.argument<Number>("positionMs")?.toLong() ?: 0L).coerceAtLeast(0L)
                val durMs = (call.argument<Number>("durationMs")?.toLong() ?: 0L).coerceAtLeast(0L)

                currentTitle = title
                currentArtist = artist
                currentPlaying = playing
                currentBuffering = buffering
                currentPosMs = posMs
                currentDurMs = durMs

                showNotification(activity.applicationContext, artUrl)
                result.success(true)
            }
            "dismiss" -> {
                dismiss()
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun requestNotifPermissionIfNeeded(activity: Activity) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                activity,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) {
                ActivityCompat.requestPermissions(
                    activity,
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    9012,
                )
            }
        }
    }

    private fun createChannel(ctx: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val ch = NotificationChannel(
                NOTIF_CHANNEL_ID,
                "Mishraa Playback",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Now playing controls & progress bar"
                setShowBadge(false)
                lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
            }
            manager.createNotificationChannel(ch)
        }
    }

    private fun showNotification(ctx: Context, artUrl: String) {
        val session = mediaSession ?: return
        val actions = PlaybackStateCompat.ACTION_PLAY or
            PlaybackStateCompat.ACTION_PAUSE or
            PlaybackStateCompat.ACTION_PLAY_PAUSE or
            PlaybackStateCompat.ACTION_SKIP_TO_NEXT or
            PlaybackStateCompat.ACTION_SKIP_TO_PREVIOUS or
            PlaybackStateCompat.ACTION_SEEK_TO

        val stateCode = when {
            currentBuffering -> PlaybackStateCompat.STATE_BUFFERING
            currentPlaying -> PlaybackStateCompat.STATE_PLAYING
            else -> PlaybackStateCompat.STATE_PAUSED
        }

        session.setPlaybackState(
            PlaybackStateCompat.Builder()
                .setActions(actions)
                .setState(stateCode, currentPosMs, if (currentPlaying) 1.0f else 0.0f)
                .build(),
        )

        val artBitmap = if (artUrl.isNotEmpty() && artUrl == lastArtUrl) lastArtBitmap else null
        val metaBuilder = MediaMetadataCompat.Builder()
            .putString(MediaMetadataCompat.METADATA_KEY_TITLE, currentTitle)
            .putString(MediaMetadataCompat.METADATA_KEY_ARTIST, currentArtist)
            .putLong(MediaMetadataCompat.METADATA_KEY_DURATION, currentDurMs)
        if (artBitmap != null) {
            metaBuilder.putBitmap(MediaMetadataCompat.METADATA_KEY_ALBUM_ART, artBitmap)
        }
        session.setMetadata(metaBuilder.build())

        val openIntent = PendingIntent.getActivity(
            ctx,
            0,
            Intent(ctx, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val prevPending = broadcastPending(ctx, 1, ACTION_PREV)
        val togglePending = broadcastPending(ctx, 2, ACTION_TOGGLE)
        val nextPending = broadcastPending(ctx, 3, ACTION_NEXT)
        val dismissPending = broadcastPending(ctx, 4, ACTION_DISMISS)

        val playPauseIcon = if (currentPlaying) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play
        val playPauseLabel = if (currentPlaying) "Pause" else "Play"

        val notifBuilder = NotificationCompat.Builder(ctx, NOTIF_CHANNEL_ID)
            .setSmallIcon(ctx.applicationInfo.icon)
            .setContentTitle(currentTitle)
            .setContentText(if (currentBuffering) "Buffering • $currentArtist" else currentArtist)
            .setLargeIcon(artBitmap)
            .setContentIntent(openIntent)
            .setDeleteIntent(dismissPending)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOnlyAlertOnce(true)
            .setOngoing(currentPlaying || currentBuffering)
            .setShowWhen(false)
            .addAction(android.R.drawable.ic_media_previous, "Previous", prevPending)
            .addAction(playPauseIcon, playPauseLabel, togglePending)
            .addAction(android.R.drawable.ic_media_next, "Next", nextPending)
            .setStyle(
                MediaStyle()
                    .setMediaSession(session.sessionToken)
                    .setShowActionsInCompactView(0, 1, 2),
            )

        if (currentBuffering) {
            notifBuilder.setProgress(100, 0, true)
        } else if (currentDurMs > 0) {
            notifBuilder.setProgress(
                (currentDurMs / 1000L).toInt().coerceAtLeast(1),
                (currentPosMs / 1000L).toInt().coerceIn(0, (currentDurMs / 1000L).toInt().coerceAtLeast(1)),
                false,
            )
        }

        val manager = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(NOTIF_ID, notifBuilder.build())

        if (artUrl.startsWith("http") && artUrl != lastArtUrl) {
            lastArtUrl = artUrl
            executor.execute {
                try {
                    val req = Request.Builder().url(artUrl).build()
                    httpClient.newCall(req).execute().use { resp ->
                        if (resp.isSuccessful) {
                            val bytes = resp.body?.bytes()
                            if (bytes != null && bytes.isNotEmpty()) {
                                val bmp = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
                                if (bmp != null && lastArtUrl == artUrl) {
                                    lastArtBitmap = bmp
                                    ctx.mainExecutor.execute {
                                        showNotification(ctx, artUrl)
                                    }
                                }
                            }
                        }
                    }
                } catch (_: Exception) {
                }
            }
        }
    }

    private fun broadcastPending(ctx: Context, reqCode: Int, action: String): PendingIntent {
        val intent = Intent(action).setPackage(ctx.packageName)
        return PendingIntent.getBroadcast(
            ctx,
            reqCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    fun dismiss() {
        val ctx = appContext ?: return
        val manager = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.cancel(NOTIF_ID)
    }
}
