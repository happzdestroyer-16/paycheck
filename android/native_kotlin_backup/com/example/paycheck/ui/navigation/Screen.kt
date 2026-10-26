package com.example.paycheck.ui.navigation

sealed class Screen(val route: String) {
    object Splash : Screen("splash")
    object Welcome : Screen("welcome")
    object Dashboard : Screen("dashboard")
    object Settings : Screen("settings")
    object Result : Screen("result/{recordId}") {
        fun createRoute(recordId: Long) = "result/$recordId"
    }
    object History : Screen("history/{filter}") {
        fun createRoute(filter: String) = "history/$filter"
    }
    object CameraScan : Screen("camera_scan")
}
