package com.warren.sigacompanion

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Opens another app by its package name. Used by wallet_service.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.warren.sigacompanion/apps")
            .setMethodCallHandler { call, result ->
                if (call.method != "open") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val intent = packageManager.getLaunchIntentForPackage(call.arguments as String)
                if (intent != null) startActivity(intent)
                result.success(intent != null)
            }
    }
}
