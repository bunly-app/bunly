package app.bunly.bunly

import com.google.mlkit.common.model.DownloadConditions
import com.google.mlkit.common.model.RemoteModelManager
import com.google.mlkit.vision.digitalink.*
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Only the model download uses a connection. Never serialize ink to storage. */
class TutorInk : MethodChannel.MethodCallHandler {
    private val model by lazy {
        DigitalInkRecognitionModel.builder(DigitalInkRecognitionModelIdentifier.JA).build()
    }
    private var reader: DigitalInkRecognizer? = null
    private val manager by lazy { RemoteModelManager.getInstance() }
    private var downloading = false
    private val downloadWaiters = mutableListOf<MethodChannel.Result>()
    @Volatile private var destroyed = false

    fun close() {
        reader?.close()
        reader = null
    }

    fun destroy() {
        destroyed = true
        downloadWaiters.clear()
        close()
    }

    private fun finishDownload(success: Boolean) {
        downloading = false
        val waiters = downloadWaiters.toList()
        downloadWaiters.clear()
        if (!destroyed) {
            waiters.forEach { it.success(success) }
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "ready" -> manager.isModelDownloaded(model)
                    .addOnCompleteListener {
                        if (!destroyed) result.success(it.isSuccessful && it.result == true)
                    }
                "download" -> {
                    downloadWaiters.add(result)
                    if (downloading) return
                    downloading = true
                    manager.isModelDownloaded(model).addOnCompleteListener { check ->
                        if (destroyed) {
                            downloading = false
                            downloadWaiters.clear()
                            return@addOnCompleteListener
                        }
                        if (check.isSuccessful && check.result == true) {
                            finishDownload(true)
                        } else {
                            manager.download(model, DownloadConditions.Builder().build())
                                .addOnCompleteListener { finishDownload(it.isSuccessful) }
                        }
                    }
                }
                "read" -> {
                    val ink = Ink.builder()
                    val lines = requireNotNull(call.argument<List<*>>("strokes"))
                    val prefix = call.argument<String>("prefix").orEmpty()
                    val context = RecognitionContext.builder()
                        .setWritingArea(WritingArea(
                            requireNotNull(call.argument<Number>("width")).toFloat(),
                            requireNotNull(call.argument<Number>("height")).toFloat()
                        ))
                        .setPreContext(prefix)
                        .build()
                    require(lines.isNotEmpty())
                    for (line in lines) {
                        val stroke = Ink.Stroke.builder()
                        for (point in line as List<*>) {
                            val xy = point as List<*>
                            stroke.addPoint(Ink.Point.create((xy[0] as Number).toFloat(), (xy[1] as Number).toFloat()))
                        }
                        ink.addStroke(stroke.build())
                    }
                    val client = reader ?: DigitalInkRecognition.getClient(
                        DigitalInkRecognizerOptions.builder(model).build()
                    ).also { reader = it }
                    client.recognize(ink.build(), context).addOnCompleteListener { task ->
                        if (task.isSuccessful) {
                            val candidates = task.result.candidates.map { it.text.trim() }
                                .filter { it.isNotEmpty() }.distinct()
                            val ordered = if (prefix.isEmpty()) candidates else
                                candidates.sortedByDescending { word ->
                                    word.any { it in 'ぁ'..'ヿ' || it in '一'..'鿿' }
                                }
                            // Both scripts can be correct. Never replace the learner's choice.
                            val suggestions = ordered.take(6).toMutableList()
                            if (prefix.isNotEmpty() && "ヘ" in suggestions && "へ" !in suggestions) {
                                suggestions.add(suggestions.indexOf("ヘ"), "へ")
                            }
                            result.success(suggestions.take(6))
                        } else {
                            result.error("unavailable", "Ink unavailable", null)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        } catch (_: Exception) {
            result.error("unavailable", "Ink unavailable", null)
        }
    }
}
