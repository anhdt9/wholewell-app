package vn.wholewell.app

import org.junit.Assert.assertEquals
import org.junit.Test

class TextScaleLevelsTest {
    @Test
    fun `doc cac muc cua may, tu nho toi lon`() {
        assertEquals(listOf(0.8, 1.0, 1.3), pick(ANDROID to listOf("1.0", "1.30", " 0.8", "1.3")))
    }

    @Test
    fun `may Samsung co ca hai danh sach thi lay danh sach cua Samsung`() {
        val samsung = listOf("0.8", "0.9", "1.0", "1.08", "1.15", "1.3", "1.5", "1.7", "2.0")
        val android = listOf("0.85", "1.0", "1.15", "1.30", "1.50", "1.80", "2.0")
        assertEquals(samsung.map { it.toDouble() }, pick(SAMSUNG to samsung, ANDROID to android))
    }

    @Test
    fun `danh sach cua Samsung hong thi dung danh sach cua Android goc`() {
        assertEquals(listOf(0.9, 1.1), pick(SAMSUNG to listOf("lon"), ANDROID to listOf("0.9", "1.1")))
    }

    @Test
    fun `thieu hay hong thi dung muc cua Android goc`() {
        assertEquals(TextScaleLevels.STANDARD, pick())
        assertEquals(TextScaleLevels.STANDARD, pick(ANDROID to listOf("lon", "9", "1.0")))
    }

    private fun pick(vararg lists: Pair<String, List<String>>) =
        TextScaleLevels.pick { lists.toMap()[it] ?: emptyList() }

    private companion object {
        const val SAMSUNG = "sec_entryvalues_8_step_font_size"
        const val ANDROID = "entryvalues_font_size"
    }
}
