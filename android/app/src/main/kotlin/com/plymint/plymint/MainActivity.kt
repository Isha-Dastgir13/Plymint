package com.plymint.plymint

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.speech.RecognizerIntent
import java.io.ByteArrayOutputStream
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var dictation: MethodChannel.Result? = null
    private val voiceRequest = 701
    private val openRequest = 702
    private val saveRequest = 703
    private var pendingFile: MethodChannel.Result? = null
    private var csvTemplate: String? = null
    private val preferences by lazy { getSharedPreferences("workshop", MODE_PRIVATE) }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "plymint/workshop")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "listen" -> listen(result, call.arguments == "en-PK")
                    "pickRates" -> document(result, null)
                    "saveTemplate" -> document(result, call.arguments as String)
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
    private fun listen(result: MethodChannel.Result, english: Boolean) {
        if (dictation != null) {
            result.error("BUSY", "Recognition is active", null)
            return
        }
        val voice = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, if (english) "en-PK" else "ur-PK")
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 4)
            putExtra(RecognizerIntent.EXTRA_PROMPT, if (english) "Try two doors six feet by two feet" else "ناپ بولیں، مثال دو دروازے چھ فٹ بائی دو فٹ")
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

    // The system picker grants access just to the document the shopkeeper selects.
    @Suppress("DEPRECATION")
    private fun document(result: MethodChannel.Result, template: String?) {
        if (pendingFile != null) {
            result.error("BUSY","A document is already open",null)
            return
        }
        val picker=Intent(if (template==null) Intent.ACTION_OPEN_DOCUMENT else Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            if (template == null) {
                type="*/*"
                putExtra(Intent.EXTRA_MIME_TYPES, arrayOf(
                    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                    "text/csv","application/csv","text/plain","text/tab-separated-values",
                    "application/vnd.ms-excel","application/octet-stream"))
            } else {
                type="text/csv"
                putExtra(Intent.EXTRA_TITLE,"Plymint-rates.csv")
            }
        }
        pendingFile=result
        csvTemplate=template
        try {
            startActivityForResult(picker,if(template==null) openRequest else saveRequest)
        } catch (_: RuntimeException) {
            pendingFile=null
            csvTemplate=null
            result.error("DOCUMENT","File picker unavailable",null)
        }
    }

    private fun fileResult(code: Int, status: Int, data: Intent?) {
        val result=pendingFile ?: return
        val template=csvTemplate
        pendingFile=null
        csvTemplate=null
        val uri=data?.data
        if(status!=Activity.RESULT_OK || uri==null){
            result.success(if(code==saveRequest) false else null)
            return
        }
        Thread {
            try {
                if(code==saveRequest){
                    val bytes=requireNotNull(template).toByteArray(Charsets.UTF_8)
                    requireNotNull(contentResolver.openOutputStream(uri,"wt")).use { it.write(bytes) }
                    runOnUiThread { result.success(true) }
                }else{
                    val bytes=ByteArrayOutputStream()
                    requireNotNull(contentResolver.openInputStream(uri)).use { stream ->
                        val buf=ByteArray(8192)
                        while(true){
                            val n=stream.read(buf)
                            if(n<0) break
                            if(bytes.size()+n>2097152){
                                runOnUiThread { result.error("SIZE","File exceeds 2 MB",null) }
                                return@Thread
                            }
                            bytes.write(buf,0,n)
                        }
                    }
                    val buffer=bytes.toByteArray()
                    runOnUiThread { result.success(buffer) }
                }
            }catch (_: Exception){
                runOnUiThread { result.error("DOCUMENT","Could not access this document",null) }
            }
        }.start()
    }

    @Deprecated("Android forwards external activity results through this callback")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if(requestCode==openRequest || requestCode==saveRequest){
            fileResult(requestCode,resultCode,data)
            return
        }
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
