package vn.wholewell.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.Calendar
import java.util.TimeZone

/** Nhắc uống nước (docs/specs/water-schedule.md, PR 3): chuông kế tiếp, lúc nào hiện thông báo, nhắc lại, mã hóa lưu. */
class WaterReminderLogicTest {
    private val tz = TimeZone.getTimeZone("Asia/Ho_Chi_Minh")

    private fun at(day: Int, hour: Int, minute: Int = 0): Long = Calendar.getInstance(tz).apply {
        clear()
        set(2026, Calendar.DECEMBER, day, hour, minute, 0)
    }.timeInMillis

    private val slots = listOf(
        WaterSlotEntry(1, 9 * 60, "200 ml", "2026-12-01"),
        WaterSlotEntry(2, 11 * 60, "200 ml", "2026-12-01"),
        WaterSlotEntry(3, 15 * 60, "250 ml", "2026-12-11"),
    )

    private fun next(now: Long, handled: HandledDay? = null, list: List<WaterSlotEntry> = slots) =
        WaterReminderLogic.nextAlarm(list, handled, now, tz)

    @Test
    fun chuongKeTiep_boGioDaDanhDauVaGioChuaCoHieuLuc() {
        assertEquals(WaterAlarm(slots[0], "2026-12-10", at(10, 9)), next(at(10, 8)))
        // 09:00 đã đánh dấu hôm nay: kêu 11:00.
        assertEquals(
            WaterAlarm(slots[1], "2026-12-10", at(10, 11)),
            next(at(10, 8), HandledDay("2026-12-10", setOf(1))),
        )
        // Dấu của ngày khác không tính cho hôm nay.
        assertEquals(at(10, 9), next(at(10, 8), HandledDay("2026-12-09", setOf(1)))!!.triggerAt)
        // 15:00 chỉ có từ ngày 11: hôm nay hết giờ thì sang 09:00 mai.
        assertEquals(WaterAlarm(slots[0], "2026-12-11", at(11, 9)), next(at(10, 11, 1)))
        assertEquals(WaterAlarm(slots[2], "2026-12-11", at(11, 15)), next(at(11, 12)))
        assertNull(next(at(10, 8), list = emptyList()))
    }

    @Test
    fun chuongDungPhutKhongKeuLai() {
        // Đúng 09:00 (chuông vừa kêu): chuông kế tiếp là 11:00, không phải 09:00 lần nữa.
        assertEquals(at(10, 11), next(at(10, 9))!!.triggerAt)
    }

    @Test
    fun hienThongBao_trongHaiGioVaChuaDanhDau() {
        val day = "2026-12-10"
        fun show(now: Long, handled: HandledDay? = null, slot: WaterSlotEntry? = slots[0]) =
            WaterReminderLogic.shouldShow(slot, day, handled, now, tz)

        assertTrue(show(at(10, 9)))
        assertTrue("đúng 2 giờ sau vẫn hiện", show(at(10, 11)))
        assertFalse("quá 2 giờ", show(at(10, 11, 1)))
        // Đang nhắc 09:00 thì dời sang 09:30: thông báo cũ và lần nhắc lại cũ không còn đúng giờ.
        val moved = slots[0].copy(timeOfDayMinutes = 9 * 60 + 30)
        assertFalse("giờ vừa dời muộn hơn", show(at(10, 9, 5), slot = moved))
        assertTrue("tới giờ mới thì hiện", show(at(10, 9, 30), slot = moved))
        assertFalse("đã đánh dấu", show(at(10, 9), HandledDay(day, setOf(1))))
        assertFalse("giờ đã bỏ", show(at(10, 9), slot = null))
        assertFalse("giờ chỉ có từ ngày 11", show(at(10, 15), slot = slots[2]))
    }

    @Test
    fun nhacLaiSauKhiKhoiDong_trongKhungHaiGio() {
        val pending = PendingWaterSnooze(1, "2026-12-10", at(10, 9, 30))
        val now = at(10, 9, 40)
        assertEquals(
            PendingWaterSnooze(1, "2026-12-10", now + ReminderLogic.SNOOZE_REARM_MILLIS),
            WaterReminderLogic.rearmSnooze(pending, slots, now, tz),
        )
        assertNull("quá khung 2 giờ", WaterReminderLogic.rearmSnooze(pending, slots, at(10, 11, 30), tz))
        assertNull("giờ đã bỏ", WaterReminderLogic.rearmSnooze(pending, slots.drop(1), now, tz))
        assertNull(WaterReminderLogic.rearmSnooze(null, slots, now, tz))
    }

    @Test
    fun luuVaDocLaiDungNguyen() {
        val odd = slots + WaterSlotEntry(4, 0, "1.250 ml | to", "2026-12-12")
        assertEquals(odd, WaterReminderLogic.decodeSlots(WaterReminderLogic.encodeSlots(odd)))
        assertEquals(emptyList<WaterSlotEntry>(), WaterReminderLogic.decodeSlots(null))
        val pending = PendingWaterSnooze(2, "2026-12-10", 123L)
        assertEquals(pending, WaterReminderLogic.decodeSnooze(WaterReminderLogic.encodeSnooze(pending)))
        assertNull(WaterReminderLogic.decodeSnooze(WaterReminderLogic.encodeSnooze(null)))
    }

    @Test
    fun doiGioChuaDanhDauSauKhiDaKeu_gioMoiVanKeu() {
        // Kiểm toán S24 22/12/2026, mục 5: giờ mã 3 đã kêu lúc 09:00, chưa đánh dấu; 09:05 dời sang 09:30 cùng ngày.
        val day = "2026-12-22"
        val old = WaterSlotEntry(3, 9 * 60, "200 ml", "2026-12-01")
        fun key(slot: WaterSlotEntry, d: String = day) =
            ReminderLogic.rungKey(ReminderLogic.RUNG_WATER, WaterReminderLogic.rungId(slot), d)
        val rung = ReminderLogic.addRung(emptySet(), key(old), day)

        val moved = listOf(old.copy(timeOfDayMinutes = 9 * 60 + 30))
        val kept = ReminderLogic.keepRung(rung, ReminderLogic.RUNG_WATER, WaterReminderLogic.rungIds(moved))
        val alarm = next(at(22, 9, 5), list = moved)!!
        assertEquals(at(22, 9, 30), alarm.triggerAt)
        assertTrue(WaterReminderLogic.shouldShow(alarm.slot, alarm.day, null, alarm.triggerAt, tz))
        assertFalse("giờ mới chưa từng kêu", key(alarm.slot, alarm.day) in kept)

        // Chỉ đổi lượng (hay đổi múi giờ, chỉnh giờ máy lùi lại): vẫn là lần đã kêu, không kêu lần hai.
        val amountOnly = listOf(old.copy(amountText = "300 ml"))
        val keptAmount = ReminderLogic.keepRung(rung, ReminderLogic.RUNG_WATER, WaterReminderLogic.rungIds(amountOnly))
        assertTrue(key(amountOnly.single()) in keptAmount)
        // Bỏ giờ: quên luôn lần đã kêu.
        assertEquals(emptySet<String>(), ReminderLogic.keepRung(rung, ReminderLogic.RUNG_WATER, emptySet()))
    }

    @Test
    fun chuTrenThongBao() {
        assertEquals("Đến giờ uống nước · 10:00", WaterReminderLogic.title(600))
        assertEquals("Đã ghi 200 ml nước", WaterReminderLogic.loggedToast("200 ml"))
        assertEquals("Chưa ghi được lần uống nước. Chạm để ghi trong app.", WaterReminderLogic.TEXT_LOG_FAILED)
    }
}
