package com.example.paycheck.evidence

import com.example.paycheck.data.model.PaymentData

enum class EvidenceMatchStatus(val displayName: String) {
    MATCHED("MATCHED"),
    MISMATCHED("MISMATCHED"),
    MISSING("MISSING"),
    LOW_CONFIDENCE("LOW_CONFIDENCE")
}

data class EvidenceMatchResult(
    val status: EvidenceMatchStatus,
    val reasons: List<String>
)

class PaymentEvidenceMatcher {
    // Permitted bank evidence store simulation (manual/demo evidence input)
    private val permittedEvidenceStore = mutableListOf<PaymentData>(
        PaymentData(amount = 1000.0, transactionId = "P1612191529032313019260", date = "19 Dec 2016", time = "03:29 PM")
    )

    fun match(ocrData: PaymentData): EvidenceMatchResult {
        if (ocrData.transactionId == "Not detected" || ocrData.amount <= 0.0) {
            return EvidenceMatchResult(
                status = EvidenceMatchStatus.MISSING,
                reasons = listOf("✗ Bank settlement evidence missing or unverified.")
            )
        }

        // Search in permitted evidence store
        val matchedEvidence = permittedEvidenceStore.find { it.transactionId == ocrData.transactionId }

        if (matchedEvidence != null) {
            if (matchedEvidence.amount == ocrData.amount) {
                return EvidenceMatchResult(
                    status = EvidenceMatchStatus.MATCHED,
                    reasons = listOf(
                        "✓ Amount matches bank record (₹${ocrData.amount})",
                        "✓ Transaction ID matches permitted evidence (${ocrData.transactionId})"
                    )
                )
            } else {
                return EvidenceMatchResult(
                    status = EvidenceMatchStatus.MISMATCHED,
                    reasons = listOf("⚠ Amount mismatch: Screenshot claims ₹${ocrData.amount}, but bank record shows ₹${matchedEvidence.amount}")
                )
            }
        }

        // If UTR not found in permitted store, check if amount is present as general evidence
        return EvidenceMatchResult(
            status = EvidenceMatchStatus.LOW_CONFIDENCE,
            reasons = listOf("⚠ Transaction ID not found in current permitted bank evidence stream. Awaiting settlement confirmation.")
        )
    }

    fun addPermittedEvidence(evidence: PaymentData) {
        permittedEvidenceStore.add(evidence)
    }
}
