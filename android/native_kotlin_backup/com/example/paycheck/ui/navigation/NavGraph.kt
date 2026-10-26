package com.example.paycheck.ui.navigation

import androidx.compose.runtime.Composable
import androidx.navigation.NavHostController
import androidx.navigation.NavType
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.navArgument
import com.example.paycheck.ui.screens.CameraScanScreen
import com.example.paycheck.ui.screens.DashboardScreen
import com.example.paycheck.ui.screens.HistoryScreen
import com.example.paycheck.ui.screens.ResultScreen
import com.example.paycheck.ui.screens.SettingsScreen
import com.example.paycheck.ui.screens.SplashScreen
import com.example.paycheck.ui.screens.WelcomeScreen

@Composable
fun NavGraph(navController: NavHostController) {
    NavHost(
        navController = navController,
        startDestination = Screen.Splash.route
    ) {
        composable(Screen.Splash.route) {
            SplashScreen(
                onNavigateToWelcome = {
                    navController.navigate(Screen.Welcome.route) {
                        popUpTo(Screen.Splash.route) { inclusive = true }
                    }
                }
            )
        }

        composable(Screen.Welcome.route) {
            WelcomeScreen(
                onGetStarted = {
                    navController.navigate(Screen.Dashboard.route) {
                        popUpTo(Screen.Welcome.route) { inclusive = true }
                    }
                }
            )
        }

        composable(Screen.Dashboard.route) {
            DashboardScreen(
                onNavigateToCamera = { navController.navigate(Screen.CameraScan.route) },
                onNavigateToHistory = { filter -> navController.navigate(Screen.History.createRoute(filter)) },
                onNavigateToSettings = { navController.navigate(Screen.Settings.route) }
            )
        }

        composable(Screen.Settings.route) {
            SettingsScreen(
                onNavigateBack = { navController.popBackStack() }
            )
        }

        composable(
            route = Screen.Result.route,
            arguments = listOf(navArgument("recordId") { type = NavType.LongType })
        ) { backStackEntry ->
            val recordId = backStackEntry.arguments?.getLong("recordId") ?: 0L
            ResultScreen(
                recordId = recordId,
                onNavigateBack = { navController.popBackStack() }
            )
        }

        composable(
            route = Screen.History.route,
            arguments = listOf(navArgument("filter") { type = NavType.StringType })
        ) { backStackEntry ->
            val filter = backStackEntry.arguments?.getString("filter") ?: "ALL"
            HistoryScreen(
                filter = filter,
                onNavigateBack = { navController.popBackStack() }
            )
        }

        composable(Screen.CameraScan.route) {
            CameraScanScreen(
                onImageCaptured = { imagePath ->
                    navController.navigate(Screen.Result.createRoute(1L)) {
                        popUpTo(Screen.Dashboard.route)
                    }
                },
                onNavigateBack = { navController.popBackStack() }
            )
        }
    }
}
