package app.bunly.bunly

import android.Manifest
import android.annotation.TargetApi
import android.app.Activity
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.AudioTrack
import android.media.AudioManager
import android.media.MediaRecorder
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.math.abs

/** A short, explicit shadowing take. PCM never crosses the channel or goes to disk. */
class EchoRecorder(private val activity: Activity, private val samples: SamplePlayer) :
    MethodChannel.MethodCallHandler {
    companion object {
        const val REQUEST = 4202
        const val RATE = 16000
        const val LIMIT = RATE * 10
    }
    private val main = Handler(Looper.getMainLooper())
    private var recorder: AudioRecord? = null
    private var track: AudioTrack? = null
    private var pcm = ShortArray(0)
    private var count = 0
    private var peak = 0
    private var failed = false

    private fun stopAudio() {
        main.removeCallbacksAndMessages(null)
        val source = recorder
        recorder = null
        runCatching { source?.stop() }
        runCatching { source?.release() }
        val speaker = track
        track = null
        runCatching { speaker?.stop() }
        runCatching { speaker?.release() }
    }

    fun clear() {
        stopAudio()
        pcm.fill(0)
        pcm = ShortArray(0)
        count = 0
        peak = 0
        failed = false
    }

    private fun state(): Map<String, Any> {
        val mode = when {
            failed -> "failed"
            recorder != null -> "recording"
            track != null -> "playing"
            count < RATE / 4 -> "empty"
            else -> "ready"
        }
        val data = mapOf("mode" to mode, "ms" to count * 1000 / RATE, "peak" to peak)
        peak = 0
        return data
    }

    @TargetApi(23)
    private fun capture() {
        val source = recorder ?: return
        try {
            val n = source.read(pcm, count, minOf(RATE / 5, LIMIT - count), AudioRecord.READ_NON_BLOCKING)
            check(n >= 0)
            for (i in count until count+n) peak = maxOf(peak, abs(pcm[i].toInt()))
            count += n
            if (count >= LIMIT) stopAudio() else main.postDelayed({ capture() }, 40)
        } catch (_: Exception) {
            clear()
            failed = true
        }
    }

    @TargetApi(23)
    private fun start(): Map<String, Any> {
        if (!activity.hasWindowFocus()) return mapOf("mode" to "failed")
        if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQUEST)
            return mapOf("mode" to "permission")
        }
        clear()
        samples.close(true)
        val input = AudioFormat.CHANNEL_IN_MONO
        val format = AudioFormat.ENCODING_PCM_16BIT
        val min = AudioRecord.getMinBufferSize(RATE, input, format)
        check(min > 0)
        pcm = ShortArray(LIMIT)
        val source = AudioRecord(MediaRecorder.AudioSource.MIC, RATE, input, format, maxOf(min, RATE))
        recorder = source
        check(source.state == AudioRecord.STATE_INITIALIZED)
        source.startRecording()
        check(source.recordingState == AudioRecord.RECORDSTATE_RECORDING)
        main.postDelayed({ stopAudio() }, 10100)
        capture()
        return state()
    }

    @Suppress("DEPRECATION")
    private fun replay() {
        if (recorder != null || count < RATE/4 || !activity.hasWindowFocus()) return
        stopAudio()
        samples.close(true)
        val output = AudioTrack(AudioManager.STREAM_MUSIC, RATE, AudioFormat.CHANNEL_OUT_MONO,
            AudioFormat.ENCODING_PCM_16BIT, count*2, AudioTrack.MODE_STATIC)
        track = output
        check(output.write(pcm,0,count) == count)
        output.play()
        main.postDelayed({ if (track === output) stopAudio() }, count * 1000L / RATE + 180L)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 23) {
            result.success(mapOf("mode" to "failed"))
            return
        }
        try {
            when (call.method) {
                "start" -> { result.success(start()); return }
                "stop" -> stopAudio()
                "clear" -> clear()
                "replay" -> replay()
                "state" -> Unit
                else -> { result.notImplemented(); return }
            }
        } catch (_: Exception) {
            clear()
            failed = true
        }
        result.success(state())
    }
}
