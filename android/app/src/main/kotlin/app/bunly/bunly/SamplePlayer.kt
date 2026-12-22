package app.bunly.bunly

import android.content.Context
import android.media.MediaPlayer
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Only raw files built into this APK can be played. */
class SamplePlayer(private val context: Context) : MethodChannel.MethodCallHandler {
    private var current: MediaPlayer? = null
    private var pending: MethodChannel.Result? = null

    fun close(ok: Boolean = false) {
        val player = current
        current = null
        player?.release()
        val result = pending
        pending = null
        result?.success(ok)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "stop" -> {
                close()
                result.success(null)
            }
            "play" -> {
                val id = call.argument<String>("id") ?: ""
                if (!id.matches(Regex("bunly_[a-z0-9_]{1,40}"))) {
                    result.success(false)
                    return
                }
                close()
                pending = result
                try {
                    val resource = context.resources.getIdentifier(id, "raw", context.packageName)
                    val player = if (resource == 0) null else MediaPlayer.create(context, resource)
                    if (player == null) {
                        close()
                        return
                    }
                    current = player
                    player.setOnCompletionListener { if (current === it) close(true) }
                    player.setOnErrorListener { mp, _, _ ->
                        if (current === mp) close()
                        true
                    }
                    if (android.os.Build.VERSION.SDK_INT >= 23 && call.argument<Boolean>("slow") == true) {
                        player.playbackParams = player.playbackParams.setSpeed(0.75f).setPitch(1.0f)
                    } else {
                        player.start()
                    }
                } catch (_: Exception) {
                    close()
                }
            }
            else -> result.notImplemented()
        }
    }
}
