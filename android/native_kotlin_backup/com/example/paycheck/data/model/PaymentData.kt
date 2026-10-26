package com.example.paycheck.data.model

enum class VerificationVerdict(val displayName: String) {
    VERIFIED("VERIFIED"),
    SUSPICIOUS("SUSPICIOUS"),
    PENDING("PENDING"),
    DUPLICATE("DUPLICATE"),
    HIGH_RISK("HIGH RISK / FAKE")
}

data class PaymentData(
    val id: Long = 0,
    val amount: Double? = null,
    val transactionId: String = "Not detected",
    val paymentApp: String = "Not detected",
    val date: String = "Not detected",
    val time: String = "Not detected",
    val payer: String = "Not detected",
    val merchant: String = "Not detected",
    val rawOcrText: String = "",
    val ocrConfidence: Float = 0.0f,
    val imageWidth: Int = 0,
    val imageHeight: Int = 0,
    val ocrStatus: String = "SUCCESS",
    val parserWarnings: List<String> = emptyList(),
    val verdict: VerificationVerdict = VerificationVerdict.PENDING,
    val tamperScore: Float = 0.0f,
    val tamperReasons: List<String> = emptyList(),
    val imagePath: String = ""
)
