package com.example.paycheck.data.repository

import com.example.paycheck.data.local.TransactionDao
import com.example.paycheck.data.local.TransactionEntity
import com.example.paycheck.data.model.PaymentData
import com.example.paycheck.data.model.VerificationVerdict
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

class TransactionRepository(private val transactionDao: TransactionDao) {
    val allTransactions: Flow<List<PaymentData>> = transactionDao.getAllTransactions().map { entities ->
        entities.map { entity ->
            PaymentData(
                id = entity.id,
                amount = entity.amount,
                transactionId = entity.transactionId,
                paymentApp = entity.paymentApp,
                date = entity.date,
                time = entity.time,
                ocrConfidence = entity.ocrConfidence,
                verdict = VerificationVerdict.valueOf(entity.finalVerdict),
                imagePath = entity.imagePath
            )
        }
    }

    suspend fun processAndSave(data: PaymentData): VerificationVerdict {
        val utr = data.transactionId
        if (utr.isNotEmpty() && utr != "Not detected" && utr != "UNKNOWN") {
            val existing = transactionDao.findByUtr(utr)
            if (existing != null) {
                // Return DUPLICATE and do not save another copy
                return VerificationVerdict.DUPLICATE
            }
        }

        // Save new verified/suspicious/pending record
        val entity = TransactionEntity(
            transactionId = data.transactionId,
            amount = data.amount,
            paymentApp = data.paymentApp,
            date = data.date,
            time = data.time,
            ocrConfidence = data.ocrConfidence,
            tamperRisk = "${data.tamperScore}",
            evidenceStatus = "VERIFIED",
            finalVerdict = data.verdict.name,
            imagePath = data.imagePath
        )
        transactionDao.insertTransaction(entity)
        return data.verdict
    }

    suspend fun clearAll() {
        transactionDao.deleteAll()
    }
}
