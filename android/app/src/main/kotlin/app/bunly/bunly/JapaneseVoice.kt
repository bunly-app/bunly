package app.bunly.bunly

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Build
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import org.vosk.Model
import org.vosk.Recognizer
import org.vosk.android.StorageService
import java.util.concurrent.Executors
import java.util.concurrent.ArrayBlockingQueue

/** Push to speak. Audio stays in memory for one turn; no remote fallback. */
class JapaneseVoice(private val activity: Activity, private val player: SamplePlayer) {
    private val folder = "vosk-model-small-ja-0.22"
    private val installer = SpeechPackInstaller.getInstance(activity.applicationContext)
    @Volatile private var destroyed = false
    private val bundled by lazy {
        Build.VERSION.SDK_INT >= 23 && runCatching {
            activity.assets.open("$folder/uuid").use { it.read() >= 0 }
        }.getOrDefault(false)
    }
    val available: Boolean
        get() = Build.VERSION.SDK_INT >= 23 && (installer.localModelDir() != null || bundled)
    private val captureWorker = Executors.newSingleThreadExecutor()
    @Volatile private var stopId = -1
    fun stop() { stopId = generation }
    private val worker = Executors.newSingleThreadExecutor()
    private var model: Model? = null // worker thread only
    @Volatile private var generation = 0
    private var pending: MethodChannel.Result? = null
    private val rate = 16000

    fun cancel() {
        generation++
        pending?.success(null)
        pending = null
    }

    fun release() {
        cancel()
        worker.execute { model?.close(); model = null }
    }

    fun destroy() {
        destroyed = true
        permissionResult(false)
        release()
        worker.shutdown()
        captureWorker.shutdown()
    }

    fun install(result: MethodChannel.Result) {
        if (available) {
            result.success(true)
            return
        }
        installer.install { ok ->
            activity.runOnUiThread {
                if (!destroyed) result.success(ok)
            }
        }
    }

    private var requesting: MethodChannel.Result? = null

    // This path cannot start a recorder, including on a permission callback.
    fun checkPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 23 || !activity.hasWindowFocus() || requesting != null) {
            result.success("unavailable")
        } else if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
            result.success("ready")
        } else {
            requesting = result
            try {
                activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 4204)
            } catch (_: Exception) {
                requesting = null
                result.success("unavailable")
            }
        }
    }

    fun permissionResult(granted: Boolean) {
        val request = requesting
        requesting = null
        request?.success(if (granted) "granted" else "denied")
    }

    fun sample(result: MethodChannel.Result) {
        if (!available || pending != null) {
            result.success(null)
            return
        }
        run(result, true)
    }

    fun listen(result: MethodChannel.Result) {
        if (!available || !activity.hasWindowFocus() || pending != null || Build.VERSION.SDK_INT < 23) {
            result.success(null)
            return
        }
        if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 4203)
            result.success(null)
            return
        }
        run(result, false)
    }

    private fun run(result: MethodChannel.Result, sample: Boolean) {
        player.close(true)
        pending = result
        val id = ++generation
        worker.execute {
            val text = try {
                if (sample) {
                    val bytes = activity.assets.open("bunly-cinema.pcm").use { it.readBytes() }
                    val audio = ShortArray(bytes.size / 2)
                    java.nio.ByteBuffer.wrap(bytes).order(java.nio.ByteOrder.LITTLE_ENDIAN)
                        .asShortBuffer().get(audio)
                    var offset = 0
                    decode(id) {
                        if (offset == audio.size) null else {
                            val end = minOf(offset + 4000, audio.size)
                            audio.copyOfRange(offset, end).also { offset = end }
                        }
                    }
                } else capture(id)
            } catch (_: Exception) {
                null
            } catch (_: LinkageError) {
                null
            }
            activity.runOnUiThread {
                if (generation == id) {
                    pending = null
                    result.success(text?.let { mapOf("text" to it) })
                }
            }
        }
    }

    // A maximum of 10 seconds of PCM in RAM. The audio thread must keep
    // reading even while a slow CPU is loading Vosk or decoding the prior block.
    private fun capture(id: Int): String? {
        val queue = ArrayBlockingQueue<ShortArray>(102)
        val end = ShortArray(0)
        val recording = captureWorker.submit<Boolean> {
            try {
                record(id, queue)
            } finally {
                queue.put(end)
            }
        }
        try {
            val text = decode(id) { queue.take().takeUnless { it === end } }
            return if (recording.get() && id == generation) text else null
        } finally {
            stopId = id
            runCatching { recording.get() }
            queue.forEach { it.fill(0) }
        }
    }

    @Suppress("MissingPermission")
    private fun record(id: Int, queue: ArrayBlockingQueue<ShortArray>): Boolean {
        if (id != generation || stopId == id) return false
        val size = AudioRecord.getMinBufferSize(rate, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        if (size <= 0) return false
        val mic = AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION, rate,
            AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, maxOf(size * 2, rate))
        val buffer = ShortArray(1600)
        try {
            var silent = 0
            var heard = false
            if (id != generation || stopId == id) return false
            mic.startRecording()
            for (i in 0 until 100) {
                if (id != generation || stopId == id) break
                val n = mic.read(buffer, 0, buffer.size)
                if (n <= 0) break
                var power = 0.0
                for (j in 0 until n) power += buffer[j].toDouble() * buffer[j]
                if (power / n > 180.0 * 180.0) {
                    silent = 0
                    heard = true
                } else silent++
                queue.put(buffer.copyOf(n))
                if (heard && silent >= 10) break
            }
            return heard
        } finally {
            mic.release()
            buffer.fill(0)
        }
    }

    private fun decode(id: Int, next: () -> ShortArray?): String? {
        if (id != generation) return null
        val path = installer.localModelDir()?.absolutePath
            ?: StorageService.sync(activity, folder, "bunly-speech")
        val engine = model ?: Model(path).also { model = it }
        if (id != generation) return null
        return Recognizer(engine, rate.toFloat()).use { recognizer ->
            val parts = StringBuilder()
            while (id == generation) {
                val block = next() ?: break
                try {
                    if (recognizer.acceptWaveForm(block, block.size)) {
                        parts.append(JSONObject(recognizer.result).optString("text"))
                    }
                } finally {
                    block.fill(0)
                }
            }
            if (id != generation) return null
            parts.append(JSONObject(recognizer.finalResult).optString("text"))
            parts.toString().replace(" ", "").ifBlank { null }
        }
    }
}
