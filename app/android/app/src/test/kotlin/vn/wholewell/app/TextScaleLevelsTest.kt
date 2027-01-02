package vn.wholewell.app

import org.junit.Assert.assertEquals
import org.junit.Test

class TextScaleLevelsTest {
    @Test
    fun `doc cac muc cua may, tu nho toi lon`() {
        assertEquals(listOf(0.8, 1.0, 1.3), TextScaleLevels.parse(listOf("1.0", "1.30", " 0.8", "1.3")))
    }

    @Test
    fun `thieu hay hong thi dung muc cua Android goc`() {
        assertEquals(TextScaleLevels.STANDARD, TextScaleLevels.parse(emptyList()))
        assertEquals(TextScaleLevels.STANDARD, TextScaleLevels.parse(listOf("lon", "9", "1.0")))
    }
}
