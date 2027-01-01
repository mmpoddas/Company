package com.mishraa.app.ui.components

import android.annotation.SuppressLint
import android.view.ViewGroup
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import com.mishraa.app.ui.theme.MishraaColors

/**
 * Official YouTube IFrame Embed Player inside a visible WebView.
 * Complies with YouTube playback policies (visible player, official embed URL, no raw stream ripping).
 */
@SuppressLint("SetJavaScriptEnabled")
@Composable
fun YouTubeEmbedPlayer(
    videoId: String,
    modifier: Modifier = Modifier
) {
    val cleanId = videoId.trim().take(16).filter { it.isLetterOrDigit() || it == '_' || it == '-' }
    val embedUrl = "https://www.youtube.com/embed/$cleanId?autoplay=1&playsinline=1&rel=0&modestbranding=1&enablejsapi=1"

    Box(
        modifier = modifier
            .fillMaxWidth()
            .aspectRatio(16f / 9f)
            .clip(RoundedCornerShape(22.dp))
            .background(Color.Black)
            .border(1.dp, MishraaColors.Border, RoundedCornerShape(22.dp))
    ) {
        AndroidView(
            modifier = Modifier.fillMaxSize(),
            factory = { ctx ->
                WebView(ctx).apply {
                    layoutParams = ViewGroup.LayoutParams(
                        ViewGroup.LayoutParams.MATCH_PARENT,
                        ViewGroup.LayoutParams.MATCH_PARENT
                    )
                    setBackgroundColor(android.graphics.Color.BLACK)
                    settings.javaScriptEnabled = true
                    settings.domStorageEnabled = true
                    settings.mediaPlaybackRequiresUserGesture = false
                    settings.mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
                    settings.cacheMode = WebSettings.LOAD_DEFAULT
                    settings.userAgentString =
                        "Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36"
                    webChromeClient = WebChromeClient()
                    webViewClient = object : WebViewClient() {
                        override fun shouldOverrideUrlLoading(view: WebView?, request: WebResourceRequest?): Boolean {
                            val host = request?.url?.host.orEmpty()
                            return !(host.contains("youtube.com") || host.contains("youtu.be") || host.contains("youtube-nocookie.com"))
                        }
                    }
                    loadUrl(embedUrl, mapOf("Referer" to "https://mmpoddas.github.io/"))
                }
            },
            update = { webView ->
                val currentUrl = webView.url.orEmpty()
                if (!currentUrl.contains("/embed/$cleanId")) {
                    webView.loadUrl(embedUrl, mapOf("Referer" to "https://mmpoddas.github.io/"))
                }
            },
            onRelease = { webView ->
                webView.loadUrl("about:blank")
                webView.stopLoading()
                webView.destroy()
            }
        )
    }
}
