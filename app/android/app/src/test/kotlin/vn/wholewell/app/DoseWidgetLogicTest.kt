package vn.wholewell.app

import org.junit.Assert.*
import org.junit.Test
import java.util.Calendar
import java.util.TimeZone

class DoseWidgetLogicTest {
    private val day = "2026-12-14"
    private val slots = mapOf(1200 to listOf(listOf(4)), 480 to listOf(listOf(1, 2), listOf(3)))
    private fun state(handled: Set<Int> = emptySet(), snapshotDay: String = day, minutes: Int = 550) =
        DoseWidgetLogic.state(slots, true, snapshotDay, handled, day, minutes)

    @Test fun groupsByProductAndUsesEarliestPendingSlotWithFourPhases() {
        // Sớm hơn 1 giờ trước 08:00 (06:59 = 419): ẩn nút ghi.
        val hiddenEarly = state(minutes = 419)
        assertEquals(DoseWidgetState.Next(480, listOf(1, 2, 3), 2, WidgetDosePhase.EARLY_HIDDEN), hiddenEarly)
        val hiddenUi = DoseWidgetLogic.present(hiddenEarly)
        assertEquals(WidgetActionMode.NONE, hiddenUi.actionMode)
        assertNull(hiddenUi.buttonText)

        // Trong 1 giờ trước 08:00 (07:00 = 420, 07:59 = 479): mời "Uống sớm?".
        val offerEarly = state(minutes = 479)
        assertEquals(DoseWidgetState.Next(480, listOf(1, 2, 3), 2, WidgetDosePhase.EARLY_OFFER), offerEarly)
        val earlyUi = DoseWidgetLogic.present(offerEarly)
        assertEquals("Sắp tới · 2 loại", earlyUi.statusText)
        assertEquals("Uống sớm?", earlyUi.buttonText)
        assertEquals("Uống sớm? (2 loại), lần 08:00", earlyUi.buttonDescription)
        assertEquals(WidgetButtonStyle.EARLY, earlyUi.buttonStyle)
        assertEquals(WidgetActionMode.DIRECT_LOG, earlyUi.actionMode)

        // Trong khung 2 giờ từ 08:00 (08:00 = 480, 10:00 = 600): "Đã uống" / "Đã uống cả N".
        assertEquals(DoseWidgetState.Next(480, listOf(1, 2, 3), 2, WidgetDosePhase.IN_WINDOW), state(minutes = 480))
        assertEquals(DoseWidgetState.Next(480, listOf(2), 1, WidgetDosePhase.IN_WINDOW), state(setOf(1, 3), minutes = 600))
        val inWinUi = DoseWidgetLogic.present(state(setOf(1, 3), minutes = 550))
        assertEquals("Đến giờ", inWinUi.statusText)
        assertEquals("Đã uống", inWinUi.buttonText)
        assertEquals(WidgetButtonStyle.PRIMARY, inWinUi.buttonStyle)
        assertEquals(WidgetActionMode.DIRECT_LOG, inWinUi.actionMode)

        // Quá 2 giờ (10:01 = 601): "Chưa đánh dấu" + "Đánh dấu" mở app chọn giờ.
        val overdue = state(minutes = 601) as DoseWidgetState.Next
        assertTrue(overdue.overdue)
        assertEquals(WidgetDosePhase.OVERDUE, overdue.phase)
        val overdueUi = DoseWidgetLogic.present(overdue)
        assertEquals("Chưa đánh dấu · 2 loại", overdueUi.statusText)
        assertEquals("Đánh dấu cả 2", overdueUi.buttonText)
        assertEquals("Đánh dấu cả 2, lần 08:00", overdueUi.buttonDescription)
        assertEquals(WidgetTone.WARNING, overdueUi.tone)
        assertEquals(WidgetButtonStyle.WARNING, overdueUi.buttonStyle)
        assertEquals(WidgetActionMode.OPEN_CONFIRM, overdueUi.actionMode)

        // Đã đánh dấu 08:00 lúc 10:01 -> sang 20:00 (1200): sớm hơn 1 giờ nên ẩn nút.
        assertEquals(DoseWidgetState.Next(1200, listOf(4), 1, WidgetDosePhase.EARLY_HIDDEN), state(setOf(1, 2, 3), minutes = 601))
        assertEquals(DoseWidgetState.DoneToday, state(setOf(1, 2, 3, 4), minutes = 601))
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

    @Test fun refreshesAtEarlyOfferStartExactTimeOverdueMinuteOrMidnight() {
        val zone = TimeZone.getTimeZone("UTC")
        fun at(hour: Int, minute: Int) = Calendar.getInstance(zone).apply {
            clear()
            set(2026, Calendar.DECEMBER, 14, hour, minute)
        }.timeInMillis
        // Khung 08:00: sớm hơn 1h hẹn 07:00; trong 1h trước hẹn 08:00; trong khung hẹn 10:01; quá giờ hẹn nửa đêm.
        assertEquals(at(7, 0), DoseWidgetLogic.nextRefreshMillis(state(minutes = 360), at(6, 0), zone))
        assertEquals(at(8, 0), DoseWidgetLogic.nextRefreshMillis(state(minutes = 450), at(7, 30), zone))
        assertEquals(at(10, 1), DoseWidgetLogic.nextRefreshMillis(state(minutes = 480), at(8, 0), zone))
        assertEquals(at(24, 0), DoseWidgetLogic.nextRefreshMillis(state(minutes = 601), at(10, 1), zone))
        // Khung 20:00 + 2h + 1p = 22:01.
        assertEquals(at(22, 1), DoseWidgetLogic.nextRefreshMillis(state(setOf(1, 2, 3), minutes = 1200), at(20, 0), zone))
        assertEquals(at(24, 0), DoseWidgetLogic.nextRefreshMillis(state(setOf(1, 2, 3, 4)), at(12, 0), zone))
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
        // Hai sản phẩm lúc 07:30 (trước 08:00 30 phút): "Sắp tới · 2 loại" + nút "Uống sớm?".
        val multi = DoseWidgetLogic.state(slots, true, day, emptySet(), day, 450, details) as DoseWidgetState.Next
        assertEquals("Sắt, Vitamin C · 2 loại", multi.productLine)
        assertEquals("Sắt 30 mg · Vitamin C 500 mg · Kẽm 10 mg · +1 chất", multi.detailLine)

        val multiUi = DoseWidgetLogic.present(multi)
        assertEquals("08:00", multiUi.chipText)
        assertEquals("Sắp tới · 2 loại", multiUi.statusText)
        assertEquals(WidgetTone.SERIES2, multiUi.tone)
        assertEquals("Uống sớm?", multiUi.buttonText)
        assertEquals("Sắt, Vitamin C · 2 loại", multiUi.titleText)
        assertEquals("Sắt 30 mg · Vitamin C 500 mg · Kẽm 10 mg · +1 chất", multiUi.detailText)

        // Đã uống Sắt (1, 2), còn Vitamin C lúc 10:05 (quá 2 giờ): "Chưa đánh dấu" + nút "Đánh dấu".
        val afterPartial = DoseWidgetLogic.state(slots, true, day, setOf(1, 2), day, 605, details) as DoseWidgetState.Next
        assertEquals(1, afterPartial.count)
        assertEquals("Vitamin C · 1 viên", afterPartial.productLine)
        assertEquals("Vitamin C 500 mg · Kẽm 10 mg · Vitamin D 400 IU", afterPartial.detailLine)
        val overdueUi = DoseWidgetLogic.present(afterPartial)
        assertEquals("Chưa đánh dấu", overdueUi.statusText)
        assertEquals("Đánh dấu", overdueUi.buttonText)
        assertEquals(WidgetTone.WARNING, overdueUi.tone)

        // Đã xong 08:00 -> sang 20:00 lúc 19:30 (sắp tới): "D3 + K2 · 2 giọt".
        val evening = DoseWidgetLogic.state(slots, true, day, setOf(1, 2, 3), day, 1170, details) as DoseWidgetState.Next
        assertEquals("D3 + K2 · 2 giọt", evening.productLine)
        assertEquals("Vitamin D 2.000 IU · Vitamin K 100 µg", evening.detailLine)
        assertEquals("Uống sớm?", DoseWidgetLogic.present(evening).buttonText)
    }

    @Test fun hidesEmptyNutrientsAndPresentsAllEmptyStates() {
        val noNutrients = mapOf(4 to DoseItemDetail("Omega 3", "Omega 3 · 1 viên", emptyList()))
        val next = DoseWidgetLogic.state(mapOf(1200 to listOf(listOf(4))), true, day, emptySet(), day, 1170, noNutrients) as DoseWidgetState.Next
        assertEquals("Omega 3 · 1 viên", next.productLine)
        assertNull(next.detailLine)
        val ui = DoseWidgetLogic.present(next)
        assertNull(ui.detailText)
        assertEquals("20:00, Sắp tới, Omega 3 · 1 viên", DoseWidgetLogic.contentDescription(ui))

        assertEquals(WidgetTone.BRAND, DoseWidgetLogic.present(DoseWidgetState.DoneToday).tone)
        assertEquals(WidgetTone.NEUTRAL, DoseWidgetLogic.present(DoseWidgetState.NothingToday).tone)
        assertEquals(WidgetTone.NEUTRAL, DoseWidgetLogic.present(DoseWidgetState.NoSchedule).tone)
        assertEquals(WidgetTone.NEUTRAL, DoseWidgetLogic.present(DoseWidgetState.Stale).tone)
    }

    // Kiểm toán S24 22/12/2026, mục 10: chi tiết chỉ lưu khi có widget; widget vừa đặt (chưa có chi tiết) mời mở app.
    @Test fun keepsDetailsOnlyWhileAWidgetExists() {
        val details = "{\"4\":{\"name\":\"Omega 3\"}}"
        assertEquals(details, DoseWidgetLogic.storedDetails(details, 1))
        assertEquals(details, DoseWidgetLogic.storedDetails(details, 2))
        assertNull(DoseWidgetLogic.storedDetails(details, 0))
    }

    @Test fun withoutDetailsShowsCountAndAsksToOpenTheApp() {
        val next = DoseWidgetLogic.state(mapOf(480 to listOf(listOf(1), listOf(2))), true, day, emptySet(), day, 490) as DoseWidgetState.Next
        val ui = DoseWidgetLogic.present(next)
        assertEquals("Đến giờ · 2 loại", ui.statusText)
        assertEquals("2 sản phẩm", ui.titleText)
        assertEquals("Mở app để hiện tên và thành phần", ui.detailText)
        assertEquals("Đã uống cả 2", ui.buttonText)
        assertEquals("08:00, Đến giờ · 2 loại, 2 sản phẩm, Mở app để hiện tên và thành phần", DoseWidgetLogic.contentDescription(ui))
    }
}
