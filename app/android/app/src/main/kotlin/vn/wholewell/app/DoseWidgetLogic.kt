package vn.wholewell.app

import java.util.Calendar
import java.util.TimeZone

sealed class DoseWidgetState {
    object NoSchedule : DoseWidgetState()
    object NothingToday : DoseWidgetState()
    object DoneToday : DoseWidgetState()
    object Stale : DoseWidgetState()
    data class Next(val minutes: Int, val ids: List<Int>, val count: Int, val overdue: Boolean) : DoseWidgetState()
}

/** Mỗi nhóm trong khung là các mã lịch của một sản phẩm. */
object DoseWidgetLogic {
    fun state(
        slots: Map<Int, List<List<Int>>>,
        hasSchedule: Boolean,
        snapshotDay: String?,
        handled: Set<Int>,
        today: String,
        minutes: Int,
    ): DoseWidgetState {
        if (snapshotDay != null && snapshotDay != today) return DoseWidgetState.Stale
        if (!hasSchedule) return DoseWidgetState.NoSchedule
        if (slots.isEmpty()) return DoseWidgetState.NothingToday
        for ((time, groups) in slots.toSortedMap()) {
            val pending = groups.map { group -> group.filterNot(handled::contains) }.filter { it.isNotEmpty() }
            if (pending.isNotEmpty()) return DoseWidgetState.Next(time, pending.flatten(), pending.size, minutes > time)
        }
        return DoseWidgetState.DoneToday
    }

    fun nextRefreshMillis(state: DoseWidgetState, now: Long, zone: TimeZone = TimeZone.getDefault()): Long? {
        if (state == DoseWidgetState.Stale || state == DoseWidgetState.NoSchedule) return null
        val next = Calendar.getInstance(zone).apply {
            timeInMillis = now
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (state is DoseWidgetState.Next && !state.overdue) {
                set(Calendar.HOUR_OF_DAY, state.minutes / 60)
                set(Calendar.MINUTE, state.minutes % 60)
                add(Calendar.MINUTE, 1)
            } else {
                add(Calendar.DAY_OF_YEAR, 1)
            }
        }
        return next.timeInMillis
    }

    fun actionButtonText(count: Int): String = if (count == 1) "Đã uống" else "Đã uống cả $count"

    /** Nhãn TalkBack cho nút ghi nhanh trên widget, nêu rõ giờ uống. */
    fun actionButtonDescription(minutes: Int, count: Int): String =
        "${actionButtonText(count)}, lần ${ReminderLogic.formatHhMm(minutes)}"

    fun matches(state: DoseWidgetState, minutes: Int, ids: List<Int>): Boolean =
        state is DoseWidgetState.Next && state.minutes == minutes && state.ids == ids
}
