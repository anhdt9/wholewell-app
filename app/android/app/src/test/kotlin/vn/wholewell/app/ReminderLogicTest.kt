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
    fun toastDaGhiTheoSoLanVuaGhi() {
        assertEquals("Đã đánh dấu đã uống", ReminderLogic.formatLoggedToast(1))
        assertEquals("Đã đánh dấu đã uống 2 loại", ReminderLogic.formatLoggedToast(2))
        // Thông báo xác nhận "Đã ghi" cũ không còn: chỉ thông báo "Sẽ nhắc lại" còn tự mất sau 5 giây.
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

    // Nhắc sau 30 phút (đặc tả planner, đợt 2).
    private val vn = TimeZone.getTimeZone("Asia/Ho_Chi_Minh")

    private fun at(day: Int, hour: Int, minute: Int, second: Int = 0) =
        Calendar.getInstance(vn).apply {
            clear()
            set(2026, Calendar.DECEMBER, day, hour, minute, second)
        }.timeInMillis

    @Test
    fun nhacSau30Phut_hoanDungBaMuoiPhutTrongKhung2Gio() {
        assertEquals("Nhắc sau 30 phút", ReminderLogic.TEXT_SNOOZE)
        // Lần nhắc 21:30, bấm lúc 21:31: nhắc lại 22:01. Các lần sau cứ 30 phút một, tới hết khung (23:30).
        assertEquals(at(5, 22, 1), ReminderLogic.snoozeAtMillis(21 * 60 + 30, "2026-12-05", at(5, 21, 31), vn))
        assertEquals(at(5, 23, 30), ReminderLogic.snoozeAtMillis(21 * 60 + 30, "2026-12-05", at(5, 23, 0), vn))
        // Lần nhắc lại kế tiếp quá 2 giờ sau giờ lịch: không có nút.
        assertNull(ReminderLogic.snoozeAtMillis(21 * 60 + 30, "2026-12-05", at(5, 23, 1), vn))
        assertEquals(at(5, 23, 30), ReminderLogic.snoozeWindowEndMillis(21 * 60 + 30, "2026-12-05", vn))
        assertEquals(2L * 60L * 60L * 1000L, ReminderLogic.SNOOZE_WINDOW_MILLIS)
        assertEquals(30L * 60L * 1000L, ReminderLogic.SNOOZE_MILLIS)
    }

    @Test
    fun nhacSau30Phut_khongSangNgayKhac() {
        // Lịch 23:30: khung tới 01:30 hôm sau nhưng danh sách đã đánh dấu chỉ giữ một ngày, nên chỉ hoãn trong ngày.
        assertEquals(at(5, 23, 59, 59), ReminderLogic.snoozeAtMillis(23 * 60 + 30, "2026-12-05", at(5, 23, 29, 59), vn))
        assertNull(ReminderLogic.snoozeAtMillis(23 * 60 + 30, "2026-12-05", at(5, 23, 31), vn))
    }

    @Test
    fun thongBaoHoanVaNhacLaiTheoThietKe() {
        assertEquals("Sẽ nhắc lại lúc 22:01", ReminderLogic.formatSnoozedTitle(at(5, 22, 1), vn))
        assertEquals("Sẽ nhắc lại lúc 07:30", ReminderLogic.formatSnoozedTitle(at(5, 7, 30), vn))
        // Thông báo nhắc lại hiện tới hết khung, tối thiểu 1 phút, tối đa như thông báo thường.
        assertEquals(30L * 60L * 1000L, ReminderLogic.repeatTimeoutMillis(21 * 60 + 30, "2026-12-05", at(5, 23, 0), vn))
        assertEquals(60_000L, ReminderLogic.repeatTimeoutMillis(21 * 60 + 30, "2026-12-05", at(5, 23, 30, 30), vn))
        assertEquals(ReminderLogic.TIMEOUT_MILLIS, ReminderLogic.repeatTimeoutMillis(21 * 60 + 30, "2026-12-05", at(5, 21, 30), vn))
    }

    @Test
    fun nhacLaiSauKhiKhoiDongLai_conTrongKhungThiDatLaiConQuaKhungThiBo() {
        val pending = listOf(
            PendingSnooze(21 * 60 + 30, "2026-12-05", at(5, 22, 1)),
            PendingSnooze(19 * 60, "2026-12-05", at(5, 19, 30)),
        )
        // Máy bật lại lúc 22:00: lần 22:01 giữ nguyên; lần 19:30 đã quá khung (hết 21:00) nên bỏ.
        assertEquals(listOf(pending[0]), ReminderLogic.rearmSnoozes(pending, at(5, 22, 0), vn))
        // Máy bật lại lúc 22:10 (đã qua 22:01, còn trong khung): nhắc ngay sau vài giây.
        val late = ReminderLogic.rearmSnoozes(listOf(pending[0]), at(5, 22, 10), vn)
        assertEquals(at(5, 22, 10, 5), late.single().atMillis)
        // Quá khung (23:30): bỏ.
        assertTrue(ReminderLogic.rearmSnoozes(listOf(pending[0]), at(5, 23, 40), vn).isEmpty())
    }

    @Test
    fun mayBatLai_nhacBuGioDaLoConTrongKhung() {
        val morning = ReminderSlot(8 * 60, listOf(ReminderEntry(1, "2026-12-01"), ReminderEntry(2, "2026-12-01")))
        val late = ReminderSlot(23 * 60 + 30, listOf(ReminderEntry(3, "2026-12-01")))
        val slots = listOf(morning, late)
        fun missed(now: Long, handled: HandledDay? = null, snoozes: List<PendingSnooze> = emptyList()) =
            ReminderLogic.missedSlots(slots, handled, snoozes, now, vn).map { (s, day) -> s.timeOfDayMinutes to day }

        // Máy tắt lúc 8:00, bật lại 8:10: nhắc bù; hết khung (10:01) thì thôi; chưa tới giờ thì không.
        assertEquals(listOf(8 * 60 to "2026-12-05"), missed(at(5, 8, 10)))
        assertTrue(missed(at(5, 10, 1)).isEmpty())
        assertTrue(missed(at(5, 7, 59)).isEmpty())
        // Đã đánh dấu một lịch thì vẫn còn lịch kia; đánh dấu hết thì thôi.
        assertEquals(1, missed(at(5, 8, 10), HandledDay("2026-12-05", setOf(1))).size)
        assertTrue(missed(at(5, 8, 10), HandledDay("2026-12-05", setOf(1, 2))).isEmpty())
        // Đang hoãn 30 phút: để lần nhắc lại lo.
        assertTrue(missed(at(5, 8, 10), snoozes = listOf(PendingSnooze(8 * 60, "2026-12-05", at(5, 8, 35)))).isEmpty())
        // Qua nửa đêm: giờ 23:30 tính cho hôm trước; lịch chỉ bắt đầu hôm nay thì hôm trước không có gì.
        assertEquals(listOf(23 * 60 + 30 to "2026-12-05"), missed(at(6, 0, 20)))
        val fromToday = listOf(ReminderSlot(23 * 60 + 30, listOf(ReminderEntry(3, "2026-12-06"))))
        assertTrue(ReminderLogic.missedSlots(fromToday, null, emptyList(), at(6, 0, 20), vn).isEmpty())
    }

    @Test
    fun encodeDecodeNhacLai() {
        val list = listOf(PendingSnooze(1290, "2026-12-05", 1_000L), PendingSnooze(480, "2026-12-06", 2_000L))
        assertEquals(list, ReminderLogic.decodeSnoozes(ReminderLogic.encodeSnoozes(list)))
        assertTrue(ReminderLogic.decodeSnoozes(null).isEmpty())
        assertTrue(ReminderLogic.decodeSnoozes("").isEmpty())
        assertTrue(ReminderLogic.decodeSnoozes("hỏng").isEmpty())
    }

    // Thông báo "Có sản phẩm sắp hết" (đặc tả planner, đợt 2).
    @Test
    fun sapHet_chuongChin_gioSangNgayBatDauHoacSangMaiNeuDaQuaChinGio() {
        val entries = listOf(LowStockEntry(7, "2026-12-05"), LowStockEntry(8, "2026-12-09"))
        // 08:00 ngày 05: 9 giờ sáng hôm nay. Sau 9 giờ: 9 giờ sáng mai.
        assertEquals(at(5, 9, 0), ReminderLogic.nextLowStockAlarmMillis(entries, emptySet(), at(5, 8, 0), vn))
        assertEquals(at(6, 9, 0), ReminderLogic.nextLowStockAlarmMillis(entries, emptySet(), at(5, 9, 0), vn))
        assertEquals(at(6, 9, 0), ReminderLogic.nextLowStockAlarmMillis(entries, emptySet(), at(5, 14, 0), vn))
        // Sản phẩm đầu đã báo: chờ ngày của sản phẩm sau.
        assertEquals(at(9, 9, 0), ReminderLogic.nextLowStockAlarmMillis(entries, setOf(7), at(5, 14, 0), vn))
        // Không còn gì chờ.
        assertNull(ReminderLogic.nextLowStockAlarmMillis(entries, setOf(7, 8), at(5, 14, 0), vn))
        assertNull(ReminderLogic.nextLowStockAlarmMillis(emptyList(), emptySet(), at(5, 14, 0), vn))
        assertEquals(9, ReminderLogic.LOW_STOCK_HOUR)
        assertEquals("Có sản phẩm sắp hết", ReminderLogic.TEXT_LOW_STOCK_TITLE)
        assertEquals("Mở app để xem kho.", ReminderLogic.TEXT_LOW_STOCK_BODY)
    }

    @Test
    fun sapHet_chiBaoSanPhamDenNgayVaChuaBao_nhoLaiDuocKhiNhapThemHang() {
        val entries = listOf(LowStockEntry(7, "2026-12-05"), LowStockEntry(8, "2026-12-09"), LowStockEntry(9, "2026-12-04"))
        assertEquals(listOf(7, 9), ReminderLogic.lowStockDue(entries, emptySet(), "2026-12-05").map { it.productId })
        assertEquals(listOf(9), ReminderLogic.lowStockDue(entries, setOf(7), "2026-12-05").map { it.productId })
        assertEquals(listOf(7, 8, 9), ReminderLogic.lowStockDue(entries, emptySet(), "2026-12-09").map { it.productId })
        // Sản phẩm 7 đã báo; app nói giờ chỉ sản phẩm 9 đang sắp hết (7 đã nhập thêm hàng): 7 được quên.
        assertEquals(setOf(9), ReminderLogic.pruneFired(setOf(7, 9), setOf(9)))
        assertEquals(setOf(7), ReminderLogic.pruneFired(setOf(7), setOf(7, 9)))
        assertTrue(ReminderLogic.pruneFired(setOf(7), emptySet()).isEmpty())
    }

    @Test
    fun encodeDecodeSapHet() {
        val entries = listOf(LowStockEntry(7, "2026-12-05"), LowStockEntry(8, "2026-12-09"))
        assertEquals(entries, ReminderLogic.decodeLowStock(ReminderLogic.encodeLowStock(entries)))
        // Dòng chữ trên thông báo (có thể chứa '|') giữ nguyên qua mã hóa; nội dung mỗi sản phẩm một dòng.
        val named = listOf(
            LowStockEntry(7, "2026-12-05", "Bluebonnet Chelated Magnesium: còn 12 viên"),
            LowStockEntry(8, "2026-12-09", "A | B: còn 3 viên"),
            LowStockEntry(9, "2026-12-09"),
        )
        assertEquals(named, ReminderLogic.decodeLowStock(ReminderLogic.encodeLowStock(named)))
        assertEquals(
            "Bluebonnet Chelated Magnesium: còn 12 viên\nA | B: còn 3 viên",
            ReminderLogic.lowStockBody(named),
        )
        assertEquals(ReminderLogic.TEXT_LOW_STOCK_BODY, ReminderLogic.lowStockBody(entries))
        assertTrue(ReminderLogic.decodeLowStock(null).isEmpty())
        assertTrue(ReminderLogic.decodeLowStock("hỏng").isEmpty())
        assertEquals(setOf(3, 1), ReminderLogic.decodeIds(ReminderLogic.encodeIds(setOf(3, 1))))
        assertTrue(ReminderLogic.decodeIds("").isEmpty())
        assertTrue(ReminderLogic.decodeIds(null).isEmpty())
    }

    // Lịch theo thứ (đặc tả planner, đợt 3).
    @Test
    fun thuCuaNgay_haiLaKhong_chuNhatLaSau() {
        // 07/12/2026 thứ hai, 08/12 thứ ba, 12/12 thứ bảy, 13/12 chủ nhật.
        assertEquals(0, ReminderLogic.weekdayIndex("2026-12-07"))
        assertEquals(1, ReminderLogic.weekdayIndex("2026-12-08"))
        assertEquals(5, ReminderLogic.weekdayIndex("2026-12-12"))
        assertEquals(6, ReminderLogic.weekdayIndex("2026-12-13"))
        assertEquals(1, ReminderLogic.weekdayIndex("2027-01-05"))
    }

    @Test
    fun lichTheoThu_chiNhacVaoCacThuDaChon() {
        val mwf = 1 or 4 or 16 // thứ 2, 4, 6
        val e = ReminderEntry(1, "2026-11-01", null, null, mwf)
        assertTrue(e.activeOn("2026-12-07"))
        assertFalse(e.activeOn("2026-12-08"))
        assertTrue(e.activeOn("2026-12-09"))
        assertFalse(e.activeOn("2026-12-12"))
        assertFalse(e.activeOn("2026-12-13"))
        // Kết thúc trước ngày trúng thứ thì không nhắc nữa.
        val ended = e.copy(validTo = "2026-12-09")
        assertTrue(ended.activeOn("2026-12-07"))
        assertFalse(ended.activeOn("2026-12-09"))
        // Hai lịch cùng giờ, thứ khác nhau: mỗi ngày chỉ nhắc lịch trúng thứ.
        val s = slot(420, e, ReminderEntry(2, "2026-11-01", null, null, 2 or 8))
        assertEquals(listOf(1), ReminderLogic.dueEntries(s, "2026-12-07", null).map { it.scheduleId })
        assertEquals(listOf(2), ReminderLogic.dueEntries(s, "2026-12-08", null).map { it.scheduleId })
        assertTrue(ReminderLogic.dueEntries(s, "2026-12-12", null).isEmpty())
    }

    @Test
    fun encodeDecodeLichGomThuVaDocDuocDuLieuCu() {
        val s = slot(420, ReminderEntry(1, "2026-11-01", null, "Sắt, B12", 21), ReminderEntry(2, "2026-11-01", "2026-12-31"))
        val back = ReminderLogic.decodeSlots(ReminderLogic.encodeSlots(listOf(s)))
        assertEquals(listOf(21, ReminderLogic.ALL_WEEKDAYS), back.single().entries.map { it.weekdays })
        assertEquals("Sắt, B12", back.single().entries[0].name)
        // Dòng cũ chưa có thứ: mỗi ngày.
        val old = ReminderLogic.decodeSlots("480,7,2026-11-01,,")
        assertEquals(ReminderLogic.ALL_WEEKDAYS, old.single().entries.single().weekdays)
        // Thứ hỏng thì coi là mỗi ngày.
        val bad = ReminderLogic.decodeSlots("480,7,2026-11-01,,,0")
        assertEquals(ReminderLogic.ALL_WEEKDAYS, bad.single().entries.single().weekdays)
    }

    @Test
    fun fallbackToToastKhiTatThongBaoHoacWidgetKhongCoThongBaoDangMo() {
        assertTrue(ReminderLogic.shouldFallbackToToast(notificationsEnabled = false, channelMuted = false, fromWidget = false, hasActiveNotice = true))
        assertTrue(ReminderLogic.shouldFallbackToToast(notificationsEnabled = true, channelMuted = true, fromWidget = false, hasActiveNotice = true))
        assertTrue(ReminderLogic.shouldFallbackToToast(notificationsEnabled = true, channelMuted = false, fromWidget = true, hasActiveNotice = false))
        assertFalse(ReminderLogic.shouldFallbackToToast(notificationsEnabled = true, channelMuted = false, fromWidget = true, hasActiveNotice = true))
        assertFalse(ReminderLogic.shouldFallbackToToast(notificationsEnabled = true, channelMuted = false, fromWidget = false, hasActiveNotice = false))
    }

    @Test
    fun lanDaKeuKhongKeuLaiKhiDoiMuiGioLui() {
        assertEquals("2026-12-20", ReminderLogic.previousDay("2026-12-21"))
        assertEquals("2026-12-31", ReminderLogic.previousDay("2027-01-01"))
        val key = ReminderLogic.rungKey(ReminderLogic.RUNG_DOSE, 23 * 60 + 19, "2026-12-21")
        assertEquals("dose:1399:2026-12-21", key)
        // Kêu ở Tokyo, về giờ Việt Nam vẫn là ngày 21: khóa còn, chuông đặt lại không kêu lần hai.
        val rung = ReminderLogic.addRung(setOf("dose:480:2026-12-18", "water:3:2026-12-20"), key, "2026-12-21")
        assertEquals(setOf("water:3:2026-12-20", key), rung)
        assertTrue(key in ReminderLogic.decodeRung(ReminderLogic.encodeRung(rung)))
        assertEquals(emptySet<String>(), ReminderLogic.decodeRung(null))
        assertEquals(emptySet<String>(), ReminderLogic.decodeRung("hỏng,a:b"))
        // Bỏ giờ hay tắt nhắc: chỉ quên lần của loại đó và giờ đó.
        assertEquals(setOf("water:3:2026-12-20"), ReminderLogic.keepRung(rung, ReminderLogic.RUNG_DOSE, setOf(480)))
        assertEquals(rung, ReminderLogic.keepRung(rung, ReminderLogic.RUNG_DOSE, setOf(1399)))
        assertEquals(setOf(key), ReminderLogic.keepRung(rung, ReminderLogic.RUNG_WATER, emptySet()))
    }
}
