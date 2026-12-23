package app.bunly.bunly

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val samples by lazy { SamplePlayer(applicationContext) }
    private val echo by lazy { EchoRecorder(this,samples) }
    private val speech by lazy { OfflineTurns(this, samples) }
    private val japanese by lazy { JapaneseVoice(this, samples) }
    private val ink by lazy { TutorInk() }

    override fun onPause() {
        echo.clear()
        samples.close(true)
        speech.cancel()
        japanese.release()
        ink.close()
        super.onPause()
    }

    override fun onDestroy() {
        SpeechPackInstaller.getInstance(applicationContext).setProgressListener(null)
        japanese.destroy()
        ink.destroy()
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, grants: IntArray) {
        super.onRequestPermissionsResult(code, permissions, grants)
        if (code == 4204) {
            japanese.permissionResult(grants.firstOrNull() == android.content.pm.PackageManager.PERMISSION_GRANTED)
        }
        if (code == OfflineTurns.REQUEST) speech.onPermissionResult()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        flutterEngine.platformViewsController.registry.registerViewFactory(
            "bunly/world", app.bunly.bunly.world.WorldFactory(messenger),
        )
        val progressChannel = MethodChannel(messenger, "app.bunly.bunly/speech_progress")
        SpeechPackInstaller.getInstance(applicationContext).setProgressListener { progress, stage ->
            runOnUiThread {
                if (!isDestroyed) {
                    progressChannel.invokeMethod(
                        "progress",
                        mapOf("progress" to progress, "stage" to stage),
                    )
                }
            }
        }
        MethodChannel(messenger, "app.bunly.bunly/echo").setMethodCallHandler(echo)
        MethodChannel(messenger, "app.bunly.bunly/samples").setMethodCallHandler(samples)
        MethodChannel(messenger, "app.bunly.bunly/ink").setMethodCallHandler(ink)
        MethodChannel(messenger, "app.bunly.bunly/speech").setMethodCallHandler { call, result ->
            val ja = call.argument<String>("locale") == "ja-JP"
            when {
                call.method == "installJapanese" -> japanese.install(result)
                call.method == "checkJapanesePermission" -> japanese.checkPermission(result)
                call.method == "stopJapanese" -> {
                    japanese.stop()
                    speech.stop()
                    result.success(null)
                }
                call.method == "releaseJapanese" -> {
                    japanese.release()
                    result.success(null)
                }
                call.method == "sampleJapanese" -> japanese.sample(result)
                call.method == "cancel" -> {
                    japanese.cancel()
                    speech.onMethodCall(call, result)
                }
                ja && japanese.available && call.method == "available" -> result.success(true)
                ja && japanese.available && call.method == "listenTurn" -> japanese.listen(result)
                else -> speech.onMethodCall(call, result)
            }
        }
    }
}
