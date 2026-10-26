package com.example.paycheck

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.navigation.compose.rememberNavController
import com.example.paycheck.ui.navigation.NavGraph
import com.example.paycheck.ui.theme.PayCheckTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            PayCheckTheme {
                val navController = rememberNavController()
                NavGraph(navController = navController)
            }
        }
    }
}
