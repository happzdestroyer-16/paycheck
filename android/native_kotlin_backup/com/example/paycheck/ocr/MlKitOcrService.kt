package com.example.paycheck.ocr

import android.content.Context
import android.graphics.BitmapFactory
import android.net.Uri
import android.util.Log
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import kotlinx.coroutines.suspendCancellableCoroutine
import java.io.File
import kotlin.coroutines.resume

data class OcrRawResult(
    val fullText: String,
    val lines: List<String>,
    val isSuccess: Boolean,
    val imageWidth: Int,
    val imageHeight: Int,
    val errorMessage: String? = null
)

class MlKitOcrService {
    private val recognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)

    suspend fun processImageFile(context: Context, imagePath: String): OcrRawResult =
        suspendCancellableCoroutine { continuation ->
            Log.d("MlKitOcr", "===== OCR STARTED =====")
            val file = File(imagePath)
            var width = 0
            var height = 0

            try {
                val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeFile(imagePath, options)
                width = options.outWidth
                height = options.outHeight
            } catch (_: Exception) {}

            Log.d("MlKitOcr", "OCR IMAGE RECEIVED: path=$imagePath, width=$width, height=$height")

            try {
                val uri = Uri.fromFile(file)
                val inputImage = InputImage.fromFilePath(context, uri)

                recognizer.process(inputImage)
                    .addOnSuccessListener { visionText ->
                        Log.d("MlKitOcr", "OCR COMPLETED")
                        Log.d("MlKitOcr", "RAW TEXT LENGTH: ${visionText.text.length}")
                        Log.d("MlKitOcr", "===== RAW OCR TEXT =====\n${visionText.text}\n========================")

                        val lines = visionText.textBlocks.flatMap { block ->
                            block.lines.map { it.text }
                        }
                        continuation.resume(
                            OcrRawResult(
                                fullText = visionText.text,
                                lines = lines,
                                isSuccess = true,
                                imageWidth = width,
                                imageHeight = height
                            )
                        )
                    }
                    .addOnFailureListener { exception ->
                        Log.e("MlKitOcr", "OCR FAILED: ${exception.localizedMessage}", exception)
                        continuation.resume(
                            OcrRawResult(
                                fullText = "",
                                lines = emptyList(),
                                isSuccess = false,
                                imageWidth = width,
                                imageHeight = height,
                                errorMessage = exception.localizedMessage
                            )
                        )
                    }
            } catch (e: Exception) {
                Log.e("MlKitOcr", "OCR EXCEPTION: ${e.localizedMessage}", e)
                continuation.resume(
                    OcrRawResult(
                        fullText = "",
                        lines = emptyList(),
                        isSuccess = false,
                        imageWidth = width,
                        imageHeight = height,
                        errorMessage = e.localizedMessage
                    )
                )
            }
        }
}
