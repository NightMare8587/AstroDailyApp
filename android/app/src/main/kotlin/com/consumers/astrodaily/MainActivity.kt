package com.consumers.astrodaily

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.os.Build
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // "Add the widget to the home screen" from inside the app: the system asks the person where to put it.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "astrodaily/widget_pin").setMethodCallHandler { call, result ->
            val manager = AppWidgetManager.getInstance(applicationContext)
            val supported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && manager.isRequestPinAppWidgetSupported
            when (call.method) {
                "isSupported" -> result.success(supported)
                "request" -> {
                    if (!supported) {
                        result.success(false)
                    } else {
                        val provider = ComponentName(applicationContext, DayWidgetProvider::class.java)
                        result.success(manager.requestPinAppWidget(provider, null, null))
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
