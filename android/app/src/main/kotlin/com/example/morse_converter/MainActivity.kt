package com.example.morse_converter

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var output: MorseOutput? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        output = MorseOutput(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun onResume() {
        super.onResume()
        output?.setActivityResumed(true)
    }

    override fun onPause() {
        output?.setActivityResumed(false)
        super.onPause()
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        output?.dispose()
        output = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
