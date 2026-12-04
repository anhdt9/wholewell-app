package vn.wholewell.app

import org.junit.Assert.assertEquals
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
    fun ketQuaTrongHan() {
        val cases = mapOf(
            PbReminderLogResult.LOGGED to LogNotice.CLOSE,
            PbReminderLogResult.NOTHING_TO_LOG to LogNotice.CLOSE,
            PbReminderLogResult.NEEDS_EXPIRED_CHOICE to LogNotice.EXPIRED_BOX,
            PbReminderLogResult.FAILED to LogNotice.NOT_LOGGED,
        )
        for ((result, notice) in cases) {
            val job = add()
            queue.take()
            assertEquals(job to notice, queue.complete(job.id, result))
            // Đã có kết quả: hết hạn không báo gì thêm, kết quả lặp bị bỏ.
            assertNull(queue.expire(job.id))
            assertNull(queue.complete(job.id, result))
        }
    }

    @Test
    fun quaHanTruocKhiLay_khongBaoGioGhi() {
        val job = add()
        assertEquals(job, queue.expire(job.id))
        assertNull(queue.take())
        assertTrue(queue.waitingIds().isEmpty())
        assertNull(queue.expire(job.id))
        assertNull(queue.complete(job.id, PbReminderLogResult.LOGGED))
    }

    @Test
    fun quaHanSauKhiLay_ketQuaMuonSuaLaiThongBao() {
        val cases = mapOf(
            // Thật ra đã ghi: đóng thông báo "Chưa ghi được".
            PbReminderLogResult.LOGGED to LogNotice.CLOSE,
            PbReminderLogResult.NEEDS_EXPIRED_CHOICE to LogNotice.EXPIRED_BOX,
            PbReminderLogResult.FAILED to LogNotice.KEEP,
        )
        for ((result, notice) in cases) {
            val job = add()
            queue.take()
            assertNotNull(queue.expire(job.id))
            assertNull(queue.expire(job.id))
            assertEquals(job to notice, queue.complete(job.id, result))
        }
    }
}
