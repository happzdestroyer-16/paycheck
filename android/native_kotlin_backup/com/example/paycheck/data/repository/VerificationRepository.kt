package com.example.paycheck.data.repository

import com.example.paycheck.data.local.TransactionDao
import com.example.paycheck.data.local.TransactionEntity
import com.example.paycheck.data.model.PaymentData
import com.example.paycheck.data.model.VerificationVerdict
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

class VerificationRepository(private val transactionDao: TransactionDao) {
    val allTransactions: Flow<List<PaymentData>> = transactionDao.getAllTransactions().map { entities ->
        entities.map { entity ->
            PaymentData(
                id = entity.id,
                amount = entity.amount,
                transactionId = entity.transactionId,
                timestamp = entity.timestamp,
                senderName = entity.senderName,
                recipientName = entity.recipientName,
                paymentApp = entity.paymentApp,
                verdict = VerificationVerdict.valueOf(entity.verdict),
                tamperScore = entity.tamperScore,
                imagePath = entity.imagePath
            )
        }
    }

    suspend fun checkDuplicate(utr: String): Boolean {
        if (utr == "NOT_DETECTED" || utr.isEmpty()) return false
        val existing = transactionDao.findByUtr(utr)
        return existing != null
    }

    suspend fun saveTransaction(data: PaymentData): Long {
        val entity = TransactionEntity(
            transactionId = data.transactionId,
            amount = data.amount,
            timestamp = data.timestamp,
            senderName = data.senderName,
            recipientName = data.recipientName,
            paymentApp = data.paymentApp,
            verdict = data.verdict.name,
            tamperScore = data.tamperScore,
            imagePath = data.imagePath
        )
        return transactionDao.insertTransaction(entity)
    }
}
