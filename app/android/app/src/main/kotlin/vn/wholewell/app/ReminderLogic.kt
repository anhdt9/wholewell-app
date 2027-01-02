package vn.wholewell.app

import java.util.Calendar
import java.util.TimeZone

/** Một lịch trong khung giờ: hiệu lực `[validFrom, validTo)` (`YYYY-MM-DD`); [name] chỉ có khi bật hiện tên. */
data class ReminderEntry(
    val scheduleId: Int,
    val validFrom: String,
    val validTo: String? = null,
    val name: String? = null,
    /** Các thứ lịch chạy: mặt nạ 7 bit, bit 0 là thứ hai (127: mỗi ngày). */
    val weekdays: Int = ReminderLogic.ALL_WEEKDAYS,
    /** Lượng đã đặt ("2 viên nang"), ghi sau tên trên thông báo. */
    val amountText: String? = null,
    /** Các đoạn đọc to (tên rồi lượng); rỗng khi không bật đọc to. */
    val speech: List<SpeechPart> = emptyList(),
) {
    fun activeOn(day: String): Boolean =
        validFrom <= day && (validTo == null || validTo > day) && (weekdays shr ReminderLogic.weekdayIndex(day)) and 1 == 1

    /** Còn hiệu lực vào [day] hoặc một ngày sau đó. */
    fun activeOnOrAfter(day: String): Boolean = validTo == null || validTo > day
}

/**
 * Một khung giờ nhắc và các lịch chưa kết thúc ở giờ đó. [legacyDetail]: dòng tên của dữ liệu dạng cũ (trước khi có
 * ngày hiệu lực), chỉ dùng tới lần đồng bộ kế tiếp.
 */
data class ReminderSlot(
    val timeOfDayMinutes: Int,
    val entries: List<ReminderEntry>,
    val legacyDetail: String? = null,
)

/** Các lịch đã đánh dấu (uống hoặc bỏ qua) trong một ngày. */
data class HandledDay(val day: String, val scheduleIds: Set<Int>)

/**
 * Một sản phẩm sắp hết: mã sản phẩm và ngày bắt đầu sắp hết (`YYYY-MM-DD`; đã sắp hết thì hôm nay); [text] là dòng
 * "{tên}: còn {số} {đơn vị}" trên thông báo, null khi người dùng tắt hiện tên.
 */
/**
 * Một mục của chuông 9 giờ sáng: [productId] là mã sản phẩm với "sắp hết", mã hộp với nhắc hạn dùng (cùng cách lưu, cùng
 * cách tính lần chuông kế tiếp).
 */
data class LowStockEntry(val productId: Int, val day: String, val text: String? = null)

/** Một lần "Nhắc sau 30 phút" đang chờ: nhắc lại giờ [timeOfDayMinutes] của ngày [day] lúc [atMillis]. */
data class PendingSnooze(val timeOfDayMinutes: Int, val day: String, val atMillis: Long)

/** Quy tắc thuần Kotlin cho nhắc giờ (tách khỏi Android SDK để test JVM). */
object ReminderLogic {
    /** Mặt nạ cả 7 thứ. */
    const val ALL_WEEKDAYS = 127

    /** Thứ của [day] (`YYYY-MM-DD`): 0 là thứ hai, 6 là chủ nhật. */
    fun weekdayIndex(day: String): Int {
        val (y, m, d) = day.split('-').map { it.toInt() }
        val cal = Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply {
            clear()
            set(y, m - 1, d, 12, 0, 0)
        }
        // Calendar: chủ nhật = 1 … thứ bảy = 7.
        return (cal.get(Calendar.DAY_OF_WEEK) + 5) % 7
    }

    const val TIMEOUT_MILLIS: Long = 120L * 60L * 1000L

    /** Hạn ghi từ nút "Đã uống": quá hạn thì báo chưa ghi được (Android giới hạn thời gian xử lý nền). */
    const val LOG_TIMEOUT_MILLIS: Long = 8L * 1000L

    /** Thông báo "Đã ghi" tự mất sau chừng này. */
    const val LOGGED_TIMEOUT_MILLIS: Long = 5L * 1000L

