package com.example.paycheck.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.paycheck.data.model.PaymentData
import com.example.paycheck.data.model.VerificationVerdict
import com.example.paycheck.ui.theme.*

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun HistoryScreen(
    filter: String,
    onNavigateBack: () -> Unit
) {
    var searchQuery by remember { mutableStateOf("") }
    var selectedFilter by remember { mutableStateOf(filter) }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(text = "$selectedFilter Audit Logs", color = Color.White, fontWeight = FontWeight.Bold) },
                actions = {
                    IconButton(onClick = onNavigateBack) {
                        Icon(Icons.Default.Delete, contentDescription = "Clear", tint = DuplicateRed)
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = SurfaceSlateCard)
            )
        },
        containerColor = DarkSlateBackground
    ) { padding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding)
        ) {
            // Search Bar & Filter Chips
            Surface(
                color = SurfaceSlateCard,
                modifier = Modifier.fillMaxWidth()
            ) {
                Column(modifier = Modifier.padding(16.dp)) {
                    OutlinedTextField(
                        value = searchQuery,
                        onValueChange = { searchQuery = it },
                        modifier = Modifier.fillMaxWidth(),
                        placeholder = { Text("Search by UTR, Name, or Payment App...", color = TextMutedGrey) },
                        leadingIcon = { Icon(Icons.Default.Search, contentDescription = null, tint = Color.Gray) },
                        colors = OutlinedTextFieldDefaults.colors(
                            focusedContainerColor = DarkSlateBackground,
                            unfocusedContainerColor = DarkSlateBackground,
                            focusedTextColor = Color.White,
                            unfocusedTextColor = Color.White
                        ),
                        shape = RoundedCornerShape(10.dp)
                    )

                    Spacer(modifier = Modifier.height(12.dp))

                    LazyRow(
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        items(listOf("ALL", "VERIFIED", "DUPLICATE", "SUSPICIOUS", "PENDING")) { f ->
                            FilterChip(
                                selected = selectedFilter == f,
                                onClick = { selectedFilter = f },
                                label = { Text(f, fontSize = 12.sp) },
                                colors = FilterChipDefaults.filterChipColors(
                                    selectedContainerColor = PrimaryIndigo,
                                    selectedLabelColor = Color.White,
                                    containerColor = DarkSlateBackground,
                                    labelColor = TextMutedGrey
                                )
                            )
                        }
                    }
                }
            }

            // Audit Records List
            val sampleLogs = remember {
                listOf(
                    PaymentData(1, 450.0, "412389012345", "Today, 02:30 PM", "Rahul Kumar", "Kirana Store", "Google Pay", VerificationVerdict.VERIFIED),
                    PaymentData(2, 5000.0, "429182374910", "Today, 01:15 PM", "Vikas Sharma", "Kirana Store", "Paytm", VerificationVerdict.SUSPICIOUS),
                    PaymentData(3, 1200.0, "412389012345", "Today, 03:10 PM", "Amit Verma", "Kirana Store", "PhonePe", VerificationVerdict.DUPLICATE),
                    PaymentData(4, 350.0, "987654321012", "Today, 04:00 PM", "Suresh Patel", "Kirana Store", "BHIM UPI", VerificationVerdict.PENDING)
                )
            }

            val filtered = sampleLogs.filter { log ->
                val matchesQuery = log.transactionId.contains(searchQuery, ignoreCase = true) ||
                        log.senderName.contains(searchQuery, ignoreCase = true) ||
                        log.paymentApp.contains(searchQuery, ignoreCase = true)
                val matchesFilter = when (selectedFilter) {
                    "ALL" -> true
                    "VERIFIED" -> log.verdict == VerificationVerdict.VERIFIED
                    "SUSPICIOUS" -> log.verdict == VerificationVerdict.SUSPICIOUS
                    "DUPLICATE" -> log.verdict == VerificationVerdict.DUPLICATE
                    "PENDING" -> log.verdict == VerificationVerdict.PENDING
                    else -> true
                }
                matchesQuery && matchesFilter
            }

            if (filtered.isEmpty()) {
                Box(
                    modifier = Modifier.fillMaxSize(),
                    contentAlignment = Alignment.Center
                ) {
                    Text("No Verification Logs Found", color = TextMutedGrey, fontWeight = FontWeight.Bold)
                }
            } else {
                LazyColumn(
                    modifier = Modifier.fillMaxSize(),
                    contentPadding = PaddingValues(16.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    items(filtered) { record ->
                        AuditRecordCard(record = record)
                    }
                }
            }
        }
    }
}

@Composable
fun AuditRecordCard(record: PaymentData) {
    val statusColor = when (record.verdict) {
        VerificationVerdict.VERIFIED -> VerifiedGreen
        VerificationVerdict.SUSPICIOUS -> SuspiciousAmber
        VerificationVerdict.PENDING -> PendingYellow
        VerificationVerdict.DUPLICATE, VerificationVerdict.HIGH_RISK -> DuplicateRed
    }

    Card(
        modifier = Modifier
            .fillMaxWidth()
            .border(1.dp, statusColor.copy(alpha = 0.3f), RoundedCornerShape(12.dp)),
        colors = CardDefaults.cardColors(containerColor = SurfaceSlateCard),
        shape = RoundedCornerShape(12.dp)
    ) {
        Row(
            modifier = Modifier.padding(14.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Box(
                modifier = Modifier
                    .size(40.dp)
                    .clip(CircleShape)
                    .background(statusColor.copy(alpha = 0.2f)),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    imageVector = if (record.verdict == VerificationVerdict.VERIFIED) Icons.Default.CheckCircle else Icons.Default.Warning,
                    contentDescription = null,
                    tint = statusColor,
                    modifier = Modifier.size(20.dp)
                )
            }
            Spacer(modifier = Modifier.width(12.dp))
            Column(modifier = Modifier.weight(1f)) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Text(
                        text = "₹ ${record.amount}",
                        style = MaterialTheme.typography.bodyLarge.copy(
                            color = Color.White,
                            fontWeight = FontWeight.Bold,
                            fontSize = 16.sp
                        )
                    )
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(4.dp))
                            .background(statusColor.copy(alpha = 0.15f))
                            .padding(horizontal = 6.dp, vertical = 2.dp)
                    ) {
                        Text(
                            text = record.verdict.displayName,
                            style = TextStyle(
                                color = statusColor,
                                fontWeight = FontWeight.Bold,
                                fontSize = 10.sp
                            )
                        )
                    }
                }
                Spacer(modifier = Modifier.height(4.dp))
                Text(
                    text = "UTR: ${record.transactionId} • ${record.paymentApp}",
                    style = MaterialTheme.typography.labelSmall.copy(color = Color.LightGray, fontSize = 12.sp)
                )
                Text(
                    text = record.timestamp,
                    style = MaterialTheme.typography.labelSmall.copy(color = TextMutedGrey, fontSize = 11.sp)
                )
            }
        }
    }
}
