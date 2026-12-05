package vn.wholewell.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.Calendar
import java.util.TimeZone

class ReminderLogicTest {
    @Test
    fun thongBaoKhongLoTenChatVaDungSoLoai() {
        // Tiêu đề không lặp "WholeWell" (Android đã thêm tên app ở dòng đầu).
        assertEquals("Đến giờ uống · 08:00", ReminderLogic.formatNotificationTitle(480))
        assertEquals("Đến giờ uống · 20:05", ReminderLogic.formatNotificationTitle(20 * 60 + 5))
        assertNull(ReminderLogic.formatNotificationBody(1))
        assertEquals("2 loại", ReminderLogic.formatNotificationBody(2))
        assertEquals("Vitamin C 500 mg", ReminderLogic.formatNotificationBody(1, "Vitamin C 500 mg"))
        assertEquals(
            "Canxi D3, Vitamin C 500 mg",
            ReminderLogic.formatNotificationBody(2, "Canxi D3, Vitamin C 500 mg"),
        )
        assertEquals("2 loại", ReminderLogic.formatNotificationBody(2, "   "))
        assertEquals(2L * 60L * 60L * 1000L, ReminderLogic.TIMEOUT_MILLIS)
        assertEquals(8_000L, ReminderLogic.LOG_TIMEOUT_MILLIS)
    }

    @Test
    fun nhanNutGhiVaChuThongBaoTheoThietKe() {
        assertEquals("Đã uống", ReminderLogic.takeActionLabel(1, logsDirectly = true))
        assertEquals("Đã uống cả 3", ReminderLogic.takeActionLabel(3, logsDirectly = true))
        // Android 9 tới 11: nút mở app, luôn là "Đã uống".
        assertEquals("Đã uống", ReminderLogic.takeActionLabel(3, logsDirectly = false))
        assertEquals("Mở app", ReminderLogic.TEXT_OPEN_APP)
        assertEquals("Đang ghi lần uống…", ReminderLogic.TEXT_LOGGING)
        assertEquals("Chưa ghi được lần uống. Chạm để ghi trong app.", ReminderLogic.TEXT_LOG_FAILED)
        assertEquals("Chưa ghi vì có hộp đã hết hạn. Chạm để chọn cách ghi.", ReminderLogic.TEXT_EXPIRED_BOX)
        assertEquals("Có thông tin mới cần xem", ReminderLogic.TEXT_UL_NOTICE)
        assertEquals("Đã ghi lần uống.", ReminderLogic.TEXT_DOSE_LOGGED)
    }

    @Test
    fun thongBaoDaGhiTheoGioBamVaSoLanVuaGhi() {
        val zone = TimeZone.getTimeZone("UTC")
        fun at(hour: Int, minute: Int) = Calendar.getInstance(zone).apply {
            clear()
            set(2026, Calendar.DECEMBER, 5, hour, minute, 45)
        }.timeInMillis
        assertEquals("Đã ghi lần uống lúc 15:00", ReminderLogic.formatLoggedTitle(1, at(15, 0), zone))
        assertEquals("Đã ghi 2 loại lúc 00:05", ReminderLogic.formatLoggedTitle(2, at(0, 5), zone))
        assertEquals(5_000L, ReminderLogic.LOGGED_TIMEOUT_MILLIS)
    }

