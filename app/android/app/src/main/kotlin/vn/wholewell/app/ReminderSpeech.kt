package vn.wholewell.app

import android.app.NotificationManager
import android.content.Context
import android.media.AudioManager

/** Một đoạn đọc bằng một giọng: mã ngôn ngữ (`vi`, `en`…) và chữ. */
data class SpeechPart(val lang: String, val text: String)

/** Giọng của máy, phần cần để chọn. */
data class VoiceInfo(
    val name: String,
    /** Mã hai chữ (`vi`, `en`…), hoặc mã máy trả nếu không đổi được. */
    val lang: String,
    val country: String,
    val quality: Int,
    val needsNetwork: Boolean,
    val installed: Boolean,
)

/** Phần thuần của việc đọc to lời nhắc (đặc tả doc-to-nhac-uong). Tách ngôn ngữ làm ở Dart. */
object ReminderSpeech {
    const val VIETNAMESE = "vi"
    private const val ENGLISH = "en"
    private const val PART = '\u001E'
    private const val FIELD = '\u001F'

    /** Câu mở đầu: "Đến giờ uống, 7 giờ 30.", đúng giờ thì "Đến giờ uống, 8 giờ.". */
    fun intro(minutesOfDay: Int): SpeechPart {
        val (h, m) = minutesOfDay / 60 to minutesOfDay % 60
        return SpeechPart(VIETNAMESE, if (m == 0) "Đến giờ uống, $h giờ." else "Đến giờ uống, $h giờ $m.")
    }

    /** Cả câu của một lần nhắc: mở đầu rồi từng lịch cần nhắc; rỗng khi không bật đọc to. */
    fun script(minutesOfDay: Int, due: List<ReminderEntry>): List<SpeechPart> {
        val parts = due.flatMap { it.speech }
        return if (parts.isEmpty()) emptyList() else listOf(intro(minutesOfDay)) + parts
    }

    /** Chỉ đọc khi máy cho phát tiếng: không im lặng hay rung, không Không làm phiền, không đang gọi. */
    fun audible(ringerMode: Int, interruptionFilter: Int, audioMode: Int): Boolean =
        ringerMode == AudioManager.RINGER_MODE_NORMAL &&
            (
                interruptionFilter == NotificationManager.INTERRUPTION_FILTER_ALL ||
                    interruptionFilter == NotificationManager.INTERRUPTION_FILTER_UNKNOWN
                ) &&
            audioMode == AudioManager.MODE_NORMAL

    fun audibleNow(ctx: Context): Boolean {
        val audio = ctx.getSystemService(AudioManager::class.java)
        val nm = ctx.getSystemService(NotificationManager::class.java)
        return audible(audio.ringerMode, nm.currentInterruptionFilter, audio.mode)
    }

    /**
     * Mỗi ngôn ngữ một giọng dùng được khi không có mạng. Ưu tiên giọng Mỹ cho tiếng Anh, rồi giọng người dùng đã chọn cho
     * ngôn ngữ đó (Google đặt tên `…-language`), rồi chất lượng.
     */
    fun offlineVoices(voices: List<VoiceInfo>): Map<String, VoiceInfo> =
        voices.filter { it.installed && !it.needsNetwork }
            .groupBy { it.lang }
            .mapValues { (lang, list) ->
                list.sortedWith(
                    compareByDescending<VoiceInfo> { lang == ENGLISH && it.country == "US" }
                        .thenByDescending { it.name.endsWith("-language") }
                        .thenByDescending { it.quality }
                        .thenBy { it.name },
                ).first()
            }

    /**
     * Ngôn ngữ thật sự dùng cho một đoạn [lang] khi máy chỉ có giọng [available]: thiếu thì tiếng Anh, rồi tiếng Việt; null
     * khi không có giọng Việt (không đọc gì: câu mở đầu và lượng đọc bằng giọng khác thì không ai hiểu).
     */
    fun usableLang(lang: String, available: Set<String>): String? = when {
        VIETNAMESE !in available -> null
        lang in available -> lang
        lang != VIETNAMESE && ENGLISH in available -> ENGLISH
        else -> VIETNAMESE
    }

    /** Mã ngôn ngữ hai chữ của giọng; máy Samsung trả mã ba chữ. */
    fun twoLetter(lang: String): String = when (lang.lowercase()) {
        "vie" -> "vi"
        "eng" -> "en"
        "fra", "fre" -> "fr"
        "deu", "ger" -> "de"
        "spa" -> "es"
        "jpn" -> "ja"
        "kor" -> "ko"
        "zho", "chi", "cmn" -> "zh"
        "rus" -> "ru"
        "tha" -> "th"
        else -> lang.lowercase()
    }

    /** Dạng lưu cạnh lịch nhắc (chữ trong đoạn không có hai ký tự ngăn này). */
    fun encode(parts: List<SpeechPart>): String = parts.joinToString(PART.toString()) { "${it.lang}$FIELD${it.text}" }

    fun decode(raw: String?): List<SpeechPart> = raw.orEmpty().split(PART).mapNotNull { p ->
        val i = p.indexOf(FIELD)
        if (i <= 0 || i == p.length - 1) null else SpeechPart(p.substring(0, i), p.substring(i + 1))
    }
}