    /** "Nhắc sau 30 phút": hoãn chừng này (đặc tả planner, đợt 2). */
    const val SNOOZE_MILLIS: Long = 30L * 60L * 1000L

    /** Còn nhắc lại tới chừng này sau giờ lịch (cùng khung 2 giờ của "Lần uống hôm nay"). */
    const val SNOOZE_WINDOW_MILLIS: Long = 120L * 60L * 1000L

    /** Nhắc lại không nhận sớm hơn chừng này sau khi máy khởi động lại. */
    const val SNOOZE_REARM_MILLIS: Long = 5L * 1000L

    /** Thông báo "Có sản phẩm sắp hết" lên chuông lúc giờ này (đặc tả planner, đợt 2). */
    const val LOW_STOCK_HOUR = 9
    const val TEXT_LOW_STOCK_TITLE = "Có sản phẩm sắp hết"
    const val TEXT_LOW_STOCK_BODY = "Mở app để xem kho."

    /** Thông báo "Có hộp tới tháng hết hạn" (đặc tả stock-overview-expiry): cùng giờ, cùng câu chung với "sắp hết". */
    const val TEXT_EXPIRY_TITLE = "Có hộp tới tháng hết hạn"

    // Chữ trên thông báo (thiết kế notification-log-dose).
    const val TEXT_SNOOZE = "Nhắc sau 30 phút"
    const val TEXT_OPEN_APP = "Mở app"
    const val TEXT_LOGGING = "Đang ghi lần uống…"
    const val TEXT_LOG_FAILED = "Chưa ghi được lần uống. Chạm để ghi trong app."
    const val TEXT_EXPIRED_BOX = "Chưa ghi vì có hộp đã hết hạn. Chạm để chọn cách ghi."
    const val TEXT_UL_NOTICE = "Có thông tin mới cần xem"

    /** Dòng dưới của thông báo cảnh báo khi vừa ghi từ nút "Đã uống". */
    const val TEXT_DOSE_LOGGED = "Đã ghi lần uống."

    /** Ngày dữ liệu cũ không có: coi như lịch đã có hiệu lực từ trước. */
    private const val LEGACY_VALID_FROM = "0000-01-01"

    fun formatHhMm(minutesOfDay: Int): String {
        val m = ((minutesOfDay % 1440) + 1440) % 1440
        val h = m / 60
        val min = m % 60
        return "%02d:%02d".format(h, min)
    }

    /**
     * Chữ Toast khi ghi xong từ nút "Đã uống" (chủ dự án 07/12/2026, thay thông báo "Đã ghi" tự mất sau 5 giây): [count]
     * lần vừa ghi. Không nêu tên sản phẩm.
     */
    fun formatLoggedToast(count: Int): String = if (count > 1) "Đã đánh dấu đã uống $count loại" else "Đã đánh dấu đã uống"

    /** Tên app đã có ở dòng đầu do Android thêm nên tiêu đề không lặp lại. */
    fun formatNotificationTitle(minutesOfDay: Int): String = "Đến giờ uống · ${formatHhMm(minutesOfDay)}"

    /**
     * Dòng dưới tiêu đề: tên sản phẩm khi bật hiện tên; không thì "{n} loại" khi từ hai loại, một loại không có dòng
     * nào. Mặc định không kèm tên chất hay liều lượng.
     */
    fun formatNotificationBody(itemCount: Int, detailText: String? = null): String? {
        val clean = detailText?.trim().orEmpty()
        if (clean.isNotEmpty()) return clean
        return if (itemCount > 1) "$itemCount loại" else null
    }

    /** Nhãn nút ghi: "Đã uống cả {n}" khi ghi ngay từ thông báo ([logsDirectly]) và có từ hai loại. */
    fun takeActionLabel(itemCount: Int, logsDirectly: Boolean): String =
        if (logsDirectly && itemCount > 1) "Đã uống cả $itemCount" else "Đã uống"

