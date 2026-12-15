package vn.wholewell.app

import java.util.Calendar
import java.util.TimeZone

/**
 * Một lịch tập cần nhắc (đặc tả planner, đợt 4): mã lịch, phút trong ngày, hiệu lực `[validFrom, validTo)`, mặt nạ thứ
 * (bit 0 là thứ hai) và dòng dưới của thông báo ("2 hoạt động · 60 phút").
 */
data class WorkoutPlanEntry(
    val planId: Int,
    val timeOfDayMinutes: Int,
    val validFrom: String,
    val validTo: String?,
    val weekdays: Int,
    val text: String,
) {
    fun runsOn(day: String): Boolean =
        validFrom <= day && (validTo == null || validTo > day) && (weekdays shr ReminderLogic.weekdayIndex(day)) and 1 == 1
}

/** Chuông nhắc tập: các lịch [plans] cùng giờ của ngày [day], kêu lúc [triggerAt]. */
data class WorkoutAlarm(val plans: List<WorkoutPlanEntry>, val day: String, val triggerAt: Long)

/** Phần thuần Kotlin của nhắc tập (test JVM). Lịch đã đánh dấu lưu như [HandledDay] với mã lịch tập. */
object WorkoutReminderLogic {
    fun title(minutesOfDay: Int): String = "Đến giờ tập · ${ReminderLogic.formatHhMm(minutesOfDay)}"

    private fun dayTimeMillis(day: String, minutesOfDay: Int, timeZone: TimeZone): Long {
        val (y, m, d) = day.split('-').map { it.toInt() }
        return Calendar.getInstance(timeZone).apply {
            clear()
            set(y, m - 1, d, minutesOfDay / 60, minutesOfDay % 60, 0)
        }.timeInMillis
    }

    private fun isHandled(planId: Int, day: String, handled: HandledDay?): Boolean =
        handled != null && handled.day == day && planId in handled.scheduleIds

    /** Các lịch của [day] ở giờ [minutesOfDay] còn cần nhắc: chạy ngày đó, chưa đánh dấu. */
    fun due(plans: List<WorkoutPlanEntry>, day: String, minutesOfDay: Int, handled: HandledDay?): List<WorkoutPlanEntry> =
        plans.filter { it.timeOfDayMinutes == minutesOfDay && it.runsOn(day) && !isHandled(it.planId, day, handled) }

    /**
     * Chuông kế tiếp sau [nowMillis]: giờ sớm nhất còn lại của hôm nay (lịch chạy ngày đó, chưa đánh dấu), không có thì
     * của những ngày sau, tối đa 8 ngày (đủ một vòng thứ). Null khi không có lịch nào.
     */
    fun nextAlarm(
        plans: List<WorkoutPlanEntry>,
        handled: HandledDay?,
        nowMillis: Long,
        timeZone: TimeZone = TimeZone.getDefault(),
    ): WorkoutAlarm? {
        if (plans.isEmpty()) return null
        var day = ReminderLogic.dayKey(nowMillis, timeZone)
        repeat(8) {
            val next = plans
                .filter { it.runsOn(day) && !isHandled(it.planId, day, handled) }
                .map { it.timeOfDayMinutes }
                .distinct()
                .map { it to dayTimeMillis(day, it, timeZone) }
                .filter { it.second > nowMillis }
                .minByOrNull { it.second }
            if (next != null) return WorkoutAlarm(due(plans, day, next.first, handled), day, next.second)
            day = ReminderLogic.nextDay(day)
        }
        return null
    }

    /**
     * Có hiện thông báo của giờ [minutesOfDay] ngày [day] lúc [nowMillis]: còn lịch cần nhắc, đã tới giờ và chưa quá 2
     * giờ sau giờ hẹn (chuông tới trễ, vd. máy vừa bật lại).
     */
    fun shouldShow(
        plans: List<WorkoutPlanEntry>,
        day: String,
        minutesOfDay: Int,
        handled: HandledDay?,
        nowMillis: Long,
        timeZone: TimeZone = TimeZone.getDefault(),
    ): Boolean = due(plans, day, minutesOfDay, handled).isNotEmpty() &&
        nowMillis >= dayTimeMillis(day, minutesOfDay, timeZone) &&
        nowMillis <= ReminderLogic.snoozeWindowEndMillis(minutesOfDay, day, timeZone)

    /** Dòng dưới của thông báo: một lịch thì chữ của lịch đó; nhiều lịch cùng giờ thì nối bằng " · ". */
    fun body(plans: List<WorkoutPlanEntry>): String = plans.joinToString(" · ") { it.text }

    /** Dòng "mã|phút|từ|đến|thứ|chữ"; chữ ở cuối nên có thể chứa '|'. */
    fun encode(plans: List<WorkoutPlanEntry>): String = plans.joinToString("\n") {
        "${it.planId}|${it.timeOfDayMinutes}|${it.validFrom}|${it.validTo.orEmpty()}|${it.weekdays}|" +
            it.text.replace('\n', ' ')
    }

    fun decode(raw: String?): List<WorkoutPlanEntry> = raw.orEmpty().lines().mapNotNull { line ->
        val p = line.split('|', limit = 6)
        if (p.size < 6) return@mapNotNull null
        WorkoutPlanEntry(
            p[0].toIntOrNull() ?: return@mapNotNull null,
            p[1].toIntOrNull() ?: return@mapNotNull null,
            p[2],
            p[3].ifEmpty { null },
            p[4].toIntOrNull()?.takeIf { it in 1..ReminderLogic.ALL_WEEKDAYS } ?: ReminderLogic.ALL_WEEKDAYS,
            p[5],
        )
    }
}
