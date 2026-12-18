package vn.wholewell.app

/**
 * Mọi mã thông báo và số gốc mã yêu cầu (`PendingIntent`) của app, khai một chỗ để không trùng: hai thông báo cùng mã thì
 * thông báo tới sau thay thông báo đang hiện (rà soát logic các luồng 17/12/2026, mục 4).
 */
object NotificationIds {
    const val UL_ALERT = 9001
    const val LOW_STOCK = 9002
    const val WATER = 9003
    const val WORKOUT = 9004
    const val EXPIRY = 9005

    /** Các mã cố định ở trên (test kiểm khác nhau và không lẫn vào dải của giờ nhắc uống bổ sung). */
    val fixed = listOf(UL_ALERT, LOW_STOCK, WATER, WORKOUT, EXPIRY)

    const val LOW_STOCK_REQUEST = 400_000
    const val WATER_REQUEST = 410_000
    const val WORKOUT_REQUEST = 420_000
    const val EXPIRY_REQUEST = 430_000
    const val WIDGET_REQUEST = 440_000

    /** Số gốc mã yêu cầu; mỗi phần dùng vài số liền sau số gốc của mình. */
    val requestBases = listOf(LOW_STOCK_REQUEST, WATER_REQUEST, WORKOUT_REQUEST, EXPIRY_REQUEST, WIDGET_REQUEST)

    /** Thông báo của một giờ nhắc uống bổ sung. */
    fun forDoseTime(minutesOfDay: Int): Int = 1000 + (minutesOfDay and 0x7FFF)
}
