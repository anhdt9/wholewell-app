package vn.wholewell.app

import org.junit.Assert.*
import org.junit.Test
import java.util.Calendar
import java.util.TimeZone

class DoseWidgetLogicTest {
    private val day = "2026-12-14"
    private val slots = mapOf(1200 to listOf(listOf(4)), 480 to listOf(listOf(1, 2), listOf(3)))
    private fun state(handled: Set<Int> = emptySet(), snapshotDay: String = day) =
        DoseWidgetLogic.state(slots, true, snapshotDay, handled, day, 550)

    @Test fun groupsByProductAndUsesEarliestPendingSlot() {
        assertEquals(DoseWidgetState.Next(480, listOf(1, 2, 3), 2, true), state())
        assertEquals(DoseWidgetState.Next(480, listOf(2), 1, true), state(setOf(1, 3)))
        assertEquals(DoseWidgetState.Next(1200, listOf(4), 1, false), state(setOf(1, 2, 3)))
        assertEquals(DoseWidgetState.DoneToday, state(setOf(1, 2, 3, 4)))
    }

    @Test fun emptyAndStaleSnapshotsCannotLog() {
        assertEquals(DoseWidgetState.NoSchedule, DoseWidgetLogic.state(emptyMap(), false, null, emptySet(), day, 0))
        assertEquals(DoseWidgetState.NothingToday, DoseWidgetLogic.state(emptyMap(), true, day, emptySet(), day, 0))
        assertEquals(DoseWidgetState.Stale, state(snapshotDay = "2026-12-13"))
        assertFalse(DoseWidgetLogic.matches(state(snapshotDay = "2026-12-13"), 480, listOf(1, 2, 3)))
    }

    @Test fun oldButtonNeverTargetsTheNextSlotOrChangedGroup() {
        assertTrue(DoseWidgetLogic.matches(state(), 480, listOf(1, 2, 3)))
        assertFalse(DoseWidgetLogic.matches(state(setOf(1)), 480, listOf(1, 2, 3)))
        assertFalse(DoseWidgetLogic.matches(state(setOf(1, 2, 3)), 480, listOf(1, 2, 3)))
    }

    @Test fun refreshesAtFirstOverdueMinuteOrMidnight() {
        val zone = TimeZone.getTimeZone("UTC")
        fun at(hour: Int, minute: Int) = Calendar.getInstance(zone).apply {
            clear()
            set(2026, Calendar.DECEMBER, 14, hour, minute)
        }.timeInMillis
        assertEquals(at(20, 1), DoseWidgetLogic.nextRefreshMillis(state(setOf(1, 2, 3)), at(20, 0), zone))
        assertEquals(at(24, 0), DoseWidgetLogic.nextRefreshMillis(state(), at(12, 0), zone))
        assertNull(DoseWidgetLogic.nextRefreshMillis(DoseWidgetState.Stale, at(0, 1), zone))
    }

    @Test fun formatsButtonTextAndTalkBackDescription() {
        assertEquals("Đã uống", DoseWidgetLogic.actionButtonText(1))
        assertEquals("Đã uống cả 3", DoseWidgetLogic.actionButtonText(3))
        assertEquals("Đã uống, lần 08:00", DoseWidgetLogic.actionButtonDescription(480, 1))
        assertEquals("Đã uống cả 3, lần 20:00", DoseWidgetLogic.actionButtonDescription(1200, 3))
    }

    @Test fun buildsSingleAndMultiProductWithNutrientsAndTruncation() {
        val details = mapOf(
            1 to DoseItemDetail("Sắt", "Sắt · 1 viên", listOf("Sắt 30 mg")),
            2 to DoseItemDetail("Sắt", "Sắt · 1 viên", listOf("Sắt 30 mg")),
            3 to DoseItemDetail("Vitamin C", "Vitamin C · 1 viên", listOf("Vitamin C 500 mg", "Kẽm 10 mg", "Vitamin D 400 IU")),
            4 to DoseItemDetail("D3 + K2", "D3 + K2 · 2 giọt", listOf("Vitamin D 2.000 IU", "Vitamin K 100 µg")),
        )
        // Hai sản phẩm, 4 chất: gộp tên + tối đa 3 chất + "+1 chất".
        val multi = DoseWidgetLogic.state(slots, true, day, emptySet(), day, 400, details) as DoseWidgetState.Next
        assertEquals("Sắt, Vitamin C · 2 loại", multi.productLine)
        assertEquals("Sắt 30 mg · Vitamin C 500 mg · Kẽm 10 mg · +1 chất", multi.detailLine)

        val multiUi = DoseWidgetLogic.present(multi)
        assertEquals("08:00", multiUi.chipText)
        assertEquals("Tiếp theo · 2 loại", multiUi.statusText)
        assertEquals(WidgetTone.SERIES2, multiUi.tone)
        assertEquals("Sắt, Vitamin C · 2 loại", multiUi.titleText)
        assertEquals("Sắt 30 mg · Vitamin C 500 mg · Kẽm 10 mg · +1 chất", multiUi.detailText)

        // Đã uống Sắt (1, 2) -> chỉ còn Vitamin C ở 08:00.
        val afterPartial = DoseWidgetLogic.state(slots, true, day, setOf(1, 2), day, 500, details) as DoseWidgetState.Next
        assertEquals(1, afterPartial.count)
        assertEquals("Vitamin C · 1 viên", afterPartial.productLine)
        assertEquals("Vitamin C 500 mg · Kẽm 10 mg · Vitamin D 400 IU", afterPartial.detailLine)
        val overdueUi = DoseWidgetLogic.present(afterPartial)
        assertEquals("Chưa đánh dấu", overdueUi.statusText)
        assertEquals(WidgetTone.WARNING, overdueUi.tone)

        // Đã xong 08:00 -> sang 20:00 (D3 + K2).
        val evening = DoseWidgetLogic.state(slots, true, day, setOf(1, 2, 3), day, 600, details) as DoseWidgetState.Next
        assertEquals("D3 + K2 · 2 giọt", evening.productLine)
        assertEquals("Vitamin D 2.000 IU · Vitamin K 100 µg", evening.detailLine)
    }

    @Test fun hidesEmptyNutrientsAndPresentsAllEmptyStates() {
        val noNutrients = mapOf(4 to DoseItemDetail("Omega 3", "Omega 3 · 1 viên", emptyList()))
        val next = DoseWidgetLogic.state(mapOf(1200 to listOf(listOf(4))), true, day, emptySet(), day, 600, noNutrients) as DoseWidgetState.Next
        assertEquals("Omega 3 · 1 viên", next.productLine)
        assertNull(next.detailLine)
        val ui = DoseWidgetLogic.present(next)
        assertNull(ui.detailText)
        assertEquals("20:00, Tiếp theo, Omega 3 · 1 viên", DoseWidgetLogic.contentDescription(ui))

        assertEquals(WidgetTone.BRAND, DoseWidgetLogic.present(DoseWidgetState.DoneToday).tone)
        assertEquals(WidgetTone.NEUTRAL, DoseWidgetLogic.present(DoseWidgetState.NothingToday).tone)
        assertEquals(WidgetTone.NEUTRAL, DoseWidgetLogic.present(DoseWidgetState.NoSchedule).tone)
        assertEquals(WidgetTone.NEUTRAL, DoseWidgetLogic.present(DoseWidgetState.Stale).tone)
    }
}