    @Test
    fun ngayCuaLanNhac_toiTreQuaNuaDemVanLaHomTruoc() {
        val tz = TimeZone.getTimeZone("Asia/Ho_Chi_Minh")
        fun at(day: Int, hour: Int, minute: Int) = Calendar.getInstance(tz).apply {
            set(2026, Calendar.DECEMBER, day, hour, minute, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis

        // Chuông 23:00 ngày 03 tới lúc 00:10 ngày 04: vẫn là lần nhắc ngày 03.
        assertEquals("2026-12-03", ReminderLogic.alarmDay(at(3, 23, 0), 23 * 60, at(4, 0, 10), tz))
        assertEquals("2026-12-03", ReminderLogic.alarmDay(at(3, 23, 0), 23 * 60, at(3, 23, 0), tz))
        // Chuông đặt từ bản trước (không mang giờ đặt): giờ nhắc chưa tới trong hôm nay thì là hôm qua.
        assertEquals("2026-12-03", ReminderLogic.alarmDay(null, 23 * 60, at(4, 0, 10), tz))
        assertEquals("2026-12-04", ReminderLogic.alarmDay(0L, 23 * 60, at(4, 23, 0), tz))
        assertEquals("2026-12-03", ReminderLogic.reminderDay(23 * 60, at(4, 22, 59), tz))
        assertEquals("2026-12-04", ReminderLogic.reminderDay(0, at(4, 0, 0), tz))
        assertEquals("2026-11-30", ReminderLogic.reminderDay(8 * 60, at(1, 7, 59), tz))
    }

    @Test
    fun tinhGioNhacTiepTheoCungNgayVaQuaNgayMoi() {
        val tz = TimeZone.getTimeZone("Asia/Ho_Chi_Minh")
        val now = Calendar.getInstance(tz).apply {
            set(2026, Calendar.NOVEMBER, 26, 9, 0, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis

        // 20:00 hôm nay > 09:00 -> 20:00 hôm nay.
        val evening = ReminderLogic.nextTriggerAtMillis(20 * 60, now, tz)
        val calEve = Calendar.getInstance(tz).apply { timeInMillis = evening }
        assertEquals(26, calEve.get(Calendar.DAY_OF_MONTH))
        assertEquals(20, calEve.get(Calendar.HOUR_OF_DAY))

        // 08:00 <= 09:00 -> sang 08:00 ngày mai (27/11).
        val morning = ReminderLogic.nextTriggerAtMillis(8 * 60, now, tz)
        val calMorn = Calendar.getInstance(tz).apply { timeInMillis = morning }
        assertEquals(27, calMorn.get(Calendar.DAY_OF_MONTH))
        assertEquals(8, calMorn.get(Calendar.HOUR_OF_DAY))
    }

    private fun slot(tod: Int, vararg entries: ReminderEntry) = ReminderSlot(tod, entries.toList())

    @Test
    fun encodeDecodeSlotsChiChuaMaGioVaNgayHieuLuc() {
        val slots = listOf(
            slot(480, ReminderEntry(1, "2026-11-01"), ReminderEntry(3, "2026-11-01", "2026-12-03")),
            slot(1200, ReminderEntry(2, "2026-12-03")),
        )
        val encoded = ReminderLogic.encodeSlots(slots)
        assertTrue(!encoded.contains("Canxi") && !encoded.contains("Vitamin"))
        assertEquals(slots, ReminderLogic.decodeSlots(encoded))
    }

    @Test
    fun encodeDecodeSlotsVoiTenCoDauPhayVaXoaSachKhiTat() {
        val slots = listOf(
            slot(480, ReminderEntry(1, "2026-11-01", name = "Canxi, D3"), ReminderEntry(3, "2026-11-01", name = "Vitamin C")),
        )
        assertEquals(slots, ReminderLogic.decodeSlots(ReminderLogic.encodeSlots(slots)))

        val cleared = slots.map { s -> s.copy(entries = s.entries.map { it.copy(name = null) }) }
        val encodedCleared = ReminderLogic.encodeSlots(cleared)
        assertTrue(!encodedCleared.contains("Canxi") && !encodedCleared.contains("Vitamin"))
        assertEquals(cleared, ReminderLogic.decodeSlots(encodedCleared))
    }

    @Test
    fun docDuocDuLieuDangCu() {
        val legacy = "480,2,1;3,Canxi D3\\, Vitamin C\n1200,1,2"
        val slots = ReminderLogic.decodeLegacySlots(legacy)
        assertEquals(listOf(480, 1200), slots.map { it.timeOfDayMinutes })
        assertEquals(listOf(1, 3), slots[0].entries.map { it.scheduleId })
        // Dạng cũ: mọi lịch coi như còn hiệu lực, giữ dòng tên của cả khung.
        val due = ReminderLogic.dueEntries(slots[0], "2026-12-02", null)
        assertEquals(listOf(1, 3), due.map { it.scheduleId })
        assertEquals("Canxi D3, Vitamin C", ReminderLogic.detailText(slots[0], due))
        assertNull(ReminderLogic.detailText(slots[1], ReminderLogic.dueEntries(slots[1], "2026-12-02", null)))
        assertTrue(ReminderLogic.hasEntriesFrom(slots[1], "2099-01-01"))
    }

    @Test
    fun ketThucLichSauKhiDaUongHomNay_tuMaiKhongNhac() {
        // Lịch 20:00 kết thúc tối 02/12 sau khi đã uống: hiệu lực tới hết 02/12 (validTo = 03/12).
        val s = slot(1200, ReminderEntry(7, "2026-11-01", "2026-12-03"))
        assertEquals(listOf(7), ReminderLogic.dueEntries(s, "2026-12-02", null).map { it.scheduleId })
        assertTrue(ReminderLogic.dueEntries(s, "2026-12-03", null).isEmpty())
        // Chuông 02/12 kêu xong: không còn lịch từ 03/12 -> không đặt chuông nữa.
        assertFalse(ReminderLogic.hasEntriesFrom(s, ReminderLogic.nextDay("2026-12-02")))
    }

    @Test
    fun doiGioSauKhiDaUongHomNay_maiNhacGioMoi() {
        val old = slot(420, ReminderEntry(1, "2026-11-01", "2026-12-03"))
        val new = slot(480, ReminderEntry(2, "2026-12-03"))
        // Hôm nay 02/12: khung 8:00 chưa có lịch nào, nhưng vẫn cần đặt chuông cho mai.
        assertTrue(ReminderLogic.dueEntries(new, "2026-12-02", null).isEmpty())
        assertTrue(ReminderLogic.hasEntriesFrom(new, "2026-12-03"))
        // Mai 03/12: nhắc 8:00, không nhắc 7:00.
        assertEquals(listOf(2), ReminderLogic.dueEntries(new, "2026-12-03", null).map { it.scheduleId })
        assertTrue(ReminderLogic.dueEntries(old, "2026-12-03", null).isEmpty())
        assertFalse(ReminderLogic.hasEntriesFrom(old, "2026-12-03"))
    }

    @Test
    fun haiLichCungGio_motLichHetHieuLuc_thongBaoChiGomLichCon() {
        val s = slot(
            480,
            ReminderEntry(1, "2026-11-01", "2026-12-03", name = "Canxi D3"),
            ReminderEntry(2, "2026-11-01", name = "Vitamin C"),
        )
        val due = ReminderLogic.dueEntries(s, "2026-12-03", null)
        assertEquals(listOf(2), due.map { it.scheduleId })
        assertEquals("Vitamin C", ReminderLogic.detailText(s, due))
        assertNull(ReminderLogic.formatNotificationBody(due.size))
    }

    @Test
    fun daDanhDauTruocGioNhac_khongNhacHomNay_maiVanNhac() {
        val s = slot(420, ReminderEntry(1, "2026-11-01"), ReminderEntry(2, "2026-11-01"))
        val all = HandledDay("2026-12-02", setOf(1, 2))
        assertTrue(ReminderLogic.dueEntries(s, "2026-12-02", all).isEmpty())
        // Danh sách đánh dấu của ngày khác không dùng.
        assertEquals(listOf(1, 2), ReminderLogic.dueEntries(s, "2026-12-03", all).map { it.scheduleId })
        // Đánh dấu một trong hai: chỉ nhắc lịch còn lại.
        val one = HandledDay("2026-12-02", setOf(1))
        assertEquals(listOf(2), ReminderLogic.dueEntries(s, "2026-12-02", one).map { it.scheduleId })
        // Bỏ đánh dấu (danh sách thay hẳn, rỗng): nhắc lại cả hai.
        val cleared = HandledDay("2026-12-02", emptySet())
        assertEquals(listOf(1, 2), ReminderLogic.dueEntries(s, "2026-12-02", cleared).map { it.scheduleId })
    }

    @Test
    fun encodeDecodeHandledVaNgay() {
        val h = HandledDay("2026-12-02", setOf(3, 1))
        assertEquals("2026-12-02,1;3", ReminderLogic.encodeHandled(h))
        assertEquals(h, ReminderLogic.decodeHandled(ReminderLogic.encodeHandled(h)))
        assertEquals(HandledDay("2026-12-02", emptySet()), ReminderLogic.decodeHandled("2026-12-02,"))
        assertNull(ReminderLogic.decodeHandled(null))
        assertEquals("2026-12-03", ReminderLogic.nextDay("2026-12-02"))
        assertEquals("2027-01-01", ReminderLogic.nextDay("2026-12-31"))
        assertEquals("2028-02-29", ReminderLogic.nextDay("2028-02-28"))
        val tz = TimeZone.getTimeZone("Asia/Ho_Chi_Minh")
        val late = Calendar.getInstance(tz).apply { set(2026, Calendar.DECEMBER, 2, 23, 59, 0) }.timeInMillis
        assertEquals("2026-12-02", ReminderLogic.dayKey(late, tz))
    }
}
