package app.bunly.bunly

import android.Manifest
import android.annotation.TargetApi
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.*
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** A capability check never starts the microphone. No fallback to a network recognizer. */
class OfflineTurns(private val activity: Activity, private val samples: SamplePlayer) :
    MethodChannel.MethodCallHandler {
    companion object { const val REQUEST = 4201 }
    private val handler = Handler(Looper.getMainLooper())
    private var current: SpeechRecognizer? = null
    private var pending: MethodChannel.Result? = null
    private var permission: MethodChannel.Result? = null
    private val timeout = Runnable { finish(null) }

    private fun finish(value: Any?) {
        handler.removeCallbacks(timeout)
        val engine = current
        current = null
        val result = pending
        pending = null
        engine?.destroy()
        result?.success(value)
    }

    fun stop() {
        runCatching { current?.stopListening() }
    }

    fun cancel() {
        finish(null)
        permission?.success(null)
        permission = null
    }

    // A permission dialog can pause the activity. Never begin recording from its callback.
    fun onPermissionResult() {
        permission?.success(null)
        permission = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "cancel") {
            cancel()
            result.success(null)
            return
        }
        val locale = call.argument<String>("locale") ?: "ja-JP"
        if (Build.VERSION.SDK_INT < 33 || locale !in setOf("ja-JP", "vi-VN")) {
            result.success(null)
            return
        }
        if (pending != null || permission != null) {
            result.success(null)
            return
        }
        if (call.method !in setOf("available", "listenTurn", "listenJapanese")) {
            result.notImplemented()
            return
        }
        pending = result
        try {
            start(locale, call.method == "available", result)
        } catch (_: Exception) {
            finish(null)
        }
    }

    @TargetApi(33)
    private fun start(locale: String, probe: Boolean, result: MethodChannel.Result) {
        if (!SpeechRecognizer.isOnDeviceRecognitionAvailable(activity)) {
            finish(null)
            return
        }
        val engine = SpeechRecognizer.createOnDeviceSpeechRecognizer(activity)
        current = engine
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
            putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
        }
        handler.postDelayed(timeout, 4500)
        engine.checkRecognitionSupport(intent, activity.mainExecutor, object : RecognitionSupportCallback {
            override fun onError(errorCode: Int) {
                if (current === engine) finish(null)
            }
            override fun onSupportResult(support: RecognitionSupport) {
                if (current !== engine) return
                val installed = support.installedOnDeviceLanguages.any {
                    it.equals(locale, true) || it.equals(locale.take(2), true)
                }
                if (!installed || probe) {
                    finish(if (probe) installed else null)
                    return
                }
                try {
                    if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
                        pending = null
                        finish(null)
                        permission = result
                        activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQUEST)
                        return
                    }
                    if (!activity.hasWindowFocus()) {
                        finish(null)
                        return
                    }
                    samples.close()
                    handler.removeCallbacks(timeout)
                    handler.postDelayed(timeout, 14000)
                    engine.setRecognitionListener(object : RecognitionListener {
                        override fun onReadyForSpeech(params: Bundle?) {}
                        override fun onBeginningOfSpeech() {}
                        override fun onEndOfSpeech() {}
                        override fun onRmsChanged(rms: Float) {}
                        override fun onBufferReceived(buffer: ByteArray?) {}
                        override fun onPartialResults(partial: Bundle?) {}
                        override fun onEvent(type: Int, params: Bundle?) {}
                        override fun onError(code: Int) {
                            if (current === engine) finish(null)
                        }
                        override fun onResults(results: Bundle?) {
                            if (current !== engine) return
                            val lines = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                            finish(lines?.firstOrNull()?.let { mapOf("text" to it) })
                        }
                    })
                    engine.startListening(intent)
                } catch (_: Exception) {
                    cancel()
                }
            }
        })
    }
}
