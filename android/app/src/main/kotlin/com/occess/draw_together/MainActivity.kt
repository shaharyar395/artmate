package com.occess.draw_together

import android.content.Context
import android.telephony.TelephonyManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sketchmate/region")
            .setMethodCallHandler { call, result ->
                if (call.method != "hints") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val tm = getSystemService(Context.TELEPHONY_SERVICE) as? TelephonyManager
                result.success(
                    mapOf(
                        "timezone" to TimeZone.getDefault().id,
                        "sim" to (tm?.simCountryIso ?: "").uppercase(),
                        "network" to (tm?.networkCountryIso ?: "").uppercase(),
                    )
                )
            }
    }
}
