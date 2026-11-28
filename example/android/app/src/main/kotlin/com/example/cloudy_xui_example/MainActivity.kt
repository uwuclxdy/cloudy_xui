package com.example.cloudy_xui_example

import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The API level the app reads once a copy is made: Android 13 and
        // later confirm a copy themselves, so the app adds no toast there.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "cloudy_xui_example/android",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "apiLevel" -> result.success(Build.VERSION.SDK_INT)
                else -> result.notImplemented()
            }
        }
    }
}
