package app.bunly.bunly.world

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.util.Log
import android.view.View
import android.webkit.*
import androidx.webkit.JavaScriptReplyProxy
import androidx.webkit.WebViewAssetLoader
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import org.json.JSONObject
import java.io.ByteArrayInputStream
import java.util.UUID

private const val origin = "https://appassets.androidplatform.net"
private const val root = "/assets/world/"

class WorldFactory(private val messenger: BinaryMessenger) :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, id: Int, args: Any?): PlatformView =
        WorldView(context, MethodChannel(messenger, "bunly/world/$id"), args as? Map<*, *>)
}

@SuppressLint("SetJavaScriptEnabled")
private class WorldView(context: Context, private val channel: MethodChannel, requested: Map<*, *>?) : PlatformView {
    private val web = WebView(context)
    private val session = UUID.randomUUID().toString()
    private var incoming = 0
    private var outgoing = 0
    private var proxy: JavaScriptReplyProxy? = null
    private var disposed = false
    private var started = false
    private val createdAt = SystemClock.elapsedRealtime()
    private val events = setOf("ready", "interactionRequested", "guestRequested", "rendererLost", "walkStats", "location", "clock")
    private val places = setOf("ramen", "home", "plaza", "station", "library", "shrine", "shop", "street")
    private val initial = (requested?.get("place") as? String)?.takeIf { it in places && it != "street" } ?: "ramen"
    private val offset = (requested?.get("offset") as? Int)?.takeIf { it in setOf(0,6,12,18) } ?: 0
    private val commands = setOf("focusNpc", "focusGuest", "festival", "resumeWalk", "reaction", "reduce", "normal") + places.filter { it != "street" }.map { "go:$it" }
    private val loader = WebViewAssetLoader.Builder()
        .addPathHandler("/assets/", WebViewAssetLoader.AssetsPathHandler(context)).build()

    init {
        web.setBackgroundColor(Color.rgb(36, 55, 65))
        web.settings.apply {
            allowContentAccess = false
            allowFileAccess = false
            blockNetworkLoads = true
            javaScriptEnabled = true
            setGeolocationEnabled(false)
        }
        web.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView, url: String) = true
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest) = true
            override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse {
                val url = request.url
                val path = url.path.orEmpty()
                if (url.scheme == "https" && url.authority == "appassets.androidplatform.net" &&
                    path.startsWith(root) && !path.contains("..") && !path.contains('\\') &&
                    request.method == "GET") {
                    loader.shouldInterceptRequest(url)?.let { return it }
                }
                return WebResourceResponse("text/plain", "UTF-8", 404, "Missing",
                    emptyMap(), ByteArrayInputStream(ByteArray(0)))
            }
            override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
                if (!disposed) channel.invokeMethod("rendererLost", null)
                return true
            }
        }
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    if (started || Build.VERSION.SDK_INT < 26 ||
                        !WebViewFeature.isFeatureSupported(WebViewFeature.WEB_MESSAGE_LISTENER)) {
                        result.success(false)
                    } else {
                        started = true
                        start()
                        result.success(true)
                    }
                }
                in commands -> {
                    proxy?.postMessage(JSONObject().put("v", 1).put("session", session)
                        .put("seq", ++outgoing).put("type", call.method).toString())
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun start() {
        WebViewCompat.addWebMessageListener(web, "Bunly", setOf(origin)) { _, msg, source, main, reply ->
            if (disposed || !main || source != Uri.parse(origin)) return@addWebMessageListener
            val raw = runCatching { msg.data }.getOrNull() ?: return@addWebMessageListener
            if (raw.length > 256) return@addWebMessageListener
            val event = runCatching { JSONObject(raw) }.getOrNull() ?: return@addWebMessageListener
            val type = event.optString("type")
            if (event.optInt("v") == 1 && event.optString("session") == session &&
                event.optInt("seq") == incoming + 1 && type in events &&
                (type == "rendererLost" || (incoming == 0) == (type == "ready"))) {
                incoming++
                proxy = reply
                when (type) {
                    "clock" -> {
                        val hour = event.optInt("hour", -1)
                        val shift = event.optInt("offset", -1)
                        if (hour in 0..23 && shift in setOf(0,6,12,18)) {
                            channel.invokeMethod(type, listOf(hour,shift))
                        }
                    }
                    "location" -> {
                        val place = event.optString("place")
                        if (place in places) channel.invokeMethod(type, place)
                    }
                    "walkStats" -> {
                        val count = event.optInt("frames")
                        val p95 = event.optDouble("p95")
                        val peak = event.optDouble("max")
                        if (count in 1..20000 && p95 in 0.0..peak && peak <= 120000) {
                            Log.i("BunlyWorld", "walk60 frames=$count p95Ms=$p95 maxMs=$peak")
                        }
                    }
                    else -> {
                        if (type == "ready") {
                            Log.i("BunlyWorld", "sceneMs=${SystemClock.elapsedRealtime() - createdAt}")
                        }
                        channel.invokeMethod(type, null)
                    }
                }
            }
        }
        web.loadUrl("$origin${root}index.html?place=$initial&offset=$offset#$session")
    }

    override fun getView(): View = web

    override fun dispose() {
        disposed = true
        channel.setMethodCallHandler(null)
        proxy = null
        web.destroy()
    }
}
