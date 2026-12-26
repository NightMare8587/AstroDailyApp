package com.consumers.astrodaily

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class DhruvVoice(
    private val activity: Activity,
    private val channel: MethodChannel
) {
    companion object {
        const val PERMISSION_REQUEST_CODE = 7102
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var recognizer: SpeechRecognizer? = null
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var ttsInitializing = false
    private var pendingSpeak: Triple<String, String, Pair<String, MethodChannel.Result>>? = null
    private var pendingMicResult: MethodChannel.Result? = null
    private var pendingMicLocale: String? = null
    private var listenSessionId: Int = 0

    fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "startListening" -> {
                val locale = call.argument<String>("locale") ?: "en-IN"
                startListening(locale, result)
            }
            "stopListening" -> {
                recognizer?.stopListening()
                result.success(null)
            }
            "cancelListening" -> {
                listenSessionId += 1
                recognizer?.cancel()
                recognizer?.destroy()
                recognizer = null
                result.success(null)
            }
            "speak" -> {
                val text = call.argument<String>("text") ?: ""
                val locale = call.argument<String>("locale") ?: "en-IN"
                val id = call.argument<String>("id") ?: "utterance"
                speak(text, locale, id, result)
            }
            "stopSpeaking" -> {
                tts?.stop()
                pendingSpeak = null
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != PERMISSION_REQUEST_CODE) return false
        val pending = pendingMicResult ?: return true
        val locale = pendingMicLocale ?: "en-IN"
        pendingMicResult = null
        pendingMicLocale = null
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (!granted) {
            pending.success("denied")
            return true
        }
        beginListening(locale, pending)
        return true
    }

    private fun startListening(locale: String, result: MethodChannel.Result) {
        if (!SpeechRecognizer.isRecognitionAvailable(activity)) {
            result.success("unavailable")
            return
        }
        val granted = ContextCompat.checkSelfPermission(activity, Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
        if (!granted) {
            pendingMicResult?.success("error")
            pendingMicResult = result
            pendingMicLocale = locale
            ActivityCompat.requestPermissions(
                activity,
                arrayOf(Manifest.permission.RECORD_AUDIO),
                PERMISSION_REQUEST_CODE
            )
            return
        }
        beginListening(locale, result)
    }

    private fun beginListening(locale: String, result: MethodChannel.Result) {
        val sessionId = ++listenSessionId
        try {
            recognizer?.cancel()
            recognizer?.destroy()
            val sr = SpeechRecognizer.createSpeechRecognizer(activity)
            recognizer = sr
            sr.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) {}
                override fun onBeginningOfSpeech() {}
                override fun onRmsChanged(rmsdB: Float) {}
                override fun onBufferReceived(buffer: ByteArray?) {}
                override fun onEndOfSpeech() {}
                override fun onEvent(eventType: Int, params: Bundle?) {}

                override fun onPartialResults(partialResults: Bundle?) {
                    if (sessionId != listenSessionId) return
                    val text = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()
                    if (!text.isNullOrEmpty()) {
                        channel.invokeMethod("speechResult", mapOf("text" to text, "final" to false))
                    }
                }

                override fun onResults(results: Bundle?) {
                    if (sessionId != listenSessionId) return
                    val text = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull() ?: ""
                    channel.invokeMethod("speechResult", mapOf("text" to text, "final" to true))
                }

                override fun onError(error: Int) {
                    if (sessionId != listenSessionId) return
                    val status = when (error) {
                        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "denied"
                        SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED,
                        SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE -> "unavailable"
                        SpeechRecognizer.ERROR_NO_MATCH,
                        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "idle"
                        else -> "error"
                    }
                    channel.invokeMethod("speechStatus", mapOf("status" to status))
                }
            })
            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            }
            sr.startListening(intent)
            result.success("listening")
        } catch (_: SecurityException) {
            result.success("denied")
        } catch (_: Exception) {
            result.success("unavailable")
        }
    }

    private fun speak(text: String, locale: String, id: String, result: MethodChannel.Result) {
        if (ttsReady && tts != null) {
            performSpeak(tts!!, text, locale, id, result)
            return
        }
        pendingSpeak?.second?.let {
            pendingSpeak?.third?.second?.success("error")
        }
        pendingSpeak = Triple(text, locale, id to result)
        if (!ttsInitializing) {
            ttsInitializing = true
            tts = TextToSpeech(activity.applicationContext) { status ->
                mainHandler.post {
                    ttsInitializing = false
                    ttsReady = status == TextToSpeech.SUCCESS
                    val pending = pendingSpeak
                    pendingSpeak = null
                    if (pending != null) {
                        val (pText, pLocale, pair) = pending
                        val (pId, pRes) = pair
                        val engine = tts
                        if (ttsReady && engine != null) {
                            performSpeak(engine, pText, pLocale, pId, pRes)
                        } else {
                            pRes.success("unavailable")
                        }
                    }
                }
            }
        }
    }

    private fun performSpeak(
        engine: TextToSpeech,
        text: String,
        locale: String,
        id: String,
        result: MethodChannel.Result
    ) {
        var langResult = engine.setLanguage(Locale.forLanguageTag(locale))
        if (langResult == TextToSpeech.LANG_MISSING_DATA || langResult == TextToSpeech.LANG_NOT_SUPPORTED) {
            langResult = engine.setLanguage(Locale.forLanguageTag(locale.substringBefore('-')))
        }
        if (langResult == TextToSpeech.LANG_MISSING_DATA || langResult == TextToSpeech.LANG_NOT_SUPPORTED) {
            result.success("unavailable")
            return
        }
        engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String?) {}
            override fun onDone(utteranceId: String?) {
                mainHandler.post { channel.invokeMethod("speakDone", mapOf("id" to (utteranceId ?: ""))) }
            }
            @Deprecated("Deprecated in Java")
            override fun onError(utteranceId: String?) {
                mainHandler.post { channel.invokeMethod("speakDone", mapOf("id" to (utteranceId ?: ""))) }
            }
            override fun onError(utteranceId: String?, errorCode: Int) {
                mainHandler.post { channel.invokeMethod("speakDone", mapOf("id" to (utteranceId ?: ""))) }
            }
            override fun onStop(utteranceId: String?, interrupted: Boolean) {
                mainHandler.post { channel.invokeMethod("speakDone", mapOf("id" to (utteranceId ?: ""))) }
            }
        })
        val res = engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, id)
        result.success(if (res == TextToSpeech.SUCCESS) "speaking" else "unavailable")
    }

    fun dispose() {
        listenSessionId += 1
        recognizer?.cancel()
        recognizer?.destroy()
        recognizer = null
        tts?.stop()
        tts?.shutdown()
        tts = null
        ttsReady = false
        ttsInitializing = false
        pendingMicResult = null
        pendingMicLocale = null
        pendingSpeak = null
    }
}