    /** Tiêu đề thông báo xác nhận sau khi bấm "Nhắc sau 30 phút". Không nêu tên sản phẩm. */
    fun formatSnoozedTitle(atMillis: Long, timeZone: TimeZone = TimeZone.getDefault()): String {
        val cal = Calendar.getInstance(timeZone).apply { timeInMillis = atMillis }
        return "Sẽ nhắc lại lúc ${formatHhMm(cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE))}"
    }

    /** Hết khung nhắc lại của lần nhắc [minutesOfDay] ngày [day]: 2 giờ sau giờ lịch. */
    fun snoozeWindowEndMillis(minutesOfDay: Int, day: String, timeZone: TimeZone = TimeZone.getDefault()): Long {
        val (y, m, d) = day.split('-').map { it.toInt() }
        val cal = Calendar.getInstance(timeZone).apply {
            clear()
            set(y, m - 1, d, minutesOfDay / 60, minutesOfDay % 60, 0)
        }
        return cal.timeInMillis + SNOOZE_WINDOW_MILLIS
    }

    /**
     * Lúc nhắc lại nếu bấm "Nhắc sau 30 phút" vào [nowMillis]; null khi lần nhắc lại sẽ quá khung 2 giờ sau giờ lịch
     * hoặc sang ngày khác (danh sách đã đánh dấu chỉ giữ một ngày).
     */
    fun snoozeAtMillis(
        minutesOfDay: Int,
        day: String,
        nowMillis: Long,
        timeZone: TimeZone = TimeZone.getDefault(),
    ): Long? {
        val at = nowMillis + SNOOZE_MILLIS
        return if (at <= snoozeWindowEndMillis(minutesOfDay, day, timeZone) && dayKey(at, timeZone) == day) at else null
    }

    /** Thời gian thông báo nhắc lại còn hiện: không quá hết khung 2 giờ, tối thiểu 1 phút. */
    fun repeatTimeoutMillis(
        minutesOfDay: Int,
        day: String,
        nowMillis: Long,
        timeZone: TimeZone = TimeZone.getDefault(),
    ): Long = (snoozeWindowEndMillis(minutesOfDay, day, timeZone) - nowMillis).coerceIn(60_000L, TIMEOUT_MILLIS)

    /**
     * Các lần nhắc lại còn đặt được sau khi máy khởi động lại hay đổi giờ: bỏ lần đã quá khung; lần đã qua giờ thì nhắc
     * ngay sau vài giây.
     */
    fun rearmSnoozes(
        pending: List<PendingSnooze>,
        nowMillis: Long,
        timeZone: TimeZone = TimeZone.getDefault(),
    ): List<PendingSnooze> = pending.mapNotNull {
        val end = snoozeWindowEndMillis(it.timeOfDayMinutes, it.day, timeZone)
        val at = maxOf(it.atMillis, nowMillis + SNOOZE_REARM_MILLIS)
        if (at <= end) it.copy(atMillis = at) else null
    }

    /**
     * Các giờ nhắc đã lỡ lúc máy tắt, kèm ngày của lần nhắc: giờ lịch đã qua không quá 2 giờ (tính cả giờ của hôm trước khi
     * mới qua nửa đêm), còn lịch chưa đánh dấu và không có lần "Nhắc sau 30 phút" đang chờ ([snoozes]).
     */
    fun missedSlots(
        slots: List<ReminderSlot>,
        handled: HandledDay?,
        snoozes: List<PendingSnooze>,
        nowMillis: Long,
        timeZone: TimeZone = TimeZone.getDefault(),
    ): List<Pair<ReminderSlot, String>> = slots.mapNotNull { slot ->
        val tod = slot.timeOfDayMinutes
        val day = reminderDay(tod, nowMillis, timeZone)
        val missed = nowMillis <= snoozeWindowEndMillis(tod, day, timeZone) &&
            snoozes.none { it.timeOfDayMinutes == tod && it.day == day } &&
            dueEntries(slot, day, handled).isNotEmpty()
        if (missed) slot to day else null
    }

