package com.example.paycheck.ui.viewmodel

import android.content.Context
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.example.paycheck.data.model.PaymentData
import com.example.paycheck.data.repository.VerificationRepository
import com.example.paycheck.domain.verification.DecisionEngine
import com.example.paycheck.ocr.MlKitOcrService
import com.example.paycheck.ocr.PaymentParser
import com.example.paycheck.tamper.TamperAnalyzer
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

class VerificationViewModel(
    private val repository: VerificationRepository
) : ViewModel() {

    private val ocrService = MlKitOcrService()
    private val paymentParser = PaymentParser()
    private val tamperAnalyzer = TamperAnalyzer()
    private val decisionEngine = DecisionEngine()

    private val _uiState = MutableStateFlow<VerificationUiState>(VerificationUiState.Idle)
    val uiState: StateFlow<VerificationUiState> = _uiState.asStateFlow()

    private val _rawOcrText = MutableStateFlow<String>("")
    val rawOcrText: StateFlow<String> = _rawOcrText.asStateFlow()

    fun verifyImage(context: Context, imagePath: String) {
        viewModelScope.launch {
            _uiState.value = VerificationUiState.Loading("Reading payment details...")
            try {
                // 1. ML Kit OCR Extraction
                val rawOcr = ocrService.processImageFile(context, imagePath)
                _rawOcrText.value = rawOcr.fullText

                if (!rawOcr.isSuccess || rawOcr.fullText.trim().isEmpty()) {
                    _uiState.value = VerificationUiState.Error("Could not reliably read this payment screenshot.")
                    return@launch
                }

                // 2. Strict Payment Parser
                val parsedData = paymentParser.parse(rawOcr, imagePath)

                // 3. Tamper Analysis
                val tamperResult = tamperAnalyzer.analyze(imagePath)

                val updatedData = parsedData.copy(
                    tamperScore = tamperResult.tamperScore,
                    tamperReasons = tamperResult.tamperReasons
                )

                // 4. Duplicate Check
                val isDuplicate = repository.checkDuplicate(updatedData.transactionId)

                // 5. Decision Engine
                val finalVerdict = decisionEngine.evaluateFinalDecision(updatedData, isDuplicate)

                val finalData = updatedData.copy(verdict = finalVerdict)

                // 6. Save Record
                repository.saveTransaction(finalData)

                _uiState.value = VerificationUiState.Success(finalData)
            } catch (e: Exception) {
                _uiState.value = VerificationUiState.Error("Could not reliably read this payment screenshot.")
            }
        }
    }
}

sealed class VerificationUiState {
    object Idle : VerificationUiState()
    data class Loading(val message: String) : VerificationUiState()
    data class Success(val paymentData: PaymentData) : VerificationUiState()
    data class Error(val message: String) : VerificationUiState()
}
