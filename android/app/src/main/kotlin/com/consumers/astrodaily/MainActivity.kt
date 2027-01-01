package com.consumers.astrodaily

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.os.Build
import android.telephony.TelephonyManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private var quickAskChannel: MethodChannel? = null
    private var dhruvPushChannel: MethodChannel? = null
    private var voiceChannel: MethodChannel? = null
    private var dhruvVoice: DhruvVoice? = null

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
        voiceChannel?.setMethodCallHandler(null)
        voiceChannel = null
        dhruvVoice?.dispose()
        dhruvVoice = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        if (dhruvVoice?.onRequestPermissionsResult(requestCode, grantResults) == true) return
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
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
        voiceChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "astrodaily/voice").also { channel ->
            val voice = DhruvVoice(this, channel)
            dhruvVoice = voice
            channel.setMethodCallHandler { call, result -> voice.onMethodCall(call, result) }
        }
        // The countries of the network the phone is on and of its SIM, in small letters, null or empty when unknown. No permission needed.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "astrodaily/phone_country").setMethodCallHandler { call, result ->
            if (call.method == "get") {
                val phone = getSystemService(TELEPHONY_SERVICE) as? TelephonyManager
                // A device without a SIM slot may refuse to answer.
                val network = runCatching { phone?.networkCountryIso }.getOrNull()
                val sim = runCatching { phone?.simCountryIso }.getOrNull()
                result.success(listOf(network, sim))
            } else {
                result.notImplemented()
            }
        }
        // The home-screen widgets, by id: which are placed, and "add this one", where the system asks where to put it.
        val widgets = mapOf("colour" to ColourWidgetProvider::class.java, "day" to DayWidgetProvider::class.java, "planets" to PlanetWidgetProvider::class.java)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "astrodaily/widget_pin").setMethodCallHandler { call, result ->
            val manager = AppWidgetManager.getInstance(applicationContext)
            val supported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && manager.isRequestPinAppWidgetSupported
            when (call.method) {
                "isSupported" -> result.success(supported)
                "request" -> {
                    val widget = widgets[call.argument<String>("widget")]
                    if (!supported || widget == null) {
                        result.success(false)
                    } else {
                        // Some launchers throw instead of saying no.
                        result.success(runCatching {
                            manager.requestPinAppWidget(ComponentName(applicationContext, widget), null, null)
                        }.getOrDefault(false))
                    }
                }
                // How many of this one are on a home screen. Null when the phone cannot say.
                "count" -> result.success(widgets[call.argument<String>("widget")]?.let {
                    runCatching { manager.getAppWidgetIds(ComponentName(applicationContext, it)).size }.getOrNull()
                })
                "placed" -> result.success(widgets.filterValues {
                    manager.getAppWidgetIds(ComponentName(applicationContext, it)).isNotEmpty()
                }.keys.toList())
                else -> result.notImplemented()
            }
        }
    }
}
