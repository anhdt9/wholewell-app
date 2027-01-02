package vn.wholewell.app

import android.app.AlarmManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class ReminderReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_TRIGGER = "vn.wholewell.app.ACTION_REMINDER_TRIGGER"
        /** Nút "Đã uống" trên thông báo (Android 12+): ghi ngay, không mở app. */
        const val ACTION_WIDGET_LOG = "vn.wholewell.app.ACTION_WIDGET_LOG"
        const val ACTION_LOG_DOSE = "vn.wholewell.app.ACTION_REMINDER_LOG_DOSE"
        /** Nút "Nhắc sau 30 phút" trên thông báo: hoãn, không mở app. */
        const val ACTION_SNOOZE = "vn.wholewell.app.ACTION_REMINDER_SNOOZE"
        /** Chuông "Có sản phẩm sắp hết" lúc 9 giờ sáng. */
        const val ACTION_LOW_STOCK = "vn.wholewell.app.ACTION_LOW_STOCK"
        /** Chuông "Có hộp tới tháng hết hạn" lúc 9 giờ sáng. */
        const val ACTION_EXPIRY = "vn.wholewell.app.ACTION_EXPIRY"
        /** Chuông nhắc lại sau khi hoãn. */
        const val ACTION_SNOOZE_TRIGGER = "vn.wholewell.app.ACTION_REMINDER_SNOOZE_TRIGGER"
    }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_TRIGGER -> remind(context, intent)
            ACTION_LOG_DOSE -> logDose(context, intent)
            ACTION_WIDGET_LOG -> {
                if (!context.getSystemService(android.app.KeyguardManager::class.java).isKeyguardLocked &&
                    DoseWidgetProvider.canDirectLog(context, intent)) {
                    logDose(context, intent, fromWidget = true)
                } else {
                    DoseWidgetProvider.refresh(context)
                }
            }
            ACTION_SNOOZE -> snooze(context, intent)
            ACTION_SNOOZE_TRIGGER -> remindAgain(context, intent)
            ReminderSpeechService.ACTION_STOP -> ReminderSpeechService.onStopIntent(intent)
            ACTION_LOW_STOCK -> ReminderScheduler.fireLowStock(context)
            ACTION_EXPIRY -> ReminderScheduler.fireExpiry(context)
            WaterReminderScheduler.ACTION_TRIGGER -> WaterReminderScheduler.onTrigger(context, intent)
            WaterReminderScheduler.ACTION_SNOOZE -> WaterReminderScheduler.onSnooze(context, intent)
            WaterReminderScheduler.ACTION_SNOOZE_TRIGGER -> WaterReminderScheduler.onSnoozeTrigger(context, intent)
            WorkoutReminderScheduler.ACTION_TRIGGER -> WorkoutReminderScheduler.onTrigger(context, intent)
            WaterReminderScheduler.ACTION_LOG -> {
                val pending = goAsync()
                WaterReminderScheduler.onLog(context, intent) { pending.finish() }
            }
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
                // Báo thức bị xóa khi tắt máy: đặt lại các lần "Nhắc sau 30 phút" còn trong khung 2 giờ.
                ReminderScheduler.rearmSnoozes(context)
                // Chỉ khi máy bật lại: đổi giờ máy hay múi giờ thì các giờ đã qua không phải là giờ bị lỡ.
                if (intent.action == Intent.ACTION_BOOT_COMPLETED) ReminderScheduler.remindMissed(context)
                ReminderScheduler.armLowStock(context)
                ReminderScheduler.armExpiry(context)
                WaterReminderScheduler.rearmAll(context)
                WorkoutReminderScheduler.arm(context)
                DoseWidgetProvider.refresh(context)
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
        // Đã kêu cho lần này (đổi múi giờ hay chỉnh giờ máy lùi lại) thì không kêu lần hai.
        if (due.isNotEmpty() && ReminderScheduler.firstRing(context, ReminderLogic.RUNG_DOSE, tod, day)) {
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

    /** "Nhắc sau 30 phút": hẹn nhắc lại, thông báo đổi thành "Sẽ nhắc lại lúc {giờ}". */
    private fun snooze(context: Context, intent: Intent) {
        val tod = intent.getIntExtra(ReminderScheduler.EXTRA_TIME_OF_DAY, -1)
        if (tod < 0) return
        val ids = intent.getIntArrayExtra(ReminderScheduler.EXTRA_SCHEDULE_IDS)?.toList() ?: emptyList()
        val day = intent.getStringExtra(ReminderScheduler.EXTRA_DAY)
            ?: ReminderLogic.reminderDay(tod, System.currentTimeMillis())
        // Quá khung 2 giờ sau giờ lịch thì không hoãn nữa: giữ nguyên thông báo.
        val at = ReminderLogic.snoozeAtMillis(tod, day, System.currentTimeMillis()) ?: return
        ReminderScheduler.scheduleSnooze(context, tod, day, at)
        ReminderScheduler.showSnoozedNotice(context, tod, ids, day, at)
    }

    /** Tới giờ nhắc lại: hiện lại thông báo nếu còn lịch chưa đánh dấu của giờ đó trong ngày đó. */
    private fun remindAgain(context: Context, intent: Intent) {
        val tod = intent.getIntExtra(ReminderScheduler.EXTRA_TIME_OF_DAY, -1)
        val day = intent.getStringExtra(ReminderScheduler.EXTRA_DAY)
        if (tod < 0 || day == null) return
        ReminderScheduler.finishSnooze(context, tod)
        val slot = ReminderScheduler.loadSlots(context).firstOrNull { it.timeOfDayMinutes == tod } ?: return
        val due = ReminderLogic.dueEntries(slot, day, ReminderScheduler.loadHandled(context))
        if (due.isNotEmpty()) ReminderScheduler.showDoseNotification(context, slot, due, day, repeat = true)
    }

    /** "Đã uống": đổi thông báo thành "Đang ghi" nếu đang mở (hoặc từ thông báo), rồi chạy nền. */
    private fun logDose(context: Context, intent: Intent, fromWidget: Boolean = false) {
        val tod = intent.getIntExtra(ReminderScheduler.EXTRA_TIME_OF_DAY, -1)
        if (tod < 0) return
        val ids = intent.getIntArrayExtra(ReminderScheduler.EXTRA_SCHEDULE_IDS)?.toList() ?: emptyList()
        val day = intent.getStringExtra(ReminderScheduler.EXTRA_DAY)
            ?: ReminderLogic.reminderDay(tod, System.currentTimeMillis())
        if (!fromWidget || ReminderScheduler.hasActiveNotice(context, tod)) {
            ReminderScheduler.showLoggingNotice(context, tod, ids, day)
        }
        val pending = goAsync()
        ReminderLogRunner.submit(context, day, tod, ids, fromWidget = fromWidget) { pending.finish() }
    }
}
