package vn.wholewell.app

import android.app.NotificationManager
import android.media.AudioManager
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ReminderSpeechTest {
    private val calcium = listOf(SpeechPart("en", "Life Extension Calcium Citrate with Vitamin D"), SpeechPart("vi", "2 viên nang."))

    private fun entry(id: Int, speech: List<SpeechPart>, name: String? = null, amount: String? = null) =
        ReminderEntry(id, "2027-01-01", null, name, amountText = amount, speech = speech)

    private fun voice(
        name: String,
        lang: String,
        country: String = "",
        quality: Int = 400,
        network: Boolean = false,
        installed: Boolean = true,
    ) = VoiceInfo(name, lang, country, quality, network, installed)

    @Test
    fun cauMoDau() {
        assertEquals(SpeechPart("vi", "Đến giờ uống, 7 giờ 30."), ReminderSpeech.intro(450))
        assertEquals(SpeechPart("vi", "Đến giờ uống, 8 giờ."), ReminderSpeech.intro(480))
        assertEquals(SpeechPart("vi", "Đến giờ uống, 23 giờ 5."), ReminderSpeech.intro(23 * 60 + 5))
    }

    @Test
    fun moDauMotLanRoiTungSanPham() {
        val magnesium = listOf(SpeechPart("vi", "Magie"), SpeechPart("vi", "1 viên."))
        assertEquals(
            listOf(SpeechPart("vi", "Đến giờ uống, 7 giờ 30.")) + calcium + magnesium,
            ReminderSpeech.script(450, listOf(entry(1, calcium), entry(2, magnesium))),
        )
        // Không bật đọc to: không có gì để đọc.
        assertEquals(emptyList<SpeechPart>(), ReminderSpeech.script(450, listOf(entry(1, emptyList()))))
    }

    @Test
    fun chiDocKhiMayChoPhatTieng() {
        val all = NotificationManager.INTERRUPTION_FILTER_ALL
        fun ok(ringer: Int = AudioManager.RINGER_MODE_NORMAL, filter: Int = all, mode: Int = AudioManager.MODE_NORMAL) =
            ReminderSpeech.audible(ringer, filter, mode)
        assertTrue(ok())
        assertTrue(ok(filter = NotificationManager.INTERRUPTION_FILTER_UNKNOWN))
        assertFalse(ok(ringer = AudioManager.RINGER_MODE_SILENT))
        assertFalse(ok(ringer = AudioManager.RINGER_MODE_VIBRATE))
        assertFalse(ok(filter = NotificationManager.INTERRUPTION_FILTER_PRIORITY))
        assertFalse(ok(filter = NotificationManager.INTERRUPTION_FILTER_NONE))
        assertFalse(ok(filter = NotificationManager.INTERRUPTION_FILTER_ALARMS))
        assertFalse(ok(mode = AudioManager.MODE_IN_CALL))
        assertFalse(ok(mode = AudioManager.MODE_IN_COMMUNICATION))
        assertFalse(ok(mode = AudioManager.MODE_RINGTONE))
    }

    @Test
    fun khongBaoGioChonGiongCanMangHayChuaTai() {
        val picked = ReminderSpeech.offlineVoices(
            listOf(
                voice("vi-net", "vi", quality = 500, network = true),
                voice("vi-chua-tai", "vi", quality = 500, installed = false),
                voice("vi-may", "vi", quality = 300),
                voice("ja-net", "ja", network = true),
            ),
        )
        assertEquals(mapOf("vi" to "vi-may"), picked.mapValues { it.value.name })
    }

    @Test
    fun uuTienGiongMyRoiGiongNguoiDungDaChon() {
        val picked = ReminderSpeech.offlineVoices(
            listOf(
                voice("en-gb-language", "en", "GB", quality = 500),
                voice("en-us-x-abc-local", "en", "US", quality = 400),
                voice("en-us-language", "en", "US", quality = 400),
                voice("vi-vn-x-gft-local", "vi", "VN", quality = 500),
                voice("vi-vn-language", "vi", "VN", quality = 400),
            ),
        )
        assertEquals("en-us-language", picked.getValue("en").name)
        assertEquals("vi-vn-language", picked.getValue("vi").name)
    }

    @Test
    fun thieuGiongThiTiengAnhRoiTiengViet() {
        assertEquals("ja", ReminderSpeech.usableLang("ja", setOf("vi", "en", "ja")))
        assertEquals("en", ReminderSpeech.usableLang("ja", setOf("vi", "en")))
        assertEquals("vi", ReminderSpeech.usableLang("ja", setOf("vi")))
        assertEquals("vi", ReminderSpeech.usableLang("en", setOf("vi")))
        assertNull("không có giọng Việt thì không đọc", ReminderSpeech.usableLang("en", setOf("en")))
    }

    @Test
    fun maBaChuCuaSamsung() {
        assertEquals("vi", ReminderSpeech.twoLetter("vie"))
        assertEquals("en", ReminderSpeech.twoLetter("eng"))
        assertEquals("zh", ReminderSpeech.twoLetter("cmn"))
        assertEquals("fr", ReminderSpeech.twoLetter("fr"))
    }

    @Test
    fun luuCungLichRoiDocLaiNguyenVen() {
        val odd = listOf(SpeechPart("en", "Vitamin C, 500 milligrams\\n"), SpeechPart("vi", "1 phẩy 5 viên."))
        val slots = listOf(
            ReminderSlot(450, listOf(entry(1, calcium, "Life, Extension", "2 viên nang"), entry(2, odd, amount = "1,5 viên"))),
            ReminderSlot(480, listOf(entry(3, emptyList(), "Kẽm"))),
        )
        assertEquals(slots, ReminderLogic.decodeSlots(ReminderLogic.encodeSlots(slots)))
        // Dữ liệu lưu từ bản trước chưa có lượng và câu đọc.
        val old = ReminderLogic.decodeSlots("480,7,2026-11-01,,Kẽm,127").single().entries.single()
        assertNull(old.amountText)
        assertEquals(emptyList<SpeechPart>(), old.speech)
        assertEquals("Kẽm", old.name)
    }

    @Test
    fun thongBaoCoTenVaLuong() {
        val due = listOf(entry(1, calcium, "Canxi", "2 viên nang"), entry(2, emptyList(), "Magie", "1 viên"))
        val slot = ReminderSlot(450, due)
        assertEquals("Canxi · 2 viên nang, Magie · 1 viên", ReminderLogic.detailText(slot, due))
        assertEquals("Canxi · 2 viên nang\nMagie · 1 viên", ReminderLogic.detailText(slot, due, separator = "\n"))
        // Hai lịch cùng sản phẩm, cùng giờ là hai lần uống.
        val twice = listOf(entry(1, calcium, "Canxi", "1 viên"), entry(2, calcium, "Canxi", "1 viên"))
        assertEquals("Canxi · 1 viên, Canxi · 1 viên", ReminderLogic.detailText(slot, twice))
    }
}
