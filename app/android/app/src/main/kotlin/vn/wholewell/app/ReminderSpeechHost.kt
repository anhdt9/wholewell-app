package vn.wholewell.app

import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.provider.Settings
import android.speech.tts.TextToSpeech
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.withTimeoutOrNull

/** Hỏi giọng đọc của máy và nghe thử (đặc tả doc-to-nhac-uong). Nghe thử dùng âm lượng đa phương tiện. */
class ReminderSpeechHost(private val context: Context) : ReminderSpeechHostApi {
    companion object {
        private const val INIT_TIMEOUT_MILLIS = 10_000L
        private const val PREVIEW_TIMEOUT_MILLIS = 60_000L
    }

    private var preview: ReminderSpeaker? = null

    override suspend fun languages(): List<String> {
        val ready = CompletableDeferred<Boolean>()
        val tts = TextToSpeech(context) { ready.complete(it == TextToSpeech.SUCCESS) }
        return try {
            if (withTimeoutOrNull(INIT_TIMEOUT_MILLIS) { ready.await() } != true) emptyList()
            else ReminderSpeaker.voices(tts).keys.sorted()
        } finally {
            tts.shutdown()
        }
    }

    override suspend fun speak(timeOfDayMinutes: Long?, parts: List<PbSpeechPart>): Boolean {
        stop()
        ReminderSpeechService.stop()
        val body = parts.map { SpeechPart(it.lang, it.text) }
        if (body.isEmpty()) return false
        val script = if (timeOfDayMinutes == null) body else listOf(ReminderSpeech.intro(timeOfDayMinutes.toInt())) + body
        val done = CompletableDeferred<Boolean>()
        val speaker = ReminderSpeaker(context, AudioAttributes.USAGE_MEDIA)
        preview = speaker
        speaker.start(script, 0, PREVIEW_TIMEOUT_MILLIS) { ok ->
            if (preview === speaker) preview = null
            done.complete(ok)
        }
        return done.await()
    }

    override fun stop() {
        preview?.stop()
        preview = null
    }

    override fun openVoiceSettings() {
        for (action in listOf("com.android.settings.TTS_SETTINGS", Settings.ACTION_ACCESSIBILITY_SETTINGS, Settings.ACTION_SETTINGS)) {
            try {
                context.startActivity(Intent(action).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                return
            } catch (_: Exception) {
                // Máy không có màn này: thử màn kế.
            }
        }
    }
}