    /** Sản phẩm đã đến ngày sắp hết và chưa được báo. */
    fun lowStockDue(entries: List<LowStockEntry>, fired: Set<Int>, today: String): List<LowStockEntry> =
        entries.filter { it.day <= today && it.productId !in fired }

    /**
     * Lần lên chuông "sắp hết" kế tiếp: 9 giờ sáng của ngày sớm nhất trong các sản phẩm chưa báo (đã sắp hết rồi thì 9
     * giờ sáng gần nhất tới); null khi không còn sản phẩm nào chờ.
     */
    fun nextLowStockAlarmMillis(
        entries: List<LowStockEntry>,
        fired: Set<Int>,
        nowMillis: Long,
        timeZone: TimeZone = TimeZone.getDefault(),
    ): Long? {
        val earliest = entries.filter { it.productId !in fired }.minOfOrNull { it.day } ?: return null
        val day = maxOf(earliest, dayKey(nowMillis, timeZone))
        val at = lowStockMillis(day, timeZone)
        return if (at > nowMillis) at else lowStockMillis(nextDay(day), timeZone)
    }

    private fun lowStockMillis(day: String, timeZone: TimeZone): Long {
        val (y, m, d) = day.split('-').map { it.toInt() }
        return Calendar.getInstance(timeZone).apply {
            clear()
            set(y, m - 1, d, LOW_STOCK_HOUR, 0, 0)
        }.timeInMillis
    }

    /** Sản phẩm đã báo mà không còn sắp hết (đã nhập thêm hàng) thì quên, để lần sắp hết sau báo lại được. */
    fun pruneFired(fired: Set<Int>, lowProductIds: Set<Int>): Set<Int> = fired intersect lowProductIds

    fun encodeLowStock(entries: List<LowStockEntry>): String =
        entries.joinToString("\n") { e ->
            val text = e.text?.replace('\n', ' ')?.takeIf { it.isNotBlank() }
            if (text == null) "${e.productId}|${e.day}" else "${e.productId}|${e.day}|$text"
        }

    fun decodeLowStock(raw: String?): List<LowStockEntry> =
        raw.orEmpty().lines().mapNotNull { line ->
            // Dòng chữ (phần thứ ba) có thể chứa '|': chỉ tách hai lần.
            val parts = line.split('|', limit = 3)
            if (parts.size < 2) return@mapNotNull null
            LowStockEntry(parts[0].toIntOrNull() ?: return@mapNotNull null, parts[1], parts.getOrNull(2))
        }

    /** Nội dung thông báo "sắp hết": mỗi sản phẩm một dòng khi có chữ; không có thì câu chung. */
    fun lowStockBody(due: List<LowStockEntry>): String {
        val lines = due.mapNotNull { it.text }
        return if (lines.isEmpty()) TEXT_LOW_STOCK_BODY else lines.joinToString("\n")
    }

    fun encodeIds(ids: Set<Int>): String = ids.sorted().joinToString(",")

    fun decodeIds(raw: String?): Set<Int> = raw.orEmpty().split(',').mapNotNull { it.trim().toIntOrNull() }.toSet()

    fun encodeSnoozes(pending: List<PendingSnooze>): String =
        pending.joinToString("\n") { "${it.timeOfDayMinutes}|${it.day}|${it.atMillis}" }

    fun decodeSnoozes(raw: String?): List<PendingSnooze> =
        raw.orEmpty().lines().mapNotNull { line ->
            val parts = line.split('|')
            if (parts.size != 3) return@mapNotNull null
            val tod = parts[0].toIntOrNull() ?: return@mapNotNull null
            val at = parts[2].toLongOrNull() ?: return@mapNotNull null
            PendingSnooze(tod, parts[1], at)
        }

