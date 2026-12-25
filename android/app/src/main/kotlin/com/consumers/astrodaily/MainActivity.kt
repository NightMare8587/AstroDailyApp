package com.consumers.astrodaily

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.os.Build
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private var quickAskChannel: MethodChannel? = null
    private var dhruvPushChannel: MethodChannel? = null

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.action == DhruvMessagingService.OPEN) dhruvPushChannel?.invokeMethod("actionAvailable", null)
        if (intent.action == QuickAskNotification.OPEN) quickAskChannel?.invokeMethod("actionAvailable", null)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        quickAskChannel?.setMethodCallHandler(null)
        quickAskChannel = null
        dhruvPushChannel?.setMethodCallHandler(null)
        dhruvPushChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val quickAsk = QuickAskNotification(applicationContext)
        quickAskChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "astrodaily/quick_ask").also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "prepare" -> result.success(quickAsk.prepare(
                        requireNotNull(call.argument<String>("owner")),
                        requireNotNull(call.argument<String>("lang")),
                        requireNotNull(call.argument<String>("baseUrl")),
                        call.argument<Boolean>("reopen") == true,
                        call.argument<Boolean>("clearCap") == true
                    ))
                    "install" -> {
                        quickAsk.install(
                            requireNotNull(call.argument<String>("owner")),
                            requireNotNull(call.argument<String>("token")),
                            requireNotNull(call.argument<Number>("expiresAt")).toLong()
                        )
                        result.success(null)
                    }
                    "clear" -> {
                        quickAsk.clear(call.argument<String>("analyticsOwner"))
                        result.success(null)
                    }
                    "takeAnalytics" -> result.success(
                        quickAsk.takeAnalytics(requireNotNull(call.argument<String>("owner")))
                    )
                    "takeAction" -> {
                        val action = intent.takeIf { it.action == QuickAskNotification.OPEN }
                            ?.getStringExtra(QuickAskNotification.DESTINATION)
                        if (action != null) {
                            setIntent(Intent(intent).apply {
                                setAction(Intent.ACTION_MAIN)
                                removeExtra(QuickAskNotification.DESTINATION)
                            })
                        }
                        result.success(action?.takeIf { it in setOf("premium", "ask", "birth") })
                    }
                    else -> result.notImplemented()
                }
            }
        }
        dhruvPushChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "astrodaily/dhruv_push").also { channel ->
            channel.setMethodCallHandler { call, result ->
                if (call.method == "takeAction") {
                    val opened = intent.takeIf { it.action == DhruvMessagingService.OPEN }
                    val data = opened?.let { notification ->
                        DhruvMessagingService.TAP_FIELDS.mapNotNull { field ->
                            notification.getStringExtra(field)?.let { field to it }
                        }.toMap()
                    }
                    if (opened != null) {
                        setIntent(Intent(Intent.ACTION_MAIN).setClass(this, MainActivity::class.java))
                    }
                    result.success(data)
                } else {
                    result.notImplemented()
                }
            }
        }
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
