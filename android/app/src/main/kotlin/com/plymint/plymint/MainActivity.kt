package com.plymint.plymint

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.speech.RecognizerIntent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var dictation: MethodChannel.Result? = null
    private val voiceRequest = 701
    private val preferences by lazy { getSharedPreferences("workshop", MODE_PRIVATE) }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "plymint/workshop")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "listen" -> listen(result)
                    "whatsapp" -> share(call.arguments as? String, result)
                    "load" -> result.success(preferences.getString("library", null))
                    "save" -> {
                        val json = call.arguments as? String
                        if (json == null || json.length > 650000) {
                            result.error("SIZE", "Library is too large", null)
                        } else {
                            preferences.edit().putString("library", json).apply()
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    // The device's recognizer owns the microphone and its permission prompt.
    // No microphone stream or audio file is opened by Plymint.
    @Suppress("DEPRECATION")
    private fun listen(result: MethodChannel.Result) {
        if (dictation != null) {
            result.error("BUSY", "Recognition is active", null)
            return
        }
        val voice = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "ur-PK")
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 4)
            putExtra(RecognizerIntent.EXTRA_PROMPT, "ناپ بولیں، مثال دو دروازے چھ فٹ بائی دو فٹ")
        }
        dictation = result
        try {
            startActivityForResult(voice, voiceRequest)
        } catch (_: ActivityNotFoundException) {
            dictation = null
            result.error("NO_VOICE", "No speech recognizer installed", null)
        } catch (_: SecurityException) {
            dictation = null
            result.error("BLOCKED", "Voice recognition blocked", null)
        }
    }

    @Deprecated("Android forwards external recognizer results through this callback")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != voiceRequest) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val pending = dictation ?: return
        dictation = null
        if (resultCode == Activity.RESULT_CANCELED) {
            pending.success(emptyList<String>())
            return
        }
        val texts = data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
            ?.filter { it.isNotBlank() }?.take(4) ?: emptyList()
        if (resultCode == Activity.RESULT_OK && texts.isNotEmpty()) pending.success(texts)
        else pending.error("NO_TEXT", "Try dictating again", null)
    }

    private fun share(text: String?, result: MethodChannel.Result) {
        if (text.isNullOrBlank() || text.length > 50000) {
            result.error("SIZE", "Check message length", null)
            return
        }
        val targets = listOf("com.whatsapp", "com.whatsapp.w4b").mapNotNull { pkg ->
            val send = Intent(Intent.ACTION_SEND).apply {
                type = "text/plain"
                setPackage(pkg)
                putExtra(Intent.EXTRA_TEXT, text)
            }
            if (send.resolveActivity(packageManager) != null) send else null
        }
        if (targets.isEmpty()) {
            result.error("NO_WHATSAPP", "WhatsApp is unavailable", null)
            return
        }
        val target = if (targets.size == 1) targets.first()
        else Intent.createChooser(targets.first(), "WhatsApp").apply {
            putExtra(Intent.EXTRA_INITIAL_INTENTS, targets.drop(1).toTypedArray())
        }
        try {
            startActivity(target)
            result.success(null)
        } catch (_: ActivityNotFoundException) {
            result.error("NO_WHATSAPP", "WhatsApp is unavailable", null)
        } catch (_: SecurityException) {
            result.error("BLOCKED", "Unable to share", null)
        }
    }
}