    /** Ngày của lần nhắc ở [minutesOfDay] đã tới trước [nowMillis]: giờ nhắc chưa tới trong ngày thì là hôm qua. */
    fun reminderDay(minutesOfDay: Int, nowMillis: Long, timeZone: TimeZone = TimeZone.getDefault()): String {
        val cal = Calendar.getInstance(timeZone).apply { timeInMillis = nowMillis }
        if (cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE) < minutesOfDay) {
            cal.add(Calendar.DAY_OF_YEAR, -1)
        }
        return dayKey(cal.timeInMillis, timeZone)
    }

    /**
     * Ngày của chuông vừa kêu: ngày của giờ đã đặt [triggerAtMillis] (tới trễ qua nửa đêm vẫn là hôm trước); chuông đặt
     * từ bản trước chưa mang giờ này thì suy theo [reminderDay].
     */
    fun alarmDay(
        triggerAtMillis: Long?,
        minutesOfDay: Int,
        nowMillis: Long,
        timeZone: TimeZone = TimeZone.getDefault(),
    ): String =
        if (triggerAtMillis != null && triggerAtMillis > 0) {
            dayKey(triggerAtMillis, timeZone)
        } else {
            reminderDay(minutesOfDay, nowMillis, timeZone)
        }

    /** Ngày `YYYY-MM-DD` theo giờ máy. */
    fun dayKey(millis: Long, timeZone: TimeZone = TimeZone.getDefault()): String {
        val cal = Calendar.getInstance(timeZone).apply { timeInMillis = millis }
        return "%04d-%02d-%02d".format(
            cal.get(Calendar.YEAR),
            cal.get(Calendar.MONTH) + 1,
            cal.get(Calendar.DAY_OF_MONTH),
        )
    }

    /** Ngày kế tiếp của [day] (`YYYY-MM-DD`). */
    fun nextDay(day: String): String {
        val (y, m, d) = day.split('-').map { it.toInt() }
        val tz = TimeZone.getTimeZone("UTC")
        val cal = Calendar.getInstance(tz).apply {
            clear()
            set(y, m - 1, d, 12, 0, 0)
            add(Calendar.DAY_OF_YEAR, 1)
        }
        return dayKey(cal.timeInMillis, tz)
    }

    /** Ngày liền trước của [day] (`YYYY-MM-DD`). */
    fun previousDay(day: String): String {
        val (y, m, d) = day.split('-').map { it.toInt() }
        val tz = TimeZone.getTimeZone("UTC")
        val cal = Calendar.getInstance(tz).apply {
            clear()
            set(y, m - 1, d, 12, 0, 0)
            add(Calendar.DAY_OF_YEAR, -1)
        }
        return dayKey(cal.timeInMillis, tz)
    }

    // Lần nhắc đã kêu, khóa `loại:mã:ngày`: đổi múi giờ hay chỉnh giờ máy lùi lại làm một giờ đã kêu thành chưa tới, chuông
    // đặt lại không được kêu lần hai cho cùng một lần (thử trên S24 21/12/2026).
    const val RUNG_DOSE = "dose"
    const val RUNG_WATER = "water"
    const val RUNG_WORKOUT = "workout"

    /** Khóa của lần nhắc [kind] trong [day]; [id] là giờ trong ngày (phút) với cả bổ sung, nước và tập. */
    fun rungKey(kind: String, id: Int, day: String): String = "$kind:$id:$day"

    /** Thêm [key], bỏ các lần trước hôm qua của [today] (múi giờ lệch nhau không quá một ngày). */
    fun addRung(rung: Set<String>, key: String, today: String): Set<String> {
        val from = previousDay(today)
        return (rung + key).filter { it.substringAfterLast(':') >= from }.toSet()
    }

    /** Giữ các lần đã kêu của [kind] có mã trong [ids] (giờ còn nhắc), mọi lần của loại khác giữ nguyên. */
    fun keepRung(rung: Set<String>, kind: String, ids: Set<Int>): Set<String> =
        rung.filter { key ->
            val parts = key.split(':')
            parts[0] != kind || parts.getOrNull(1)?.toIntOrNull() in ids
        }.toSet()

    fun encodeRung(rung: Set<String>): String = rung.sorted().joinToString(",")

    fun decodeRung(raw: String?): Set<String> =
        raw.orEmpty().split(',').filter { key -> key.count { it == ':' } == 2 }.toSet()

    /** Lịch cần nhắc trong [day]: còn hiệu lực ngày đó và chưa đánh dấu trong ngày đó. */
    fun dueEntries(slot: ReminderSlot, day: String, handled: HandledDay?): List<ReminderEntry> {
        val marked = if (handled != null && handled.day == day) handled.scheduleIds else emptySet()
        return slot.entries.filter { it.activeOn(day) && it.scheduleId !in marked }
    }

    /** Khung còn lịch có hiệu lực vào [day] hoặc sau đó (còn cần đặt chuông). */
    fun hasEntriesFrom(slot: ReminderSlot, day: String): Boolean = slot.entries.any { it.activeOnOrAfter(day) }

    /**
     * Dòng tên trên thông báo: tên và lượng đã đặt của các lịch cần nhắc ("Magie · 1 viên"), nối bằng [separator]; không
     * có thì dòng tên dạng cũ.
     */
    fun detailText(slot: ReminderSlot, due: List<ReminderEntry>, separator: String = ", "): String? {
        val lines = due.mapNotNull { e ->
            val name = e.name?.trim()?.takeIf { it.isNotEmpty() } ?: return@mapNotNull null
            e.amountText?.trim()?.takeIf { it.isNotEmpty() }?.let { "$name · $it" } ?: name
        }
        // Hai lịch cùng sản phẩm, cùng lượng là hai lần uống: giữ cả hai dòng. Dữ liệu chưa có lượng thì gộp như trước.
        val shown = if (due.any { it.amountText != null }) lines else lines.distinct()
        if (shown.isNotEmpty()) return shown.joinToString(separator)
        return slot.legacyDetail?.trim()?.takeIf { it.isNotEmpty() }
    }

    fun nextTriggerAtMillis(
        minutesOfDay: Int,
        nowMillis: Long,
        timeZone: TimeZone = TimeZone.getDefault(),
    ): Long {
        val m = ((minutesOfDay % 1440) + 1440) % 1440
        val cal = Calendar.getInstance(timeZone).apply {
            timeInMillis = nowMillis
            set(Calendar.HOUR_OF_DAY, m / 60)
            set(Calendar.MINUTE, m % 60)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        if (cal.timeInMillis <= nowMillis) {
            cal.add(Calendar.DAY_OF_YEAR, 1)
        }
        return cal.timeInMillis
    }

    private fun escapeField(raw: String): String {
        val sb = StringBuilder(raw.length)
        for (ch in raw) {
            when (ch) {
                '\\' -> sb.append("\\\\")
                ',' -> sb.append("\\,")
                '\n' -> sb.append("\\n")
                '\r' -> sb.append("\\r")
                else -> sb.append(ch)
            }
        }
        return sb.toString()
    }

    private fun splitEscapedComma(line: String): List<String> {
        val out = ArrayList<String>()
        val cur = StringBuilder()
        var i = 0
        while (i < line.length) {
            val ch = line[i]
            if (ch == '\\' && i + 1 < line.length) {
                when (line[i + 1]) {
                    '\\' -> cur.append('\\')
                    ',' -> cur.append(',')
                    'n' -> cur.append('\n')
                    'r' -> cur.append('\r')
                    else -> cur.append(line[i + 1])
                }
                i += 2
            } else if (ch == ',') {
                out.add(cur.toString())
                cur.setLength(0)
                i += 1
            } else {
                cur.append(ch)
                i += 1
            }
        }
        out.add(cur.toString())
        return out
    }

    /**
     * Dạng lưu: mỗi dòng một lịch `giờ,mã,từ ngày,tới ngày,tên,thứ,lượng,đọc` (tới ngày, tên, lượng, đọc để trống khi
     * không có; thứ là mặt nạ 7 bit, dữ liệu cũ không có thì là mỗi ngày; đọc xem [ReminderSpeech.encode]).
     */
    fun encodeSlots(slots: List<ReminderSlot>): String =
        slots.flatMap { s ->
            s.entries.map { e ->
                val name = e.name?.trim()?.takeIf { it.isNotEmpty() }?.let(::escapeField).orEmpty()
                val amount = e.amountText?.trim()?.takeIf { it.isNotEmpty() }?.let(::escapeField).orEmpty()
                val speech = escapeField(ReminderSpeech.encode(e.speech))
                "${s.timeOfDayMinutes},${e.scheduleId},${e.validFrom},${e.validTo.orEmpty()},$name,${e.weekdays},$amount,$speech"
            }
        }.joinToString("\n")

    fun decodeSlots(raw: String?): List<ReminderSlot> {
        if (raw.isNullOrBlank()) return emptyList()
        val byTime = LinkedHashMap<Int, MutableList<ReminderEntry>>()
        for (line in raw.split('\n')) {
            val trimmed = line.trim()
            if (trimmed.isEmpty()) continue
            val parts = splitEscapedComma(trimmed)
            if (parts.size < 3) continue
            val tod = parts[0].toIntOrNull() ?: continue
            val id = parts[1].toIntOrNull() ?: continue
            val from = parts[2].takeIf { it.isNotEmpty() } ?: continue
            val to = parts.getOrNull(3)?.takeIf { it.isNotEmpty() }
            val name = parts.getOrNull(4)?.trim()?.takeIf { it.isNotEmpty() }
            val weekdays = parts.getOrNull(5)?.trim()?.toIntOrNull()?.takeIf { it in 1..ALL_WEEKDAYS } ?: ALL_WEEKDAYS
            val amount = parts.getOrNull(6)?.trim()?.takeIf { it.isNotEmpty() }
            val speech = ReminderSpeech.decode(parts.getOrNull(7))
            byTime.getOrPut(tod) { ArrayList() }.add(ReminderEntry(id, from, to, name, weekdays, amount, speech))
        }
        return byTime.map { (tod, entries) -> ReminderSlot(tod, entries) }
    }

    /**
     * Dữ liệu dạng cũ (`giờ,số loại,mã;mã,tên`, chưa có ngày hiệu lực): coi mọi lịch còn hiệu lực như trước, giữ dòng
     * tên của cả khung, tới lần đồng bộ kế tiếp.
     */
    fun decodeLegacySlots(raw: String?): List<ReminderSlot> {
        if (raw.isNullOrBlank()) return emptyList()
        val out = ArrayList<ReminderSlot>()
        for (line in raw.split('\n')) {
            val trimmed = line.trim()
            if (trimmed.isEmpty()) continue
            val parts = splitEscapedComma(trimmed)
            if (parts.size < 2) continue
            val tod = parts[0].toIntOrNull() ?: continue
            val ids = if (parts.size >= 3 && parts[2].isNotEmpty()) {
                parts[2].split(';').mapNotNull { it.toIntOrNull() }
            } else {
                emptyList()
            }
            if (ids.isEmpty()) continue
            val detail = parts.getOrNull(3)?.trim()?.takeIf { it.isNotEmpty() }
            out.add(ReminderSlot(tod, ids.map { ReminderEntry(it, LEGACY_VALID_FROM) }, detail))
        }
        return out
    }

    /** Bấm từ widget khi chưa có thông báo đang mở (hoặc tắt/tắt tiếng kênh thông báo): báo bằng Toast, không bật thông báo mới. */
    fun shouldFallbackToToast(
        notificationsEnabled: Boolean,
        channelMuted: Boolean,
        fromWidget: Boolean,
        hasActiveNotice: Boolean,
    ): Boolean = !notificationsEnabled || channelMuted || (fromWidget && !hasActiveNotice)

    /** Dạng lưu: `ngày,mã;mã`. */
    fun encodeHandled(handled: HandledDay): String =
        "${handled.day},${handled.scheduleIds.sorted().joinToString(";")}"

    fun decodeHandled(raw: String?): HandledDay? {
        if (raw.isNullOrBlank()) return null
        val parts = raw.trim().split(',', limit = 2)
        val day = parts[0].takeIf { it.isNotEmpty() } ?: return null
        val ids = parts.getOrNull(1).orEmpty().split(';').mapNotNull { it.toIntOrNull() }.toSet()
        return HandledDay(day, ids)
    }
}
