package com.deltoid.deltoid

import android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The wake-up alarm rings from inside the app, so its page asks for the screen to stay on.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "deltoid/alarm").setMethodCallHandler { call, result ->
            if (call.method != "awake") return@setMethodCallHandler result.notImplemented()
            if (call.arguments == true) window.addFlags(FLAG_KEEP_SCREEN_ON) else window.clearFlags(FLAG_KEEP_SCREEN_ON)
            result.success(null)
        }
    }
}
