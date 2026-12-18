package vn.wholewell.app

/** Giờ uống nước trên thông báo "Đến giờ uống nước": mã giờ và lượng hiện trên thông báo. */
data class WaterLogTarget(val slotId: Int, val amountText: String)

/**
 * Một lần bấm "Đã uống": các lịch trên thông báo của giờ nhắc [timeOfDayMinutes] ngày [day], lúc bấm, hạn ghi. [water]:
 * lần bấm ở thông báo uống nước (đặc tả water-schedule), khi đó không có lịch nào.
 */
data class ReminderLogJob(
    val id: Long,
    val day: String,
    val timeOfDayMinutes: Int,
    val scheduleIds: List<Int>,
    val tappedAtMillis: Long,
    val deadlineMillis: Long,
    val water: WaterLogTarget? = null,
    val fromWidget: Boolean = false,
)

/** Việc cần làm với thông báo của giờ nhắc khi có kết quả ghi (CONFIRM: đóng thông báo và hiện Toast đã ghi). */
enum class LogNotice { CLOSE, CONFIRM, NOT_LOGGED, EXPIRED_BOX, KEEP }

/**
 * Hàng chờ các lần bấm "Đã uống" (thuần Kotlin, test JVM). Mỗi yêu cầu được lấy một lần; quá hạn trước khi lấy thì bỏ
 * hẳn, quá hạn sau khi lấy thì vẫn nhận kết quả muộn để sửa lại thông báo.
 */
class ReminderLogQueue {
    private var nextId = 1L
    private val waiting = ArrayList<Long>()
    private val jobs = HashMap<Long, ReminderLogJob>()
    private val expired = HashSet<Long>()

    fun add(
        day: String,
        timeOfDayMinutes: Int,
        scheduleIds: List<Int>,
        tappedAtMillis: Long,
        water: WaterLogTarget? = null,
        fromWidget: Boolean = false,
    ): ReminderLogJob {
        val job = ReminderLogJob(
            id = nextId++,
            day = day,
            timeOfDayMinutes = timeOfDayMinutes,
            scheduleIds = scheduleIds,
            tappedAtMillis = tappedAtMillis,
            deadlineMillis = tappedAtMillis + ReminderLogic.LOG_TIMEOUT_MILLIS,
            water = water,
            fromWidget = fromWidget,
        )
        jobs[job.id] = job
        waiting.add(job.id)
        return job
    }

    /** Mã các yêu cầu chưa ai lấy, theo thứ tự bấm. */
    fun waitingIds(): List<Long> = waiting.toList()

    fun take(): ReminderLogJob? = if (waiting.isEmpty()) null else jobs[waiting.removeAt(0)]

    /** Hết hạn mà chưa có kết quả: trả yêu cầu để báo chưa ghi được (một lần); đã có kết quả thì null. */
    fun expire(id: Long): ReminderLogJob? {
        val job = jobs[id] ?: return null
        if (!expired.add(id)) return null
        // Chưa ai lấy: không bao giờ ghi nữa.
        if (waiting.remove(id)) jobs.remove(id)
        return job
    }

    /**
     * Kết quả của yêu cầu: yêu cầu và việc cần làm với thông báo; null nếu không còn yêu cầu đó. [confirmCount]: số
     * lần vừa ghi cần báo "Đã ghi".
     */
    fun complete(id: Long, result: PbReminderLogResult, confirmCount: Int): Pair<ReminderLogJob, LogNotice>? {
        val job = jobs.remove(id) ?: return null
        waiting.remove(id)
        val late = expired.remove(id)
        val notice = when (result) {
            // Đã ghi thì báo (kể cả muộn, thay cho "Chưa ghi được"); không có gì cần báo thì chỉ đóng.
            PbReminderLogResult.LOGGED -> if (confirmCount > 0) LogNotice.CONFIRM else LogNotice.CLOSE
            PbReminderLogResult.NOTHING_TO_LOG -> LogNotice.CLOSE
            PbReminderLogResult.NEEDS_EXPIRED_CHOICE -> LogNotice.EXPIRED_BOX
            // Quá hạn thì đã báo chưa ghi được rồi, không báo lần nữa.
            PbReminderLogResult.FAILED -> if (late) LogNotice.KEEP else LogNotice.NOT_LOGGED
        }
        return job to notice
    }
}
