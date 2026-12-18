package vn.wholewell.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ReminderLogQueueTest {
    private val queue = ReminderLogQueue()

    private fun add(tod: Int = 1275, tappedAt: Long = 1_000L) = queue.add("2026-12-04", tod, listOf(1, 2), tappedAt)

    @Test
    fun layTheoThuTuBam_moiYeuCauMotLan() {
        val first = add(tod = 420, tappedAt = 5_000L)
        val second = add(tod = 1275)
        assertEquals(5_000L + ReminderLogic.LOG_TIMEOUT_MILLIS, first.deadlineMillis)
        assertEquals(listOf(first.id, second.id), queue.waitingIds())
        assertEquals(first, queue.take())
        assertEquals(second, queue.take())
        assertNull(queue.take())
        assertTrue(queue.waitingIds().isEmpty())
    }

    @Test
    fun lanBamUongNuocMangGioVaLuong() {
        // Thông báo uống nước (đặc tả water-schedule): không có lịch nào, chỉ có giờ uống nước và lượng trên thông báo.
        val water = WaterLogTarget(7, "200 ml")
        val job = queue.add("2026-12-10", 600, emptyList(), 1_000L, water)
        assertEquals(water, queue.take()!!.water)
        assertEquals(job to LogNotice.CONFIRM, queue.complete(job.id, PbReminderLogResult.LOGGED, 1))
        assertNull("lần uống bổ sung không mang giờ nước", add().water)
    }

    @Test
    fun ketQuaTrongHan() {
        // Kết quả, số lần vừa ghi cần báo, việc làm với thông báo.
        val cases = listOf(
            Triple(PbReminderLogResult.LOGGED, 2, LogNotice.CONFIRM),
            // Thông báo cảnh báo đã báo việc ghi: chỉ đóng thông báo nhắc.
            Triple(PbReminderLogResult.LOGGED, 0, LogNotice.CLOSE),
            Triple(PbReminderLogResult.NOTHING_TO_LOG, 0, LogNotice.CLOSE),
            Triple(PbReminderLogResult.NEEDS_EXPIRED_CHOICE, 0, LogNotice.EXPIRED_BOX),
            Triple(PbReminderLogResult.FAILED, 0, LogNotice.NOT_LOGGED),
        )
        for ((result, count, notice) in cases) {
            val job = add()
            queue.take()
            assertEquals(job to notice, queue.complete(job.id, result, count))
            // Đã có kết quả: hết hạn không báo gì thêm, kết quả lặp bị bỏ.
            assertNull(queue.expire(job.id))
            assertNull(queue.complete(job.id, result, count))
        }
    }

    @Test
    fun quaHanTruocKhiLay_khongBaoGioGhi() {
        val job = add()
        assertEquals(job, queue.expire(job.id))
        assertNull(queue.take())
        assertTrue(queue.waitingIds().isEmpty())
        assertNull(queue.expire(job.id))
        assertNull(queue.complete(job.id, PbReminderLogResult.LOGGED, 1))
    }

    @Test
    fun quaHanSauKhiLay_ketQuaMuonSuaLaiThongBao() {
        val cases = listOf(
            // Thật ra đã ghi: thay thông báo "Chưa ghi được" bằng "Đã ghi", hoặc đóng nếu không có gì cần báo.
            Triple(PbReminderLogResult.LOGGED, 1, LogNotice.CONFIRM),
            Triple(PbReminderLogResult.LOGGED, 0, LogNotice.CLOSE),
            Triple(PbReminderLogResult.NEEDS_EXPIRED_CHOICE, 0, LogNotice.EXPIRED_BOX),
            Triple(PbReminderLogResult.FAILED, 0, LogNotice.KEEP),
        )
        for ((result, count, notice) in cases) {
            val job = add()
            queue.take()
            assertNotNull(queue.expire(job.id))
            assertNull(queue.expire(job.id))
            assertEquals(job to notice, queue.complete(job.id, result, count))
        }
    }

    @Test
    fun yeuCauTuWidgetGiuCoFromWidgetQuaQueue() {
        val fromNotif = add()
        assertFalse(fromNotif.fromWidget)
        val fromWidget = queue.add("2026-12-04", 480, listOf(3), 2_000L, fromWidget = true)
        assertTrue(fromWidget.fromWidget)
        assertEquals(fromNotif, queue.take())
        assertEquals(fromWidget, queue.take())
        assertEquals(fromWidget to LogNotice.NOT_LOGGED, queue.complete(fromWidget.id, PbReminderLogResult.FAILED, 0))
    }
}
