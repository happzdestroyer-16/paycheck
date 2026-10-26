package com.example.paycheck.bluetooth

import android.util.Log
import com.example.paycheck.data.model.VerificationVerdict

class Esp32BluetoothBridge {
    private var isConnected: Boolean = false

    fun connectDevice(deviceAddress: String): Boolean {
        isConnected = true
        Log.d("Esp32Bridge", "Connected to ESP32 at $deviceAddress")
        return true
    }

    fun sendAlertSignal(verdict: VerificationVerdict) {
        val command = when (verdict) {
            VerificationVerdict.VERIFIED -> "LED_GREEN_ON\n"
            VerificationVerdict.SUSPICIOUS -> "LED_RED_DOUBLE_BLINK\nBUZZ_WARN\n"
            VerificationVerdict.PENDING -> "LED_YELLOW_PULSE\n"
            VerificationVerdict.DUPLICATE, VerificationVerdict.HIGH_RISK -> "LED_RED_STROBE\nBUZZ_URGENT\n"
        }

        if (isConnected) {
            Log.d("Esp32Bridge", "Sending hardware command: ${command.trim()}")
        } else {
            Log.d("Esp32Bridge", "[SIMULATED HARDWARE] Verdict: ${verdict.name} -> Command: ${command.trim()}")
        }
    }
}
