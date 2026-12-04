package vn.wholewell.app

import android.app.AlarmManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class ReminderReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_TRIGGER = "vn.wholewell.app.ACTION_REMINDER_TRIGGER"
        /** Nút "Đã uống" trên thông báo (Android 12+): ghi ngay, không mở app. */
        const val ACTION_LOG_DOSE = "vn.wholewell.app.ACTION_REMINDER_LOG_DOSE"
    }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_TRIGGER -> remind(context, intent)
            ACTION_LOG_DOSE -> logDose(context, intent)
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            // Vừa được cho đặt báo thức chính xác (Android 12+): đặt lại ngay để chuông đang chờ thành đúng giờ.
            AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED,
            -> {
                val today = ReminderScheduler.today()
                for (slot in ReminderScheduler.loadSlots(context)) {
                    if (ReminderLogic.hasEntriesFrom(slot, today)) {
                        ReminderScheduler.scheduleSingleAlarm(context, slot)
                    }
                }
            }
        }
    }

    /** Chuông của một giờ nhắc: hiện thông báo rồi đặt chuông kế tiếp. */
    private fun remind(context: Context, intent: Intent) {
        val tod = intent.getIntExtra(ReminderScheduler.EXTRA_TIME_OF_DAY, -1)
        if (tod < 0) return
        val slots = ReminderScheduler.loadSlots(context)
        val slot = slots.firstOrNull { it.timeOfDayMinutes == tod } ?: return
        // Chuông tới trễ qua nửa đêm vẫn tính cho ngày đã đặt.
        val day = ReminderLogic.alarmDay(
            intent.getLongExtra(ReminderScheduler.EXTRA_TRIGGER_AT, 0L),
            tod,
            System.currentTimeMillis(),
        )
        // Chỉ nhắc lịch còn hiệu lực ngày đó và chưa đánh dấu ngày đó.
        val due = ReminderLogic.dueEntries(slot, day, ReminderScheduler.loadHandled(context))
        if (due.isNotEmpty()) {
            ReminderScheduler.showDoseNotification(context, slot, due, day)
        }
        if (ReminderLogic.hasEntriesFrom(slot, ReminderLogic.nextDay(day))) {
            // Đặt lại cho ngày hôm sau.
            ReminderScheduler.scheduleSingleAlarm(context, slot, minDelayFromNow = true)
        } else {
            // Khung không còn lịch nào từ mai: gỡ khỏi danh sách, không đặt chuông nữa.
            ReminderScheduler.saveSlots(context, slots.filter { it.timeOfDayMinutes != tod })
        }
    }

    /** "Đã uống": đổi thông báo thành "Đang ghi", giữ tiến trình tới khi có kết quả hoặc quá hạn. */
    private fun logDose(context: Context, intent: Intent) {
        val tod = intent.getIntExtra(ReminderScheduler.EXTRA_TIME_OF_DAY, -1)
        if (tod < 0) return
        val ids = intent.getIntArrayExtra(ReminderScheduler.EXTRA_SCHEDULE_IDS)?.toList() ?: emptyList()
        val day = intent.getStringExtra(ReminderScheduler.EXTRA_DAY)
            ?: ReminderLogic.reminderDay(tod, System.currentTimeMillis())
        ReminderScheduler.showLoggingNotice(context, tod, ids, day)
        val pending = goAsync()
        ReminderLogRunner.submit(context, day, tod, ids) { pending.finish() }
    }
}
