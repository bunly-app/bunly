package app.bunly.bunly

import android.content.Context
import android.os.Build
import android.util.Log
import java.io.BufferedInputStream
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.Executors
import java.util.zip.ZipInputStream

/**
 * Downloads and verifies the offline Vosk Japanese speech model into app storage.
 * Uses applicationContext so installs survive Activity pause/configuration changes.
 */
class SpeechPackInstaller private constructor(private val appContext: Context) {
    companion object {
        const val PACK_NAME = "vosk-model-small-ja-0.22"
        private const val TAG = "BunlySpeechPack"
        private const val PACK_URL = "https://alphacephei.com/vosk/models/$PACK_NAME.zip"
        private const val PACK_SHA256 = "EFA092D280153A77615E9E0C7D7283E93E600DE3D19D3BEC686C57EF19D52EAC"
        private val REQUIRED_FILES = listOf(
            "am/final.mdl",
            "graph/Gr.fst",
            "graph/HCLr.fst",
            "conf/model.conf",
            "ivector/final.ie",
        )
        private const val MAX_REDIRECTS = 5
        private const val MAX_ARCHIVE_BYTES = 120L * 1024L * 1024L
        private const val MAX_EXTRACTED_BYTES = 250L * 1024L * 1024L
        private const val CONNECT_TIMEOUT_MS = 20_000
        private const val READ_TIMEOUT_MS = 60_000

        @Volatile
        private var instance: SpeechPackInstaller? = null

        fun getInstance(context: Context): SpeechPackInstaller =
            instance ?: synchronized(this) {
                instance ?: SpeechPackInstaller(context.applicationContext).also { instance = it }
            }
    }

    private val baseDir: File
        get() = File(appContext.filesDir, "bunly-speech")

    private val packDir: File
        get() = File(baseDir, PACK_NAME)

    private val executor = Executors.newSingleThreadExecutor()
    private val lock = Any()
    private var inFlight = false
    private val callbacks = mutableListOf<(Boolean) -> Unit>()

    @Volatile
    private var progressListener: ((Double?, String) -> Unit)? = null

    fun setProgressListener(listener: ((Double?, String) -> Unit)?) {
        progressListener = listener
    }

    fun localModelDir(): File? {
        val dir = packDir
        return if (isValidPack(dir)) dir else null
    }

    fun install(onComplete: (Boolean) -> Unit) {
        if (Build.VERSION.SDK_INT < 23) {
            onComplete(false)
            return
        }
        if (localModelDir() != null) {
            onComplete(true)
            return
        }
        val shouldStart = synchronized(lock) {
            callbacks.add(onComplete)
            if (inFlight) {
                false
            } else {
                inFlight = true
                true
            }
        }
        if (!shouldStart) return

        executor.execute {
            val ok = try {
                downloadAndExtract()
            } catch (e: Exception) {
                Log.w(TAG, "Install failed: ${e.javaClass.simpleName}: ${e.message}")
                false
            }
            val waiters = synchronized(lock) {
                inFlight = false
                callbacks.toList().also { callbacks.clear() }
            }
            waiters.forEach { cb ->
                runCatching { cb(ok) }
            }
        }
    }

    private fun emitProgress(progress: Double?, stage: String) {
        progressListener?.invoke(progress, stage)
    }

    private fun isValidPack(dir: File): Boolean {
        if (!dir.isDirectory) return false
        val uuid = File(dir, "uuid")
        if (!uuid.isFile || uuid.length() <= 0L) return false
        return REQUIRED_FILES.all { rel ->
            val file = File(dir, rel)
            file.isFile && file.length() > 0L
        }
    }

    private fun hasRequiredFiles(dir: File): Boolean {
        if (!dir.isDirectory) return false
        return REQUIRED_FILES.all { rel ->
            val file = File(dir, rel)
            file.isFile && file.length() > 0L
        }
    }

    private fun downloadAndExtract(): Boolean {
        if (!baseDir.exists() && !baseDir.mkdirs()) {
            Log.w(TAG, "Could not create speech base directory")
            return false
        }
        val archiveFile = File(baseDir, "$PACK_NAME.zip.part")
        val stagingRoot = File(baseDir, "$PACK_NAME.tmp")
        try {
            if (archiveFile.exists()) archiveFile.delete()
            if (stagingRoot.exists()) stagingRoot.deleteRecursively()

            Log.i(TAG, "Downloading $PACK_NAME")
            if (!downloadArchive(archiveFile)) return false

            emitProgress(null, "installing")
            Log.i(TAG, "Extracting $PACK_NAME")
            if (!stagingRoot.mkdirs()) return false
            extractZipSafely(archiveFile, stagingRoot)

            val candidate = File(stagingRoot, PACK_NAME)
            val extractedDir = when {
                hasRequiredFiles(candidate) -> candidate
                hasRequiredFiles(stagingRoot) -> stagingRoot
                else -> {
                    Log.w(TAG, "Extracted archive missing required Vosk model files")
                    return false
                }
            }

            val uuidFile = File(extractedDir, "uuid")
            if (!uuidFile.isFile || uuidFile.length() <= 0L) {
                uuidFile.writeText("ja-0.22", Charsets.US_ASCII)
            }

            if (packDir.exists() && !packDir.deleteRecursively()) {
                Log.w(TAG, "Could not remove previous speech pack directory")
                return false
            }

            val moved = extractedDir.renameTo(packDir) || run {
                val copied = extractedDir.copyRecursively(packDir, overwrite = true)
                copied
            }
            if (!moved || !isValidPack(packDir)) {
                Log.w(TAG, "Final speech pack validation failed")
                return false
            }
            Log.i(TAG, "Installed $PACK_NAME successfully")
            return true
        } finally {
            runCatching { if (archiveFile.exists()) archiveFile.delete() }
            runCatching { if (stagingRoot.exists()) stagingRoot.deleteRecursively() }
        }
    }

