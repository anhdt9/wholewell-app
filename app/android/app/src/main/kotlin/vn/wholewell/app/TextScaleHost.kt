package vn.wholewell.app

import android.content.Context
import android.content.res.Configuration
import android.util.TypedValue

/** Các mức cỡ chữ đọc từ app Cài đặt của máy. */
object TextScaleLevels {
    /** Bảy mức của Android gốc. */
    val STANDARD = listOf(0.85, 1.0, 1.15, 1.3, 1.5, 1.8, 2.0)

    /** Các mức trong [values], từ nhỏ tới lớn; danh sách không dùng được thì [STANDARD]. */
    fun parse(values: List<String>): List<Double> {
        val scales = values.mapNotNull { it.trim().toDoubleOrNull() }.filter { it in 0.5..3.0 }.distinct().sorted()
        return if (scales.size < 2) STANDARD else scales
    }
}

/**
 * Cỡ chữ riêng của app (đặc tả co-chu-rieng): các mức của thanh cỡ chữ trong Cài đặt và cỡ thật của chữ ở từng mức, do
 * chính Android tính, nên đúng cả cách phóng không đều từ Android 14.
 */
class TextScaleHost(private val context: Context) : TextScaleHostApi {
    companion object {
        private const val SETTINGS = "com.android.settings"
        private const val MAX_SIZE = 100
    }

    override fun levels(): List<PbTextScaleLevel> =
        TextScaleLevels.parse(settingsValues()).map { PbTextScaleLevel(it, sizes(it.toFloat())) }

    private fun settingsValues(): List<String> = try {
        val res = context.packageManager.getResourcesForApplication(SETTINGS)
        val id = res.getIdentifier("entryvalues_font_size", "array", SETTINGS)
        if (id == 0) emptyList() else res.getStringArray(id).toList()
    } catch (_: Exception) {
        emptyList()
    }

    private fun sizes(scale: Float): List<Double> {
        val config = Configuration(context.resources.configuration).apply { fontScale = scale }
        val metrics = context.createConfigurationContext(config).resources.displayMetrics
        return (1..MAX_SIZE).map {
            (TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, it.toFloat(), metrics) / metrics.density).toDouble()
        }
    }
}
