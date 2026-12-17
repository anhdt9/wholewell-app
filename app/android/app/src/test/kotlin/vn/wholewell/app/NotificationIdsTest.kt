package vn.wholewell.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** Mã thông báo không trùng nhau (rà soát logic các luồng 17/12/2026, mục 4: nhắc nước từng đè nhắc hết hạn). */
class NotificationIdsTest {
    @Test
    fun moiMaThongBao_khacNhau() {
        val doses = (0 until 24 * 60).map(NotificationIds::forDoseTime)
        val all = NotificationIds.fixed + doses
        assertEquals(all.size, all.toSet().size)
        assertEquals(
            listOf(NotificationIds.WATER, NotificationIds.WORKOUT),
            listOf(WaterReminderScheduler.NOTIF_ID, WorkoutReminderScheduler.NOTIF_ID),
        )
    }

    @Test
    fun soGocMaYeuCau_cachNhau() {
        val bases = NotificationIds.requestBases.sorted()
        assertTrue(bases.zipWithNext().all { (a, b) -> b - a >= 1000 })
    }
}
