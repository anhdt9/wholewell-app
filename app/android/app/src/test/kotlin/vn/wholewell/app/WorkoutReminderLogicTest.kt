package vn.wholewell.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.Calendar
import java.util.TimeZone

/** Nhắc tập (docs/specs/planner.md, đợt 4): chuông kế tiếp theo thứ, bỏ buổi đã đánh dấu, lúc hiện thông báo, mã hóa. */
class WorkoutReminderLogicTest {
    private val tz = TimeZone.getTimeZone("Asia/Ho_Chi_Minh")

    private fun at(day: Int, hour: Int, minute: Int = 0): Long = Calendar.getInstance(tz).apply {
        clear()
        set(2026, Calendar.DECEMBER, day, hour, minute, 0)
    }.timeInMillis

    /** Thứ 2, 4, 6 (14/12/2026 là thứ hai). */
    private val monWedFri = 1 or 4 or 16

    private val gym = WorkoutPlanEntry(1, 18 * 60, "2026-12-01", null, monWedFri, "2 hoạt động · 60 phút")
    private val walk = WorkoutPlanEntry(2, 18 * 60, "2026-12-01", "2026-12-17", ReminderLogic.ALL_WEEKDAYS, "1 hoạt động · 30 phút")

    private fun next(now: Long, handled: HandledDay? = null, plans: List<WorkoutPlanEntry> = listOf(gym)) =
        WorkoutReminderLogic.nextAlarm(plans, handled, now, tz)

    @Test
    fun chuongKeTiep_chiCacThuCoLich() {
        // Thứ hai 14/12, 17:30: kêu 18:00 hôm nay.
        assertEquals(WorkoutAlarm(listOf(gym), "2026-12-14", at(14, 18)), next(at(14, 17, 30)))
        // Qua 18:00 thứ hai: thứ ba không có lịch, kêu thứ tư 16/12.
        assertEquals(WorkoutAlarm(listOf(gym), "2026-12-16", at(16, 18)), next(at(14, 18, 1)))
        // Hôm nay đã tập (hay bỏ qua): sang buổi kế.
        assertEquals(at(16, 18), next(at(14, 9), HandledDay("2026-12-14", setOf(1)))!!.triggerAt)
        // Dấu của ngày khác không tính cho hôm nay.
        assertEquals(at(14, 18), next(at(14, 9), HandledDay("2026-12-13", setOf(1)))!!.triggerAt)
        assertNull(next(at(14, 9), plans = emptyList()))
    }

    @Test
    fun haiLichCungGio_motChuongNoiChu_lichHetHanKhongKeu() {
        val both = next(at(14, 17), plans = listOf(gym, walk))!!
        assertEquals(listOf(gym, walk), both.plans)
        assertEquals("2 hoạt động · 60 phút · 1 hoạt động · 30 phút", WorkoutReminderLogic.body(both.plans))
        // Thứ năm 17/12: lịch đi bộ đã hết (validTo 17/12), gym không chạy thứ năm: sang thứ sáu 18/12.
        assertEquals(WorkoutAlarm(listOf(gym), "2026-12-18", at(18, 18)), next(at(16, 19), plans = listOf(gym, walk)))
    }

    @Test
    fun lichBatDauSauNhieuNgay_vanCoChuong() {
        val daily = walk.copy(validTo = null)
        val in9 = daily.copy(planId = 3, validFrom = "2026-12-23")
        assertEquals(WorkoutAlarm(listOf(in9), "2026-12-23", at(23, 18)), next(at(14, 9), plans = listOf(in9)))
        // Sau 30 ngày, chỉ thứ 2, 4, 6: 13/01/2027 là thứ tư.
        val in30 = gym.copy(planId = 4, validFrom = "2027-01-12")
        assertEquals("2027-01-13", next(at(14, 9), plans = listOf(in30))!!.day)
        // Có lịch khác sắp hết hạn: buổi cuối của nó trước, sau đó tới lịch bắt đầu muộn.
        val ending = daily.copy(planId = 5, validTo = "2026-12-15")
        assertEquals("2026-12-14", next(at(14, 9), plans = listOf(ending, in30))!!.day)
        assertEquals("2027-01-13", next(at(14, 19), plans = listOf(ending, in30))!!.day)
        // Lịch đã kết thúc thì không còn chuông.
        assertNull(next(at(16, 9), plans = listOf(ending)))
    }

    @Test
    fun hienThongBao_tuDungGioToi2GioSau_chuaDanhDau() {
        val plans = listOf(gym)
        assertFalse(WorkoutReminderLogic.shouldShow(plans, "2026-12-14", 18 * 60, null, at(14, 17, 59), tz))
        assertTrue(WorkoutReminderLogic.shouldShow(plans, "2026-12-14", 18 * 60, null, at(14, 18), tz))
        assertTrue(WorkoutReminderLogic.shouldShow(plans, "2026-12-14", 18 * 60, null, at(14, 20), tz))
        assertFalse(WorkoutReminderLogic.shouldShow(plans, "2026-12-14", 18 * 60, null, at(14, 20, 1), tz))
        assertFalse(
            WorkoutReminderLogic.shouldShow(plans, "2026-12-14", 18 * 60, HandledDay("2026-12-14", setOf(1)), at(14, 18), tz),
        )
        // Thứ ba không có lịch.
        assertFalse(WorkoutReminderLogic.shouldShow(plans, "2026-12-15", 18 * 60, null, at(15, 18), tz))
    }

    @Test
    fun maHoa_giuNguyenChuCoDauGachDung() {
        val odd = gym.copy(text = "a|b")
        val plans = listOf(odd, walk)
        assertEquals(plans, WorkoutReminderLogic.decode(WorkoutReminderLogic.encode(plans)))
        assertEquals(emptyList<WorkoutPlanEntry>(), WorkoutReminderLogic.decode(null))
        assertEquals("Đến giờ tập · 18:00", WorkoutReminderLogic.title(18 * 60))
    }
}
