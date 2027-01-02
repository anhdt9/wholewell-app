package vn.wholewell.app

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.speech.tts.Voice

/**
 * Đọc một danh sách đoạn bằng bộ đọc của máy, mỗi đoạn một giọng, chỉ giọng đã tải và không cần mạng (đặc tả
 * doc-to-nhac-uong). Dùng một lần, trên luồng chính.
 */
class ReminderSpeaker(private val context: Context, usage: Int) {
    companion object {
        /** Bộ đọc báo xong khi chữ cuối mới vào hàng phát: chờ thêm để câu cuối không bị cắt. */
        private const val TAIL_MILLIS = 800L

        /** Nghỉ sau mỗi đoạn tiếng Việt (hết câu) trước đoạn kế. */
        private const val PAUSE_MILLIS = 250L

        /** Giọng dùng được của bộ đọc đã mở [tts], theo ngôn ngữ. */
        fun voices(tts: TextToSpeech): Map<String, Voice> {
            // Vài bộ đọc ném lỗi hay trả null ở đây.
            val all = try {
                tts.voices.orEmpty().filterNotNull()
            } catch (_: Exception) {
                emptyList()
            }
            val byName = all.associateBy { it.name }
            val infos = all.map {
                VoiceInfo(
                    name = it.name,
                    lang = ReminderSpeech.twoLetter(it.locale.language),
                    country = if (it.locale.country.equals("USA", ignoreCase = true)) "US" else it.locale.country,
                    quality = it.quality,
                    needsNetwork = it.isNetworkConnectionRequired,
                    installed = it.features?.contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED) != true,
                )
            }
            return ReminderSpeech.offlineVoices(infos).mapValues { (_, v) -> byName.getValue(v.name) }
        }
    }

    private val main = Handler(Looper.getMainLooper())
    private val audio = context.getSystemService(AudioManager::class.java)
    private val attributes = AudioAttributes.Builder()
        .setUsage(usage)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()
    private var tts: TextToSpeech? = null
    private var focus: AudioFocusRequest? = null
    private var onEnd: ((Boolean) -> Unit)? = null

    /**
     * Đọc [parts] sau [delayMillis]; [onEnd] gọi đúng một lần: true khi đọc xong hoặc bị [stop], false khi máy không đọc
     * được hay quá [timeoutMillis].
     */
    fun start(parts: List<SpeechPart>, delayMillis: Long, timeoutMillis: Long, onEnd: (Boolean) -> Unit) {
        this.onEnd = onEnd
        main.postDelayed({ finish(false) }, timeoutMillis)
        val readyAt = android.os.SystemClock.elapsedRealtime() + delayMillis
        tts = TextToSpeech(context) { status ->
            main.post {
                if (this.onEnd == null) return@post
                if (status != TextToSpeech.SUCCESS) return@post finish(false)
                val wait = readyAt - android.os.SystemClock.elapsedRealtime()
                main.postDelayed({ speak(parts) }, wait.coerceAtLeast(0))
            }
        }
    }

    private fun speak(parts: List<SpeechPart>) {
        val engine = tts ?: return
        val voices = voices(engine)
        if (ReminderSpeech.VIETNAMESE !in voices) return finish(false)
        engine.setAudioAttributes(attributes)
        focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            .setAudioAttributes(attributes)
            .build()
            .also { audio.requestAudioFocus(it) }
        val last = "${parts.size - 1}"
        engine.setOnUtteranceProgressListener(
            object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) {}

                override fun onDone(utteranceId: String?) {
                    if (utteranceId == last) main.postDelayed({ finish(true) }, TAIL_MILLIS)
                }

                @Deprecated("Deprecated in Java")
                override fun onError(utteranceId: String?) = onError(utteranceId, TextToSpeech.ERROR)

                override fun onError(utteranceId: String?, errorCode: Int) {
                    main.post { finish(false) }
                }
            },
        )
        parts.forEachIndexed { i, part ->
            val lang = ReminderSpeech.usableLang(part.lang, voices.keys)
            engine.voice = voices.getValue(lang ?: ReminderSpeech.VIETNAMESE)
            if (engine.speak(part.text, TextToSpeech.QUEUE_ADD, null, "$i") != TextToSpeech.SUCCESS) return finish(false)
            if (part.lang == ReminderSpeech.VIETNAMESE && i < parts.size - 1) {
                engine.playSilentUtterance(PAUSE_MILLIS, TextToSpeech.QUEUE_ADD, null)
            }
        }
    }

    fun stop() = finish(true)

    private fun finish(ok: Boolean) {
        val done = onEnd ?: return
        onEnd = null
        main.removeCallbacksAndMessages(null)
        focus?.let { audio.abandonAudioFocusRequest(it) }
        focus = null
        tts?.stop()
        tts?.shutdown()
        tts = null
        done(ok)
    }
}
