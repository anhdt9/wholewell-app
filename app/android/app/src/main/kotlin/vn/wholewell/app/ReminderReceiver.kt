package vn.wholewell.app

import android.app.AlarmManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class ReminderReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_TRIGGER = "vn.wholewell.app.ACTION_REMINDER_TRIGGER"
    }

    override fun onReceive(context: Context, intent: Intent) {
        val slots = ReminderScheduler.loadSlots(context)
        val today = ReminderScheduler.today()
        when (intent.action) {
            ACTION_TRIGGER -> {
                val tod = intent.getIntExtra(ReminderScheduler.EXTRA_TIME_OF_DAY, -1)
                if (tod < 0) return
                val slot = slots.firstOrNull { it.timeOfDayMinutes == tod } ?: return
                // Chỉ nhắc lịch còn hiệu lực hôm nay và chưa đánh dấu hôm nay.
                val due = ReminderLogic.dueEntries(slot, today, ReminderScheduler.loadHandled(context))
                if (due.isNotEmpty()) {
                    ReminderScheduler.showDoseNotification(context, slot, due)
                }
                if (ReminderLogic.hasEntriesFrom(slot, ReminderLogic.nextDay(today))) {
                    // Đặt lại cho ngày hôm sau.
                    ReminderScheduler.scheduleSingleAlarm(context, slot, minDelayFromNow = true)
                } else {
                    // Khung không còn lịch nào từ mai: gỡ khỏi danh sách, không đặt chuông nữa.
                    ReminderScheduler.saveSlots(context, slots.filter { it.timeOfDayMinutes != tod })
                }
            }

            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            // Vừa được cho đặt báo thức chính xác (Android 12+): đặt lại ngay để chuông đang chờ thành đúng giờ.
            AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED,
            -> {
                for (slot in slots) {
                    if (ReminderLogic.hasEntriesFrom(slot, today)) {
                        ReminderScheduler.scheduleSingleAlarm(context, slot)
                    }
                }
            }
        }
    }
}
