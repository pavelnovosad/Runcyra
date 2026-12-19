package com.athletics.athletics_app

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.TextRecognizer
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * Offline on-device OCR handler backed by bundled Google ML Kit Text Recognition
 * over the `runcyra/ocr` MethodChannel.
 */
class OnDeviceOcrHandler(private val context: Context) {
    @Volatile
    private var recognizer: TextRecognizer? = null
    private val recognizerLock = Any()
    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    private fun getOrCreateRecognizer(): TextRecognizer {
        val current = recognizer
        if (current != null) return current
        return synchronized(recognizerLock) {
            recognizer ?: TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS).also {
                recognizer = it
            }
        }
    }

    fun recognizeText(imagePath: String?, result: MethodChannel.Result) {
        val cleanPath = imagePath?.trim().orEmpty()
        if (cleanPath.isEmpty()) {
            result.error("invalid_arguments", "Missing image path.", null)
            return
        }

        ioExecutor.execute {
            val file = File(cleanPath)
            if (!file.exists()) {
                mainHandler.post {
                    result.error("file_not_found", "Image file does not exist.", null)
                }
                return@execute
            }

            try {
                val image = InputImage.fromFilePath(context, Uri.fromFile(file))
                val client = getOrCreateRecognizer()
                client.process(image)
                    .addOnSuccessListener { visionText ->
                        mainHandler.post {
                            result.success(visionText.text.trim())
                        }
                    }
                    .addOnFailureListener { e ->
                        mainHandler.post {
                            result.error("ocr_failed", e.message ?: "Text recognition failed.", null)
                        }
                    }
            } catch (e: Exception) {
                mainHandler.post {
                    result.error("ocr_failed", e.message ?: "Failed to load image for OCR.", null)
                }
            }
        }
    }

    fun dispose() {
        ioExecutor.shutdown()
        synchronized(recognizerLock) {
            recognizer?.close()
            recognizer = null
        }
    }
}
