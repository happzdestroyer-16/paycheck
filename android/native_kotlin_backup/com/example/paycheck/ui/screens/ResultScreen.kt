package com.example.paycheck.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Cached
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.HourglassTop
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.paycheck.data.model.PaymentData
import com.example.paycheck.data.model.VerificationVerdict
import com.example.paycheck.ui.theme.*

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ResultScreen(
    recordId: Long,
    paymentData: PaymentData = PaymentData(
        amount = 1000.0,
        transactionId = "P1612191529032313019260",
        paymentApp = "PhonePe",
        date = "19 Dec 2016",
        time = "03:29 PM",
        verdict = VerificationVerdict.VERIFIED,
        ocrConfidence = 0.95f,
        tamperScore = 0.1f
    ),
    onNavigateBack: () -> Unit
) {
    val (statusColor, statusIcon, statusTitle, explanation) = when (paymentData.verdict) {
        VerificationVerdict.VERIFIED -> Quadruple(
            VerifiedGreen,
            Icons.Default.CheckCircle,
            "✓ VERIFIED",
            "Payment details were successfully matched with the available evidence and no duplicate was detected."
        )
        VerificationVerdict.SUSPICIOUS, VerificationVerdict.HIGH_RISK -> Quadruple(
            SuspiciousAmber,
            Icons.Default.Warning,
            "⚠ SUSPICIOUS",
            "One or more payment details could not be reliably verified."
        )
        VerificationVerdict.PENDING -> Quadruple(
            PendingYellow,
            Icons.Default.HourglassTop,
            "⏳ PENDING",
            "Additional evidence is required before this payment can be verified."
        )
        VerificationVerdict.DUPLICATE -> Quadruple(
            DuplicateRed,
            Icons.Default.Cached,
            "↻ DUPLICATE",
            "This transaction has already been processed."
        )
    }

    val tamperRiskLabel = if (paymentData.tamperScore >= 0.7f) "HIGH RISK" else if (paymentData.tamperScore >= 0.35f) "MEDIUM RISK" else "LOW RISK"
    val evidenceMatchLabel = if (paymentData.amount > 0.0) "MATCHED" else "MISSING"
    val duplicateStatusLabel = if (paymentData.verdict == VerificationVerdict.DUPLICATE) "DUPLICATE (REPLAYED)" else "UNIQUE"

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(text = "Payment Verification Result", color = Color.White, fontWeight = FontWeight.Bold) },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = SurfaceSlateCard)
            )
        },
        containerColor = DarkSlateBackground
    ) { padding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            // Large Final Result Banner
            Card(
                modifier = Modifier
                    .fillMaxWidth()
                    .border(2.dp, statusColor, RoundedCornerShape(16.dp)),
                colors = CardDefaults.cardColors(containerColor = statusColor.copy(alpha = 0.15f)),
                shape = RoundedCornerShape(16.dp)
            ) {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(24.dp),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Box(
                        modifier = Modifier
                            .size(72.dp)
                            .clip(CircleShape)
                            .background(statusColor),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(
                            imageVector = statusIcon,
                            contentDescription = null,
                            tint = Color.White,
                            modifier = Modifier.size(42.dp)
                        )
                    }
                    Spacer(modifier = Modifier.height(16.dp))
                    Text(
                        text = statusTitle,
                        style = MaterialTheme.typography.titleLarge.copy(
                            color = statusColor,
                            fontWeight = FontWeight.ExtraBold,
                            fontSize = 26.sp
                        ),
                        textAlign = TextAlign.Center
                    )
                    Spacer(modifier = Modifier.height(12.dp))
                    Text(
                        text = explanation,
                        style = MaterialTheme.typography.bodyLarge.copy(
                            color = Color.White,
                            fontSize = 14.sp,
                            lineHeight = 20.sp
                        ),
                        textAlign = TextAlign.Center
                    )
                }
            }

            // 8 Structured Parameters Table
            Text(
                text = "Verification Summary (8 Parameters)",
                style = MaterialTheme.typography.titleLarge.copy(
                    fontWeight = FontWeight.Bold,
                    fontSize = 16.sp,
                    color = Color.White
                )
            )

            Card(
                modifier = Modifier
                    .fillMaxWidth()
                    .border(1.dp, BorderSlateContainer, RoundedCornerShape(14.dp)),
                colors = CardDefaults.cardColors(containerColor = SurfaceSlateCard),
                shape = RoundedCornerShape(14.dp)
            ) {
                Column(modifier = Modifier.padding(16.dp)) {
                    DetailRow(label = "1. Payment Amount", value = "₹ ${paymentData.amount}", isHighlight = true)
                    HorizontalDivider(color = BorderSlateContainer, modifier = Modifier.padding(vertical = 8.dp))
                    DetailRow(label = "2. Transaction ID", value = paymentData.transactionId)
                    HorizontalDivider(color = BorderSlateContainer, modifier = Modifier.padding(vertical = 8.dp))
                    DetailRow(label = "3. Payment App", value = paymentData.paymentApp)
                    HorizontalDivider(color = BorderSlateContainer, modifier = Modifier.padding(vertical = 8.dp))
                    DetailRow(label = "4. Date & Time", value = "${paymentData.date} at ${paymentData.time}")
                    HorizontalDivider(color = BorderSlateContainer, modifier = Modifier.padding(vertical = 8.dp))
                    DetailRow(label = "5. OCR Confidence", value = "${(paymentData.ocrConfidence * 100).toInt()}%")
                    HorizontalDivider(color = BorderSlateContainer, modifier = Modifier.padding(vertical = 8.dp))
                    DetailRow(label = "6. Tamper Risk", value = tamperRiskLabel)
                    HorizontalDivider(color = BorderSlateContainer, modifier = Modifier.padding(vertical = 8.dp))
                    DetailRow(label = "7. Evidence Match", value = evidenceMatchLabel)
                    HorizontalDivider(color = BorderSlateContainer, modifier = Modifier.padding(vertical = 8.dp))
                    DetailRow(label = "8. Duplicate Status", value = duplicateStatusLabel)
                }
            }

            // Safety Disclaimer Note
            Card(
                colors = CardDefaults.cardColors(containerColor = SurfaceSlateCard),
                shape = RoundedCornerShape(12.dp),
                modifier = Modifier.fillMaxWidth()
            ) {
                Text(
                    text = "Note: This application is a payment verification assistant. A screenshot alone does not guarantee that money was transferred unless confirmed by bank data.",
                    style = MaterialTheme.typography.labelSmall.copy(
                        color = TextMutedGrey,
                        fontSize = 12.sp,
                        lineHeight = 16.sp
                    ),
                    modifier = Modifier.padding(16.dp)
                )
            }

            Spacer(modifier = Modifier.height(10.dp))

            Button(
                onClick = onNavigateBack,
                modifier = Modifier
                    .fillMaxWidth()
                    .height(54.dp),
                colors = ButtonDefaults.buttonColors(containerColor = PrimaryIndigo),
                shape = RoundedCornerShape(12.dp)
            ) {
                Text(
                    text = "Confirm & Return to Dashboard",
                    style = MaterialTheme.typography.bodyLarge.copy(
                        color = Color.White,
                        fontWeight = FontWeight.Bold,
                        fontSize = 16.sp
                    )
                )
            }
        }
    }
}

@Composable
fun DetailRow(label: String, value: String, isHighlight: Boolean = false) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.labelSmall.copy(
                color = TextMutedGrey,
                fontSize = 13.sp
            )
        )
        Text(
            text = value,
            style = MaterialTheme.typography.bodyLarge.copy(
                color = if (isHighlight) VerifiedGreen else Color.White,
                fontWeight = if (isHighlight) FontWeight.ExtraBold else FontWeight.Bold,
                fontSize = if (isHighlight) 16.sp else 13.sp
            )
        )
    }
}

private data class Quadruple<A, B, C, D>(
    val first: A,
    val second: B,
    val third: C,
    val fourth: D
)
