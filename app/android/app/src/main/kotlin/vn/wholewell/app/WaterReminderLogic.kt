package vn.wholewell.app

import java.util.Calendar
import java.util.TimeZone

/**
 * Một giờ uống nước cần nhắc (đặc tả water-schedule): mã giờ, phút trong ngày, lượng đã định dạng ("200 ml"), ngày đầu
 * tiên giờ có hiệu lực (`YYYY-MM-DD`).
 */
data class WaterSlotEntry(val slotId: Int, val timeOfDayMinutes: Int, val amountText: String, val startsOn: String)

/** Chuông uống nước: giờ [slot] của ngày [day], kêu lúc [triggerAt]. */
data class WaterAlarm(val slot: WaterSlotEntry, val day: String, val triggerAt: Long)

/** Lần "Nhắc sau 30 phút" của nước đang chờ; mỗi lúc nhiều nhất một. */
data class PendingWaterSnooze(val slotId: Int, val day: String, val atMillis: Long)

/** Phần thuần Kotlin của nhắc uống nước (test JVM). Giờ đã đánh dấu lưu như [HandledDay] với mã giờ nước. */
object WaterReminderLogic {
    const val TEXT_LOG_FAILED = "Chưa ghi được lần uống nước. Chạm để ghi trong app."

    fun title(minutesOfDay: Int): String = "Đến giờ uống nước · ${ReminderLogic.formatHhMm(minutesOfDay)}"

    /** Toast khi ghi xong từ nút "Đã uống". */
    fun loggedToast(amountText: String): String = "Đã ghi $amountText nước"

    private fun dayTimeMillis(day: String, minutesOfDay: Int, timeZone: TimeZone): Long {
        val (y, m, d) = day.split('-').map { it.toInt() }
        return Calendar.getInstance(timeZone).apply {
            clear()
            set(y, m - 1, d, minutesOfDay / 60, minutesOfDay % 60, 0)
        }.timeInMillis
    }

    /**
     * Mã của lần nhắc trong danh sách đã kêu ([ReminderLogic.rungKey]): giờ trong ngày, như nhắc bổ sung và nhắc tập.
     * Hai giờ uống nước không trùng giờ, nên dời một giờ chưa đánh dấu sang giờ khác là lần nhắc mới và được kêu; chỉ
     * đổi lượng, đổi múi giờ hay chỉnh giờ máy lùi lại thì vẫn là lần đã kêu (kiểm toán S24 22/12/2026, mục 5).
     */
    fun rungId(slot: WaterSlotEntry): Int = slot.timeOfDayMinutes

    /** Mã của các giờ còn nhắc: các lần đã kêu khác (giờ đã bỏ, giờ cũ của giờ vừa dời) được quên. */
    fun rungIds(slots: List<WaterSlotEntry>): Set<Int> = slots.map(::rungId).toSet()

    fun isHandled(slotId: Int, day: String, handled: HandledDay?): Boolean =
        handled != null && handled.day == day && slotId in handled.scheduleIds

    /**
     * Chuông kế tiếp sau [nowMillis]: giờ sớm nhất còn lại của hôm nay (đã có hiệu lực, chưa đánh dấu), không có thì giờ
     * sớm nhất của những ngày sau. Null khi không có giờ nào.
     */
    fun nextAlarm(
        slots: List<WaterSlotEntry>,
        handled: HandledDay?,
        nowMillis: Long,
        timeZone: TimeZone = TimeZone.getDefault(),
    ): WaterAlarm? {
        if (slots.isEmpty()) return null
        var day = ReminderLogic.dayKey(nowMillis, timeZone)
        // Giờ mới chỉ có từ ngày mai là xa nhất; một tuần dư ra để không bao giờ lặp vô hạn.
        repeat(8) {
            val next = slots
                .filter { it.startsOn <= day && !isHandled(it.slotId, day, handled) }
                .map { WaterAlarm(it, day, dayTimeMillis(day, it.timeOfDayMinutes, timeZone)) }
                .filter { it.triggerAt > nowMillis }
                .minByOrNull { it.triggerAt }
            if (next != null) return next
            day = ReminderLogic.nextDay(day)
        }
        return null
    }

    /**
     * Có hiện thông báo của [slot] cho ngày [day] lúc [nowMillis]: giờ còn trong danh sách và có hiệu lực, chưa đánh dấu,
     * đã tới giờ (giờ vừa bị dời muộn hơn thì chưa) và chưa quá 2 giờ sau giờ hẹn (chuông tới trễ, vd. máy vừa bật lại).
     */
    fun shouldShow(
        slot: WaterSlotEntry?,
        day: String,
        handled: HandledDay?,
        nowMillis: Long,
        timeZone: TimeZone = TimeZone.getDefault(),
    ): Boolean = slot != null &&
        slot.startsOn <= day &&
        !isHandled(slot.slotId, day, handled) &&
        nowMillis >= dayTimeMillis(day, slot.timeOfDayMinutes, timeZone) &&
        nowMillis <= ReminderLogic.snoozeWindowEndMillis(slot.timeOfDayMinutes, day, timeZone)

    /** Lần nhắc lại còn đáng đặt lại sau khi máy khởi động lại: trong khung 2 giờ của giờ đó. */
    fun rearmSnooze(
        pending: PendingWaterSnooze?,
        slots: List<WaterSlotEntry>,
        nowMillis: Long,
        timeZone: TimeZone = TimeZone.getDefault(),
    ): PendingWaterSnooze? {
        val slot = slots.firstOrNull { it.slotId == pending?.slotId } ?: return null
        val end = ReminderLogic.snoozeWindowEndMillis(slot.timeOfDayMinutes, pending!!.day, timeZone)
        val at = maxOf(pending.atMillis, nowMillis + ReminderLogic.SNOOZE_REARM_MILLIS)
        return if (at <= end) pending.copy(atMillis = at) else null
    }

    /** Dòng "mã|phút|ngày bắt đầu|lượng"; lượng ở cuối nên có thể chứa '|'. */
    fun encodeSlots(slots: List<WaterSlotEntry>): String =
        slots.joinToString("\n") { "${it.slotId}|${it.timeOfDayMinutes}|${it.startsOn}|${it.amountText.replace('\n', ' ')}" }

    fun decodeSlots(raw: String?): List<WaterSlotEntry> = raw.orEmpty().lines().mapNotNull { line ->
        val parts = line.split('|', limit = 4)
        if (parts.size < 4) return@mapNotNull null
        WaterSlotEntry(
            parts[0].toIntOrNull() ?: return@mapNotNull null,
            parts[1].toIntOrNull() ?: return@mapNotNull null,
            parts[3],
            parts[2],
        )
    }

    fun encodeSnooze(pending: PendingWaterSnooze?): String =
        if (pending == null) "" else "${pending.slotId}|${pending.day}|${pending.atMillis}"

    fun decodeSnooze(raw: String?): PendingWaterSnooze? {
        val parts = raw.orEmpty().split('|')
        if (parts.size != 3) return null
        return PendingWaterSnooze(
            parts[0].toIntOrNull() ?: return null,
            parts[1],
            parts[2].toLongOrNull() ?: return null,
        )
    }
}
