package com.example.paycheck.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowBack
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.paycheck.ui.theme.DarkSlateBackground
import com.example.paycheck.ui.theme.PrimaryIndigo
import com.example.paycheck.ui.theme.SurfaceSlateCard
import com.example.paycheck.ui.theme.TextMutedGrey

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsScreen(
    onNavigateBack: () -> Unit
) {
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Merchant Settings", color = Color.White, fontWeight = FontWeight.Bold) },
                navigationIcon = {
                    IconButton(onClick = onNavigateBack) {
                        Icon(Icons.Default.ArrowBack, contentDescription = "Back", tint = Color.White)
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
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            Card(
                colors = CardDefaults.cardColors(containerColor = SurfaceSlateCard),
                shape = RoundedCornerShape(12.dp),
                modifier = Modifier.fillMaxWidth()
            ) {
                Column(modifier = Modifier.padding(16.dp)) {
                    Text(
                        text = "Store Profile",
                        style = MaterialTheme.typography.titleLarge.copy(color = Color.White, fontSize = 16.sp)
                    )
                    Spacer(modifier = Modifier.height(8.dp))
                    Text(
                        text = "Store Name: Lakshmi Kirana Store\nMerchant ID: MRCH-882194\nCounter Terminal: Terminal #1",
                        style = MaterialTheme.typography.bodyLarge.copy(color = TextMutedGrey, fontSize = 13.sp, lineHeight = 18.sp)
                    )
                }
            }

            Card(
                colors = CardDefaults.cardColors(containerColor = SurfaceSlateCard),
                shape = RoundedCornerShape(12.dp),
                modifier = Modifier.fillMaxWidth()
            ) {
                Column(modifier = Modifier.padding(16.dp)) {
                    Text(
                        text = "Zero-Credential Privacy Policy",
                        style = MaterialTheme.typography.titleLarge.copy(color = Color.White, fontSize = 16.sp)
                    )
                    Spacer(modifier = Modifier.height(8.dp))
                    Text(
                        text = "PayCheck 2.0 never requests, stores, or logs UPI PINs, banking passwords, or OTPs. Only transaction amount and reference IDs are analyzed.",
                        style = MaterialTheme.typography.bodyLarge.copy(color = TextMutedGrey, fontSize = 13.sp, lineHeight = 18.sp)
                    )
                }
            }
        }
    }
}
