package vn.wholewell.app

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognitionSupport
import android.speech.RecognitionSupportCallback
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import androidx.annotation.RequiresApi
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

/**
 * Nhận giọng nói tiếng Việt chỉ trên máy (đặc tả voice-input). Chỉ dùng [SpeechRecognizer.createOnDeviceSpeechRecognizer]
 * (âm thanh không rời máy), từ Android 13 để hỏi được gói tiếng Việt đã cài chưa. Không gọi
 * `SpeechRecognizer.createSpeechRecognizer` hay `RecognizerIntent` mở app khác: các đường đó có thể gửi âm thanh ra ngoài.
 * App không ghi, không lưu âm thanh.
 */
class SpeechHost(
    private val context: Context,
    private val activity: Activity,
    private val api: SpeechFlutterApi,
) : SpeechHostApi {
    companion object {
        const val REQUEST_CODE_MIC = 4202
        private const val LANGUAGE = "vi-VN"
    }

    private val main = CoroutineScope(Dispatchers.Main)
    private var recognizer: SpeechRecognizer? = null
    private var pendingMic: CompletableDeferred<Boolean>? = null

    override suspend fun isAvailable(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return false
        if (!SpeechRecognizer.isOnDeviceRecognitionAvailable(context)) return false
        return vietnameseInstalled()
    }

    @RequiresApi(Build.VERSION_CODES.TIRAMISU)
    private suspend fun vietnameseInstalled(): Boolean {
        val result = CompletableDeferred<Boolean>()
        val probe = try {
            SpeechRecognizer.createOnDeviceSpeechRecognizer(context)
        } catch (_: UnsupportedOperationException) {
            return false
        }
        probe.checkRecognitionSupport(
            recognizeIntent(),
            context.mainExecutor,
            object : RecognitionSupportCallback {
                override fun onSupportResult(support: RecognitionSupport) {
                    result.complete(support.installedOnDeviceLanguages.any { it.isVietnamese() })
                }

                override fun onError(error: Int) {
                    result.complete(false)
                }
            },
        )
        return try {
            result.await()
        } finally {
            probe.destroy()
        }
    }

    private fun String.isVietnamese() = equals(LANGUAGE, ignoreCase = true) || lowercase().startsWith("vi")

    override suspend fun ensureMicPermission(): Boolean {
        if (context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
            return true
        }
        pendingMic?.complete(false)
        val deferred = CompletableDeferred<Boolean>()
        pendingMic = deferred
        activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQUEST_CODE_MIC)
        return deferred.await()
    }

    /** Kết quả hỏi quyền micro; trả false khi không phải yêu cầu của lớp này. */
    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != REQUEST_CODE_MIC) return false
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        pendingMic?.complete(granted)
        pendingMic = null
        return true
    }

    override fun startListening() {
        cancelListening()
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            send { api.onSpeechError(SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE.toLong()) }
            return
        }
        val r = try {
            SpeechRecognizer.createOnDeviceSpeechRecognizer(context)
        } catch (_: UnsupportedOperationException) {
            send { api.onSpeechError(SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE.toLong()) }
            return
        }
        recognizer = r
        r.setRecognitionListener(
            object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) {}
                override fun onBeginningOfSpeech() {}
                override fun onRmsChanged(rmsdB: Float) {}
                override fun onBufferReceived(buffer: ByteArray?) {}
                override fun onEndOfSpeech() {}
                override fun onEvent(eventType: Int, params: Bundle?) {}

                override fun onPartialResults(partialResults: Bundle?) {
                    val text = partialResults.firstText() ?: return
                    send { api.onSpeechPartial(text) }
                }

                override fun onResults(results: Bundle?) {
                    val text = results.firstText() ?: ""
                    release(r)
                    send { api.onSpeechFinal(text) }
                }

                override fun onError(error: Int) {
                    release(r)
                    send { api.onSpeechError(error.toLong()) }
                }
            },
        )
        r.startListening(recognizeIntent())
    }

    override fun stopListening() {
        recognizer?.stopListening()
    }

    override fun cancelListening() {
        val r = recognizer ?: return
        r.cancel()
        release(r)
    }

    private fun release(r: SpeechRecognizer) {
        if (recognizer === r) recognizer = null
        r.destroy()
    }

    private fun recognizeIntent() = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
        putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
        putExtra(RecognizerIntent.EXTRA_LANGUAGE, LANGUAGE)
        putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
        putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
        putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
    }

    private fun Bundle?.firstText(): String? =
        this?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()?.trim()?.takeIf { it.isNotEmpty() }

    private fun send(block: suspend () -> Unit) {
        main.launch {
            try {
                block()
            } catch (_: Exception) {
                // Phía Dart đã đóng (rời màn): bỏ qua.
            }
        }
    }

    /** Activity đóng: dừng nghe, trả lời yêu cầu quyền đang chờ. */
    fun dispose() {
        cancelListening()
        pendingMic?.complete(false)
        pendingMic = null
    }
}
