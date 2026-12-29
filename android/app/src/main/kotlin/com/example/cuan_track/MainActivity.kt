package com.fanes.cuan_track

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val SHARE_CHANNEL = "com.fanes.cuan_track/share_intent"
        private const val MAX_SHARED_FILE_BYTES = 15L * 1024L * 1024L // 15 MB safety cap
        private const val STALE_CACHE_MS = 15L * 60L * 1000L // 15 minutes
    }

    private var methodChannel: MethodChannel? = null
    private val pendingSharedPaths = mutableListOf<String>()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        sweepStaleSharedCache()
        handleShareIntent(intent, notifyFlutter = false)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SHARE_CHANNEL)
        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialSharedFiles" -> {
                    val paths = pendingSharedPaths.toList()
                    pendingSharedPaths.clear()
                    result.success(paths)
                }
                "getInitialSharedImage" -> {
                    val first = if (pendingSharedPaths.isNotEmpty()) {
                        pendingSharedPaths.removeAt(0)
                    } else {
                        null
                    }
                    result.success(first)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleShareIntent(intent, notifyFlutter = true)
    }

    private fun handleShareIntent(intent: Intent?, notifyFlutter: Boolean) {
        if (intent == null) return
        val action = intent.action ?: return
        val intentMime = intent.type ?: ""

        val uris = mutableListOf<Uri>()
        when (action) {
            Intent.ACTION_SEND -> {
                val uri: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableExtra(Intent.EXTRA_STREAM)
                }
                if (uri != null) uris.add(uri)
            }
            Intent.ACTION_SEND_MULTIPLE -> {
                val list: ArrayList<Uri>? =
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
                    } else {
                        @Suppress("DEPRECATION")
                        intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM)
                    }
                if (list != null) {
                    uris.addAll(list.take(5)) // Safety bound on batch size
                }
            }
            else -> return
        }

        if (uris.isEmpty()) return

        val copiedPaths = mutableListOf<String>()
        val timestamp = System.currentTimeMillis()
        uris.forEachIndexed { index, uri ->
            val resolvedMime = resolveMimeType(uri, intentMime)
            if (isSupportedMime(resolvedMime)) {
                val copied = copyUriToCache(uri, resolvedMime, timestamp, index)
                if (copied != null) copiedPaths.add(copied)
            }
        }

        if (copiedPaths.isEmpty()) return

        if (notifyFlutter && methodChannel != null) {
            methodChannel?.invokeMethod("onSharedFiles", copiedPaths)
        } else {
            pendingSharedPaths.addAll(copiedPaths)
        }
    }

    private fun resolveMimeType(uri: Uri, fallbackMime: String): String {
        val detected = try {
            contentResolver.getType(uri)
        } catch (_: Exception) {
            null
        }
        if (!detected.isNullOrBlank()) return detected.lowercase()
        val pathLower = uri.toString().lowercase()
        return when {
            pathLower.endsWith(".pdf") -> "application/pdf"
            pathLower.endsWith(".png") -> "image/png"
            pathLower.endsWith(".webp") -> "image/webp"
            pathLower.endsWith(".jpg") || pathLower.endsWith(".jpeg") -> "image/jpeg"
            else -> fallbackMime.lowercase()
        }
    }

    private fun isSupportedMime(mime: String): Boolean {
        return mime == "application/pdf" ||
            mime == "image/jpeg" ||
            mime == "image/jpg" ||
            mime == "image/png" ||
            mime == "image/webp" ||
            mime.startsWith("image/")
    }

    private fun copyUriToCache(
        uri: Uri,
        mimeType: String,
        timestamp: Long,
        index: Int,
    ): String? {
        return try {
            val extension = when {
                mimeType == "application/pdf" -> "pdf"
                mimeType.contains("png") -> "png"
                mimeType.contains("webp") -> "webp"
                else -> "jpg"
            }
            val cacheFile = File(cacheDir, "shared_receipt_${timestamp}_$index.$extension")
            var totalBytes = 0L
            var exceededCap = false

            contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(cacheFile).use { output ->
                    val buffer = ByteArray(8192)
                    while (true) {
                        val read = input.read(buffer)
                        if (read <= 0) break
                        totalBytes += read
                        if (totalBytes > MAX_SHARED_FILE_BYTES) {
                            exceededCap = true
                            break
                        }
                        output.write(buffer, 0, read)
                    }
                }
            }

            if (exceededCap || !cacheFile.exists() || cacheFile.length() == 0L) {
                if (cacheFile.exists()) cacheFile.delete()
                null
            } else {
                cacheFile.absolutePath
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun sweepStaleSharedCache() {
        try {
            val cutoff = System.currentTimeMillis() - STALE_CACHE_MS
            cacheDir.listFiles()?.forEach { file ->
                if (file.isFile &&
                    (file.name.startsWith("shared_receipt_") ||
                        file.name.startsWith("camera_receipt_") ||
                        file.name.startsWith("cropped_receipt_")) &&
                    file.lastModified() < cutoff
                ) {
                    file.delete()
                }
            }
        } catch (_: Exception) {
            // Best-effort cleanup
        }
    }
}
