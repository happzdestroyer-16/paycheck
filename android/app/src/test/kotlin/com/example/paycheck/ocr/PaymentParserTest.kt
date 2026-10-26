package com.example.paycheck.ocr

import org.junit.Assert.assertEquals
import org.junit.Test

class PaymentParserTest {
    private val parser = PaymentParser()

    @Test
    fun testPhonePeScreenshot() {
        val rawText = "Transaction Successful\n03:29 PM on 19 Dec 2016\nTransaction ID\nP1612191529032313019260\n₹1000\nWithdrawal from\nPhonePe Wallet"
        val result = OcrRawResult(fullText = rawText, lines = rawText.split("\n"), isSuccess = true)
        val data = parser.parse(result, "test_phonepe.jpg")

        assertEquals(1000.0, data.amount, 0.01)
        assertEquals("P1612191529032313019260", data.transactionId)
        assertEquals("PhonePe Wallet", data.paymentApp)
        assertEquals("19 Dec 2016", data.date)
        assertEquals("03:29 PM", data.time)
    }

    @Test
    fun testGooglePayScreenshot() {
        val rawText = "Payment successful\n₹500.00\nPaid to Merchant Store\nUPI transaction ID: 412389012345\n14:30, 29 Mar 2026"
        val result = OcrRawResult(fullText = rawText, lines = rawText.split("\n"), isSuccess = true)
        val data = parser.parse(result, "test_gpay.jpg")

        assertEquals(500.0, data.amount, 0.01)
        assertEquals("412389012345", data.transactionId)
        assertEquals("Google Pay", data.paymentApp)
        assertEquals("29 Mar 2026", data.date)
        assertEquals("14:30", data.time)
    }

    @Test
    fun testGenericUpiScreenshot() {
        val rawText = "Transfer Completed\nAmount: INR 1,250.50\nUTR: 123456789012\nDate: 26/09/2026"
        val result = OcrRawResult(fullText = rawText, lines = rawText.split("\n"), isSuccess = true)
        val data = parser.parse(result, "test_upi.jpg")

        assertEquals(1250.50, data.amount, 0.01)
        assertEquals("123456789012", data.transactionId)
        assertEquals("BHIM UPI", data.paymentApp)
    }

    @Test
    fun testBlurryScreenshot() {
        val rawText = "Unreadable blurry image artifacts"
        val result = OcrRawResult(fullText = rawText, lines = rawText.split("\n"), isSuccess = true)
        val data = parser.parse(result, "test_blurry.jpg")

        assertEquals(0.0, data.amount, 0.01)
        assertEquals("Not detected", data.transactionId)
    }

    @Test
    fun testMissingTransactionId() {
        val rawText = "Paid successfully\n₹750\nTo Merchant Store"
        val result = OcrRawResult(fullText = rawText, lines = rawText.split("\n"), isSuccess = true)
        val data = parser.parse(result, "test_notxn.jpg")

        assertEquals(750.0, data.amount, 0.01)
        assertEquals("Not detected", data.transactionId)
    }

    @Test
    fun testMissingAmount() {
        val rawText = "Transaction reference\nP1612191529032313019260\nSuccessful transfer"
        val result = OcrRawResult(fullText = rawText, lines = rawText.split("\n"), isSuccess = true)
        val data = parser.parse(result, "test_noamount.jpg")

        assertEquals(0.0, data.amount, 0.01)
        assertEquals("P1612191529032313019260", data.transactionId)
    }
}
