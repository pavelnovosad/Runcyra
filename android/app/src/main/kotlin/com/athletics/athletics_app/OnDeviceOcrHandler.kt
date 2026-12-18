package com.athletics.athletics_app

import android.content.Context
import android.net.Uri
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.TextRecognizer
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Offline on-device OCR handler backed by bundled Google ML Kit Text Recognition
 * over the `runcyra/ocr` MethodChannel.
 */
class OnDeviceOcrHandler(private val context: Context) {
    private val recognizer: TextRecognizer by lazy {
        TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
    }

    fun recognizeText(imagePath: String?, result: MethodChannel.Result) {
        val cleanPath = imagePath?.trim().orEmpty()
        if (cleanPath.isEmpty()) {
            result.error("invalid_arguments", "Missing image path.", null)
            return
        }
        val file = File(cleanPath)
        if (!file.exists()) {
            result.error("file_not_found", "Image file does not exist.", null)
            return
        }

        try {
            val image = InputImage.fromFilePath(context, Uri.fromFile(file))
            recognizer.process(image)
                .addOnSuccessListener { visionText ->
                    result.success(visionText.text.trim())
                }
                .addOnFailureListener { e ->
                    result.error("ocr_failed", e.message ?: "Text recognition failed.", null)
                }
        } catch (e: Exception) {
            result.error("ocr_failed", e.message ?: "Failed to load image for OCR.", null)
        }
    }

    fun dispose() {
        recognizer.close()
    }
}
