package com.consumers.astrodaily

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The app sends the day card as a PNG with the date it is for; keep it and redraw the widgets.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "astrodaily/widget").setMethodCallHandler { call, result ->
            when (call.method) {
                "update" -> {
                    val png = call.argument<ByteArray>("png")
                    val date = call.argument<String>("date")
                    if (png == null || date == null) {
                        result.error("bad_args", "png and date are required", null)
                    } else {
                        try {
                            File(filesDir, DayWidgetProvider.FILE).writeBytes(png)
                            getSharedPreferences(DayWidgetProvider.PREFS, MODE_PRIVATE).edit().putString("date", date).apply()
                            DayWidgetProvider.refreshAll(applicationContext)
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("write_failed", e.message, null)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
