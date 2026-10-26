package com.example.paycheck.data.local

import androidx.room.Entity
import androidx.room.PrimaryKey

@Entity(tableName = "transactions")
data class TransactionEntity(
    @PrimaryKey(autoGenerate = true)
    val id: Long = 0,
    val transactionId: String,
    val amount: Double,
    val paymentApp: String,
    val date: String,
    val time: String,
    val ocrConfidence: Float,
    val tamperRisk: String,
    val evidenceStatus: String,
    val finalVerdict: String,
    val verificationTimestamp: Long = System.currentTimeMillis(),
    val imagePath: String
)
