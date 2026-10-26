package com.example.paycheck.ocr

import com.example.paycheck.data.model.PaymentData
import com.example.paycheck.data.model.VerificationVerdict

class PaymentParser {
    companion object {
        // Amount regex supporting ₹1000, ₹ 1000, ₹1,000, ₹1,000.00, Rs 1000, Rs. 1000, INR 1000
        private val amountRegex = Regex("(?:₹|Rs\\.?|INR)\\s*([\\d,]+\\.?\\d*)", RegexOption.IGNORE_CASE)
        private val fallbackNumberRegex = Regex("\\b\\d{1,7}(?:\\.\\d{2})?\\b")
        
        // Transaction ID / UTR labels
        private val utrLabelRegex = Regex("(?:Transaction\\s*ID|Transaction\\s*Id|Transaction\\s*reference|Reference\\s*number|UTR|UPI\\s*transaction\\s*ID)[\\s:]*([A-Za-z0-9]{10,28})", RegexOption.IGNORE_CASE)
        private val standaloneUtrRegex = Regex("\\b[A-Z0-9]{12,24}\\b")

        // Date and Time patterns
        private val timeRegex = Regex("\\b\\d{1,2}:\\d{2}\\s*(?:AM|PM)?\\b", RegexOption.IGNORE_CASE)
        private val dateRegex = Regex("\\b(?:\\d{1,2}[\\/\\-\\s][A-Za-z]{3,9}[\\/\\-\\s]\\d{2,4}|[A-Za-z]{3,9}\\s+\\d{1,2},?\\s+\\d{2,4}|\\d{2}[\\/\\-\\.]\\d{2}[\\/\\-\\.]\\d{2,4})\\b", RegexOption.IGNORE_CASE)
    }

    fun parse(rawResult: OcrRawResult, imagePath: String): PaymentData {
        val lines = rawResult.lines
        val fullText = rawResult.fullText

        var amount: Double? = null
        var transactionId: String? = null
        var paymentApp = "Not detected"
        var date: String? = null
        var time: String? = null
        var payer: String? = null
        var merchant: String? = null

        // 1. Detect Payment App from Context
        val lowerText = fullText.lowercase()
        if (lowerText.contains("phonepe")) {
            paymentApp = if (lowerText.contains("wallet")) "PhonePe Wallet" else "PhonePe"
        } else if (lowerText.contains("google pay") || lowerText.contains("gpay")) {
            paymentApp = "Google Pay"
        } else if (lowerText.contains("paytm")) {
            paymentApp = "Paytm"
        } else if (lowerText.contains("bhim") || lowerText.contains("upi")) {
            paymentApp = "BHIM UPI"
        } else if (lowerText.contains("amazon pay")) {
            paymentApp = "Amazon Pay"
        }

        // 2. Extract Amount using Labels, Context, and Regex
        for (i in lines.indices) {
            val line = lines[i]
            val match = amountRegex.find(line)
            if (match != null && match.groupValues.size > 1) {
                val clean = match.groupValues[1].replace(",", "")
                val parsed = clean.toDoubleOrNull()
                if (parsed != null && parsed > 0.0) {
                    amount = parsed
                    break
                }
            }
            // Check nearby text if label like "Amount" or "Paid" is on current line
            if (line.contains("amount", ignoreCase = true) || line.contains("paid", ignoreCase = true)) {
                // Check current and next line for number
                val numberMatch = fallbackNumberRegex.find(line)
                if (numberMatch != null) {
                    val parsed = numberMatch.value.toDoubleOrNull()
                    if (parsed != null && parsed > 0.0) {
                        amount = parsed
                        break
                    }
                } else if (i + 1 < lines.size) {
                    val nextLineMatch = fallbackNumberRegex.find(lines[i + 1])
                    if (nextLineMatch != null) {
                        val parsed = nextLineMatch.value.toDoubleOrNull()
                        if (parsed != null && parsed > 0.0) {
                            amount = parsed
                            break
                        }
                    }
                }
            }
        }

        if (amount == null) {
            // General fallback search for currency symbol
            for (line in lines) {
                val match = amountRegex.find(line)
                if (match != null && match.groupValues.size > 1) {
                    val clean = match.groupValues[1].replace(",", "")
                    val parsed = clean.toDoubleOrNull()
                    if (parsed != null && parsed > 0.0) {
                        amount = parsed
                        break
                    }
                }
            }
        }

        // 3. Extract Transaction ID / UTR using labels and nearby text
        for (i in lines.indices) {
            val line = lines[i]
            val match = utrLabelRegex.find(line)
            if (match != null && match.groupValues.size > 1) {
                transactionId = match.groupValues[1].trim()
                break
            }
            if (line.contains("Transaction ID", ignoreCase = true) ||
                line.contains("Transaction Id", ignoreCase = true) ||
                line.contains("Transaction reference", ignoreCase = true) ||
                line.contains("Reference number", ignoreCase = true) ||
                line.contains("UTR", ignoreCase = true) ||
                line.contains("UPI transaction ID", ignoreCase = true)) {
                if (i + 1 < lines.size) {
                    val nextLine = lines[i + 1].trim()
                    if (nextLine.length >= 10) {
                        transactionId = nextLine
                        break
                    }
                }
            }
        }

        if (transactionId == null) {
            for (line in lines) {
                val match = standaloneUtrRegex.find(line)
                if (match != null) {
                    transactionId = match.value
                    break
                }
            }
        }

        // 4. Extract Date and Time from text
        for (line in lines) {
            if (time == null) {
                val timeMatch = timeRegex.find(line)
                if (timeMatch != null) {
                    time = timeMatch.value
                }
            }
            if (date == null) {
                val dateMatch = dateRegex.find(line)
                if (dateMatch != null) {
                    date = dateMatch.value
                }
            }
        }

        // 5. Extract Payer and Merchant with labels and context
        for (i in lines.indices) {
            val line = lines[i]
            if (line.contains("Withdrawal from", ignoreCase = true) ||
                line.contains("Paid by", ignoreCase = true) ||
                line.contains("From:", ignoreCase = true) ||
                line.contains("Debited from", ignoreCase = true)) {
                if (i + 1 < lines.size) payer = lines[i + 1].trim()
            }
            if (line.contains("Credited to", ignoreCase = true) ||
                line.contains("Paid to", ignoreCase = true) ||
                line.contains("To:", ignoreCase = true)) {
                if (i + 1 < lines.size) merchant = lines[i + 1].trim()
            }
        }

        val finalAmount = amount ?: 0.0
        val finalTxnId = transactionId ?: "Not detected"
        val finalDate = date ?: "Not detected"
        val finalTime = time ?: "Not detected"
        val finalPayer = payer ?: "Not detected"
        val finalMerchant = merchant ?: "Not detected"

        val verdict = if (finalAmount > 0.0 && finalTxnId != "Not detected") {
            VerificationVerdict.VERIFIED
        } else {
            VerificationVerdict.PENDING
        }

        return PaymentData(
            amount = finalAmount,
            transactionId = finalTxnId,
            paymentApp = paymentApp,
            date = finalDate,
            time = finalTime,
            payer = finalPayer,
            merchant = finalMerchant,
            rawOcrText = rawResult.fullText,
            ocrConfidence = if (rawResult.isSuccess && rawResult.fullText.isNotEmpty()) 0.95f else 0.0f,
            verdict = verdict,
            imagePath = imagePath
        )
    }
}
