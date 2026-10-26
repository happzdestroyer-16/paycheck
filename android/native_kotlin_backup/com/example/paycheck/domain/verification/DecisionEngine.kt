package com.example.paycheck.domain.verification

import com.example.paycheck.data.model.PaymentData
import com.example.paycheck.data.model.VerificationVerdict
import com.example.paycheck.evidence.EvidenceMatchStatus
import com.example.paycheck.tamper.TamperRiskLevel

data class VerificationResult(
    val verdict: VerificationVerdict,
    val reasons: List<String>
)

class DecisionEngine {
    fun evaluateVerification(
        paymentData: PaymentData,
        tamperRisk: TamperRiskLevel,
        evidenceMatch: EvidenceMatchStatus,
        isDuplicate: Boolean
    ): VerificationResult {
        val reasons = mutableListOf<String>()

        // 1. Duplicate Check
        if (isDuplicate) {
            reasons.add("⚠ Transaction ID or screenshot already redeemed in past scans.")
            reasons.add("✓ Replay attack intercepted.")
            return VerificationResult(VerificationVerdict.DUPLICATE, reasons)
        }

        // 2. Evidence & OCR Completeness Check
        if (evidenceMatch == EvidenceMatchStatus.MISSING || paymentData.transactionId == "Not detected" || paymentData.amount <= 0.0) {
            reasons.add("⚠ Bank settlement evidence missing or unverified.")
            reasons.add("⚠ OCR could not confidently extract amount or transaction ID.")
            return VerificationResult(VerificationVerdict.PENDING, reasons)
        }

        // 3. Evidence Mismatch or High Tamper Risk Check
        if (evidenceMatch == EvidenceMatchStatus.MISMATCHED || tamperRisk == TamperRiskLevel.HIGH_RISK) {
            if (evidenceMatch == EvidenceMatchStatus.MISMATCHED) {
                reasons.add("⚠ Amount mismatch between screenshot and permitted bank evidence.")
            }
            if (tamperRisk == TamperRiskLevel.HIGH_RISK) {
                reasons.add("⚠ High tamper risk: compression anomalies or pixel edits detected.")
            }
            return VerificationResult(VerificationVerdict.SUSPICIOUS, reasons)
        }

        // 4. Low Confidence Evidence Check
        if (evidenceMatch == EvidenceMatchStatus.LOW_CONFIDENCE || tamperRisk == TamperRiskLevel.MEDIUM_RISK) {
            reasons.add("⚠ Evidence match requires additional confirmation.")
            reasons.add("⚠ Moderate tamper risk indicators present.")
            return VerificationResult(VerificationVerdict.PENDING, reasons)
        }

        // 5. VERIFIED (Only when all multi-factor conditions pass)
        reasons.add("✓ Amount matches bank record (₹${paymentData.amount})")
        reasons.add("✓ Transaction ID matches permitted evidence (${paymentData.transactionId})")
        reasons.add("✓ Evidence available and verified")
        reasons.add("✓ No duplicate detected")
        reasons.add("✓ Low tamper risk")

        return VerificationResult(VerificationVerdict.VERIFIED, reasons)
    }

    // Legacy adapter helper
    fun evaluateFinalDecision(data: PaymentData, isDuplicate: Boolean): VerificationVerdict {
        val result = evaluateVerification(
            paymentData = data,
            tamperRisk = if (data.tamperScore >= 0.7f) TamperRiskLevel.HIGH_RISK else if (data.tamperScore >= 0.35f) TamperRiskLevel.MEDIUM_RISK else TamperRiskLevel.LOW_RISK,
            evidenceMatch = if (data.amount > 0.0 && data.transactionId != "Not detected") EvidenceMatchStatus.MATCHED else EvidenceMatchStatus.MISSING,
            isDuplicate = isDuplicate
        )
        return result.verdict
    }
}
