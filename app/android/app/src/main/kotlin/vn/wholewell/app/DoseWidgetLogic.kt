package vn.wholewell.app

import java.util.Calendar
import java.util.TimeZone

data class DoseItemDetail(
    val name: String,
    val title: String,
    val parts: List<String> = emptyList(),
)

enum class WidgetTone { SERIES2, WARNING, BRAND, NEUTRAL }

data class DoseWidgetDisplay(
    val chipText: String,
    val statusText: String,
    val titleText: String,
    val detailText: String?,
    val tone: WidgetTone,
)

sealed class DoseWidgetState {
    object NoSchedule : DoseWidgetState()
    object NothingToday : DoseWidgetState()
    object DoneToday : DoseWidgetState()
    object Stale : DoseWidgetState()
    data class Next(
        val minutes: Int,
        val ids: List<Int>,
        val count: Int,
        val overdue: Boolean,
        val productLine: String? = null,
        val detailLine: String? = null,
    ) : DoseWidgetState()
}

/** Mỗi nhóm trong khung là các mã lịch của một sản phẩm. */
object DoseWidgetLogic {
    private const val MAX_DETAIL_PARTS = 3

    fun state(
        slots: Map<Int, List<List<Int>>>,
        hasSchedule: Boolean,
        snapshotDay: String?,
        handled: Set<Int>,
        today: String,
        minutes: Int,
        details: Map<Int, DoseItemDetail> = emptyMap(),
    ): DoseWidgetState {
        if (snapshotDay != null && snapshotDay != today) return DoseWidgetState.Stale
        if (!hasSchedule) return DoseWidgetState.NoSchedule
        if (slots.isEmpty()) return DoseWidgetState.NothingToday
        for ((time, groups) in slots.toSortedMap()) {
            val pending = groups.map { group -> group.filterNot(handled::contains) }.filter { it.isNotEmpty() }
            if (pending.isNotEmpty()) {
                val (productLine, detailLine) = formatPendingLines(pending, pending.size, details)
                return DoseWidgetState.Next(time, pending.flatten(), pending.size, minutes > time, productLine, detailLine)
            }
        }
        return DoseWidgetState.DoneToday
    }

    private fun formatPendingLines(
        pendingGroups: List<List<Int>>,
        count: Int,
        details: Map<Int, DoseItemDetail>,
    ): Pair<String?, String?> {
        val grouped = pendingGroups.map { group -> group.mapNotNull(details::get) }.filter { it.isNotEmpty() }
        if (grouped.isEmpty()) return null to null
        val productLine = if (grouped.size == 1) {
            val items = grouped.single()
            val first = items.first()
            if (items.size == 1 || first.name.isBlank()) first.title else "${first.name} · ${items.size} lần"
        } else {
            val names = grouped.map { it.first().name.trim() }.filter { it.isNotEmpty() }.distinct()
            if (names.isNotEmpty()) "${names.take(2).joinToString(", ")} · $count loại" else "$count loại"
        }
        val detailLine = formatPartsLine(grouped.flatten().flatMap { it.parts })
        return productLine to detailLine
    }

    fun formatPartsLine(parts: List<String>, maxItems: Int = MAX_DETAIL_PARTS): String? {
        val clean = parts.map { it.trim() }.filter { it.isNotEmpty() }.distinct()
        if (clean.isEmpty()) return null
        if (clean.size <= maxItems) return clean.joinToString(" · ")
        return "${clean.take(maxItems).joinToString(" · ")} · +${clean.size - maxItems} chất"
    }

    fun present(state: DoseWidgetState): DoseWidgetDisplay = when (state) {
        is DoseWidgetState.Next -> DoseWidgetDisplay(
            chipText = ReminderLogic.formatHhMm(state.minutes),
            statusText = when {
                state.overdue && state.count > 1 -> "Chưa đánh dấu · ${state.count} loại"
                state.overdue -> "Chưa đánh dấu"
                state.count > 1 -> "Tiếp theo · ${state.count} loại"
                else -> "Tiếp theo"
            },
            titleText = state.productLine ?: if (state.count == 1) "1 sản phẩm" else "${state.count} sản phẩm",
            detailText = state.detailLine,
            tone = if (state.overdue) WidgetTone.WARNING else WidgetTone.SERIES2,
        )
        DoseWidgetState.DoneToday -> DoseWidgetDisplay(
            chipText = "Hôm nay",
            statusText = "✓ Đã xong",
            titleText = "Đã hoàn thành hôm nay",
            detailText = "Chạm để xem lịch uống",
            tone = WidgetTone.BRAND,
        )
        DoseWidgetState.NothingToday -> DoseWidgetDisplay(
            chipText = "Hôm nay",
            statusText = "Nghỉ",
            titleText = "Hôm nay không có lần uống",
            detailText = "Chạm để xem lịch uống",
            tone = WidgetTone.NEUTRAL,
        )
        DoseWidgetState.NoSchedule -> DoseWidgetDisplay(
            chipText = "Lịch uống",
            statusText = "Trống",
            titleText = "Chưa có lịch uống",
            detailText = "Chạm để đặt lịch bổ sung",
            tone = WidgetTone.NEUTRAL,
        )
        DoseWidgetState.Stale -> DoseWidgetDisplay(
            chipText = "Hôm nay",
            statusText = "Cần làm mới",
            titleText = "Mở app để tải lịch hôm nay",
            detailText = "Chạm để mở Lần uống hôm nay",
            tone = WidgetTone.NEUTRAL,
        )
    }

    fun contentDescription(display: DoseWidgetDisplay): String =
        listOfNotNull("${display.chipText}, ${display.statusText}", display.titleText, display.detailText).joinToString(", ")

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
