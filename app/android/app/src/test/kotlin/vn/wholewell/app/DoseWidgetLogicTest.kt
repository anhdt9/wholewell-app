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
}