    private fun downloadArchive(destination: File): Boolean {
        var currentUrl = URL(PACK_URL)
        var redirects = 0
        var connection: HttpURLConnection? = null
        try {
            while (true) {
                if (!currentUrl.protocol.equals("https", ignoreCase = true)) {
                    Log.w(TAG, "Refusing non-HTTPS URL for speech pack")
                    return false
                }
                val conn = (currentUrl.openConnection() as HttpURLConnection).apply {
                    instanceFollowRedirects = false
                    connectTimeout = CONNECT_TIMEOUT_MS
                    readTimeout = READ_TIMEOUT_MS
                    requestMethod = "GET"
                }
                connection = conn
                val code = conn.responseCode
                if (code in setOf(301, 302, 303, 307, 308)) {
                    val location = conn.getHeaderField("Location")
                    conn.disconnect()
                    connection = null
                    if (location.isNullOrBlank() || redirects >= MAX_REDIRECTS) {
                        Log.w(TAG, "Invalid redirect chain ($code)")
                        return false
                    }
                    currentUrl = URL(currentUrl, location)
                    redirects++
                    continue
                }
                if (code != HttpURLConnection.HTTP_OK) {
                    Log.w(TAG, "Unexpected HTTP status: $code")
                    return false
                }
                val totalBytes = conn.contentLengthLong
                if (totalBytes > MAX_ARCHIVE_BYTES) {
                    Log.w(TAG, "Archive exceeds maximum allowed size")
                    return false
                }

                val digest = MessageDigest.getInstance("SHA-256")
                val buffer = ByteArray(16 * 1024)
                var downloaded = 0L
                var lastEmitTime = 0L
                var lastEmitProgress = -1.0

                emitProgress(if (totalBytes > 0L) 0.0 else null, "downloading")
                BufferedInputStream(conn.inputStream).use { input ->
                    FileOutputStream(destination).use { output ->
                        while (true) {
                            val read = input.read(buffer)
                            if (read <= 0) break
                            downloaded += read
                            if (downloaded > MAX_ARCHIVE_BYTES) {
                                Log.w(TAG, "Downloaded bytes exceeded limit")
                                return false
                            }
                            digest.update(buffer, 0, read)
                            output.write(buffer, 0, read)

                            val now = System.currentTimeMillis()
                            val progress = if (totalBytes > 0L) {
                                (downloaded.toDouble() / totalBytes.toDouble()).coerceIn(0.0, 1.0)
                            } else {
                                null
                            }
                            val deltaOk = progress != null &&
                                (lastEmitProgress < 0.0 || progress - lastEmitProgress >= 0.02)
                            if (deltaOk || now - lastEmitTime >= 250L) {
                                lastEmitTime = now
                                if (progress != null) lastEmitProgress = progress
                                emitProgress(progress, "downloading")
                            }
                        }
                    }
                }

                val actualHash = digest.digest().joinToString("") { "%02X".format(it) }
                if (actualHash != PACK_SHA256) {
                    Log.w(TAG, "SHA-256 mismatch for speech pack archive")
                    return false
                }
                emitProgress(1.0, "downloading")
                return true
            }
        } finally {
            connection?.disconnect()
        }
    }

    private fun extractZipSafely(archive: File, stagingRoot: File) {
        val stagingCanonical = stagingRoot.canonicalPath
        val prefix = stagingCanonical + File.separator
        val buffer = ByteArray(16 * 1024)
        var totalExtracted = 0L

        ZipInputStream(BufferedInputStream(archive.inputStream())).use { zip ->
            while (true) {
                val entry = zip.nextEntry ?: break
                val target = File(stagingRoot, entry.name)
                val canonicalTarget = target.canonicalPath
                if (canonicalTarget != stagingCanonical && !canonicalTarget.startsWith(prefix)) {
                    throw SecurityException("Zip entry escapes staging directory")
                }
                if (entry.isDirectory) {
                    target.mkdirs()
                } else {
                    target.parentFile?.mkdirs()
                    FileOutputStream(target).use { output ->
                        while (true) {
                            val read = zip.read(buffer)
                            if (read <= 0) break
                            totalExtracted += read
                            if (totalExtracted > MAX_EXTRACTED_BYTES) {
                                throw IllegalStateException("Extracted speech pack exceeds size limit")
                            }
                            output.write(buffer, 0, read)
                        }
                    }
                }
                zip.closeEntry()
            }
        }
    }
}
