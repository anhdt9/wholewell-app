package vn.wholewell.app

import java.util.Calendar
import java.util.TimeZone

data class DoseItemDetail(
    val name: String,
    val title: String,
    val parts: List<String> = emptyList(),
)

enum class WidgetTone { SERIES2, WARNING, BRAND, NEUTRAL }

enum class WidgetDosePhase { EARLY_HIDDEN, EARLY_OFFER, IN_WINDOW, OVERDUE }

enum class WidgetButtonStyle { NONE, EARLY, PRIMARY, WARNING }

enum class WidgetActionMode { NONE, DIRECT_LOG, OPEN_CONFIRM }

data class DoseWidgetDisplay(
    val chipText: String,
    val statusText: String,
    val titleText: String,
    val detailText: String?,
    val tone: WidgetTone,
    val buttonText: String? = null,
    val buttonDescription: String? = null,
    val buttonStyle: WidgetButtonStyle = WidgetButtonStyle.NONE,
    val actionMode: WidgetActionMode = WidgetActionMode.NONE,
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
        val phase: WidgetDosePhase,
        val productLine: String? = null,
        val detailLine: String? = null,
    ) : DoseWidgetState() {
        val overdue: Boolean get() = phase == WidgetDosePhase.OVERDUE
    }
}

/** Mỗi nhóm trong khung là các mã lịch của một sản phẩm. */
object DoseWidgetLogic {
    private const val MAX_DETAIL_PARTS = 3
    const val EARLY_OFFER_MINUTES = 60
    const val WINDOW_MINUTES = 120

    /** Dòng phụ khi bản chụp chưa có chi tiết: widget vừa đặt, hay bản chụp cũ sau khi nâng cấp app. */
    const val MISSING_DETAILS_HINT = "Mở app để hiện tên và thành phần"

    /**
     * Chi tiết (tên sản phẩm, lượng uống, thành phần) chỉ lưu khi màn hình chính có widget; null: xóa (đặc tả
     * kiem-toan-s24-muc-2-9-10, mục 10).
     */
    fun storedDetails(details: String, widgetCount: Int): String? = if (widgetCount > 0) details else null

    fun phase(timeMinutes: Int, nowMinutes: Int): WidgetDosePhase = when {
        nowMinutes < timeMinutes - EARLY_OFFER_MINUTES -> WidgetDosePhase.EARLY_HIDDEN
        nowMinutes < timeMinutes -> WidgetDosePhase.EARLY_OFFER
        nowMinutes <= timeMinutes + WINDOW_MINUTES -> WidgetDosePhase.IN_WINDOW
        else -> WidgetDosePhase.OVERDUE
    }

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
                return DoseWidgetState.Next(time, pending.flatten(), pending.size, phase(time, minutes), productLine, detailLine)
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
        is DoseWidgetState.Next -> {
            val (statusText, tone, btnStyle, actionMode) = when (state.phase) {
                WidgetDosePhase.EARLY_HIDDEN -> Quadruple(
                    if (state.count > 1) "Sắp tới · ${state.count} loại" else "Sắp tới",
                    WidgetTone.SERIES2,
                    WidgetButtonStyle.NONE,
                    WidgetActionMode.NONE,
                )
                WidgetDosePhase.EARLY_OFFER -> Quadruple(
                    if (state.count > 1) "Sắp tới · ${state.count} loại" else "Sắp tới",
                    WidgetTone.SERIES2,
                    WidgetButtonStyle.EARLY,
                    WidgetActionMode.DIRECT_LOG,
                )
                WidgetDosePhase.IN_WINDOW -> Quadruple(
                    if (state.count > 1) "Đến giờ · ${state.count} loại" else "Đến giờ",
                    WidgetTone.SERIES2,
                    WidgetButtonStyle.PRIMARY,
                    WidgetActionMode.DIRECT_LOG,
                )
                WidgetDosePhase.OVERDUE -> Quadruple(
                    if (state.count > 1) "Chưa đánh dấu · ${state.count} loại" else "Chưa đánh dấu",
                    WidgetTone.WARNING,
                    WidgetButtonStyle.WARNING,
                    WidgetActionMode.OPEN_CONFIRM,
                )
            }
            DoseWidgetDisplay(
                chipText = ReminderLogic.formatHhMm(state.minutes),
                statusText = statusText,
                titleText = state.productLine ?: if (state.count == 1) "1 sản phẩm" else "${state.count} sản phẩm",
                detailText = if (state.productLine == null) MISSING_DETAILS_HINT else state.detailLine,
                tone = tone,
                buttonText = actionButtonText(state.phase, state.count),
                buttonDescription = actionButtonDescription(state.phase, state.minutes, state.count),
                buttonStyle = btnStyle,
                actionMode = actionMode,
            )
        }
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

    private data class Quadruple<A, B, C, D>(val first: A, val second: B, val third: C, val fourth: D)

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
            if (state is DoseWidgetState.Next) {
                val targetMinutes = when (state.phase) {
                    WidgetDosePhase.EARLY_HIDDEN -> state.minutes - EARLY_OFFER_MINUTES
                    WidgetDosePhase.EARLY_OFFER -> state.minutes
                    WidgetDosePhase.IN_WINDOW -> state.minutes + WINDOW_MINUTES + 1
                    WidgetDosePhase.OVERDUE -> 1440
                }
                if (targetMinutes in 1 until 1440) {
                    set(Calendar.HOUR_OF_DAY, targetMinutes / 60)
                    set(Calendar.MINUTE, targetMinutes % 60)
                } else {
                    add(Calendar.DAY_OF_YEAR, 1)
                }
            } else {
                add(Calendar.DAY_OF_YEAR, 1)
            }
        }
        return next.timeInMillis
    }

    fun actionButtonText(phase: WidgetDosePhase, count: Int): String? = when (phase) {
        WidgetDosePhase.EARLY_HIDDEN -> null
        WidgetDosePhase.EARLY_OFFER -> "Uống sớm?"
        WidgetDosePhase.IN_WINDOW -> if (count == 1) "Đã uống" else "Đã uống cả $count"
        WidgetDosePhase.OVERDUE -> if (count == 1) "Đánh dấu" else "Đánh dấu cả $count"
    }

    /** Nhãn TalkBack cho nút ghi nhanh trên widget, nêu rõ hành động và giờ uống. */
    fun actionButtonDescription(phase: WidgetDosePhase, minutes: Int, count: Int): String? {
        val label = actionButtonText(phase, count) ?: return null
        val hhMm = ReminderLogic.formatHhMm(minutes)
        return if (phase == WidgetDosePhase.EARLY_OFFER && count > 1) {
            "$label ($count loại), lần $hhMm"
        } else {
            "$label, lần $hhMm"
        }
    }

    fun actionButtonText(count: Int): String = if (count == 1) "Đã uống" else "Đã uống cả $count"

    fun actionButtonDescription(minutes: Int, count: Int): String =
        "${actionButtonText(count)}, lần ${ReminderLogic.formatHhMm(minutes)}"

    fun matches(state: DoseWidgetState, minutes: Int, ids: List<Int>): Boolean =
        state is DoseWidgetState.Next && state.minutes == minutes && state.ids == ids
}
