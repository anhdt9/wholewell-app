package vn.wholewell.app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.widget.Toast

/**
 * Nhắc uống nước (đặc tả water-schedule): **một** chuông cho giờ kế tiếp (không đặt sẵn chuông cho từng giờ), **một**
 * thông báo trên kênh riêng "Nhắc uống nước" (giờ sau thay giờ trước chưa bấm). Nút "Đã uống" ghi nền qua
 * [ReminderLogRunner] như nhắc uống bổ sung.
 */
object WaterReminderScheduler {
    const val CHANNEL_ID = "wholewell_water"
    const val NOTIF_ID = NotificationIds.WATER

    const val ACTION_TRIGGER = "vn.wholewell.app.ACTION_WATER_TRIGGER"
    const val ACTION_LOG = "vn.wholewell.app.ACTION_WATER_LOG"
    const val ACTION_SNOOZE = "vn.wholewell.app.ACTION_WATER_SNOOZE"
    const val ACTION_SNOOZE_TRIGGER = "vn.wholewell.app.ACTION_WATER_SNOOZE_TRIGGER"

    private const val EXTRA_SLOT_ID = "wholewell_water_slot_id"

    private const val KEY_ON = "water_on"
    private const val KEY_SLOTS = "water_slots"
    private const val KEY_HANDLED = "water_handled"
    private const val KEY_SNOOZE = "water_snooze"
    /** Giờ của thông báo đang hiện: "mã|ngày|lượng" (lượng để biết khi nào phải hiện lại cho đúng). */
    private const val KEY_SHOWN = "water_shown"

    /** Mã yêu cầu riêng, tách khỏi nhắc uống bổ sung và "sắp hết". */
    private const val REQUEST_BASE = NotificationIds.WATER_REQUEST
    private const val SILENT_GROUP = "wholewell_silent"

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(ReminderScheduler.PREFS_NAME, Context.MODE_PRIVATE)

    private fun alarmManager(ctx: Context) = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun notifications(ctx: Context) =
        ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun loadSlots(ctx: Context) = WaterReminderLogic.decodeSlots(prefs(ctx).getString(KEY_SLOTS, null))

    private fun loadHandled(ctx: Context) = ReminderLogic.decodeHandled(prefs(ctx).getString(KEY_HANDLED, null))

    private fun loadSnooze(ctx: Context) = WaterReminderLogic.decodeSnooze(prefs(ctx).getString(KEY_SNOOZE, null))

    /** Thay toàn bộ các giờ và dấu của [day]; đóng thông báo, lần nhắc lại của giờ đã đánh dấu hay không còn. */
    fun sync(ctx: Context, enabled: Boolean, slots: List<WaterSlotEntry>, day: String, handledSlotIds: Set<Int>) {
        if (!enabled || slots.isEmpty()) {
            prefs(ctx).edit().putBoolean(KEY_ON, false).remove(KEY_SLOTS).remove(KEY_HANDLED).apply()
            ReminderScheduler.forgetRung(ctx, ReminderLogic.RUNG_WATER, emptySet())
            cancelAlarm(ctx)
            cancelSnooze(ctx)
            cancelNotice(ctx)
            return
        }
        val handled = HandledDay(day, handledSlotIds)
        prefs(ctx).edit()
            .putBoolean(KEY_ON, true)
            .putString(KEY_SLOTS, WaterReminderLogic.encodeSlots(slots))
            .putString(KEY_HANDLED, ReminderLogic.encodeHandled(handled))
            .apply()
        // Giờ vừa bỏ hay vừa dời: quên lần đã kêu của giờ cũ, giờ mới được kêu.
        ReminderScheduler.forgetRung(ctx, ReminderLogic.RUNG_WATER, WaterReminderLogic.rungIds(slots))
        val now = System.currentTimeMillis()
        fun stillDue(slotId: Int, slotDay: String) =
            WaterReminderLogic.shouldShow(slots.firstOrNull { it.slotId == slotId }, slotDay, handled, now)
        shown(ctx)?.let { (slotId, slotDay, amount) ->
            val slot = slots.firstOrNull { it.slotId == slotId }
            when {
                // Đã đánh dấu, đã bỏ, hay vừa dời sang giờ muộn hơn.
                !stillDue(slotId, slotDay) -> cancelNotice(ctx)
                // Vừa sửa lượng của giờ đang nhắc: hiện lại cho đúng lượng sẽ ghi, không kêu lần nữa. Đã vuốt bỏ thì thôi.
                slot != null && slot.amountText != amount && noticeVisible(ctx) -> show(ctx, slot, slotDay, quiet = true)
            }
        }
        // Giờ của lần nhắc lại bị dời muộn hơn thì nhắc theo giờ mới, không theo lần hoãn cũ.
        loadSnooze(ctx)?.let { if (!stillDue(it.slotId, it.day)) cancelSnooze(ctx) }
        // Cập nhật app xóa báo thức của app: đặt lại cả lần "Nhắc sau 30 phút" còn trong khung 2 giờ.
        rearmAll(ctx)
    }

    /** Đặt chuông cho giờ kế tiếp; không còn giờ nào thì hủy chuông. */
    fun arm(ctx: Context) {
        val next = if (prefs(ctx).getBoolean(KEY_ON, false)) {
            WaterReminderLogic.nextAlarm(loadSlots(ctx), loadHandled(ctx), System.currentTimeMillis())
        } else {
            null
        }
        if (next == null) {
            cancelAlarm(ctx)
            return
        }
        val intent = broadcast(ctx, ACTION_TRIGGER, next.slot, next.day)
            .putExtra(ReminderScheduler.EXTRA_TRIGGER_AT, next.triggerAt)
        val pi = PendingIntent.getBroadcast(
            ctx,
            REQUEST_BASE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        ReminderScheduler.arm(alarmManager(ctx), next.triggerAt, pi)
    }

    /** Máy khởi động lại, đổi giờ, vừa cho đặt báo thức đúng giờ: đặt lại chuông và lần nhắc lại còn trong khung. */
    fun rearmAll(ctx: Context) {
        arm(ctx)
        val pending = WaterReminderLogic.rearmSnooze(loadSnooze(ctx), loadSlots(ctx), System.currentTimeMillis())
        if (pending == null) cancelSnooze(ctx) else armSnooze(ctx, pending)
    }

    fun onTrigger(ctx: Context, intent: Intent) {
        val slotId = intent.getIntExtra(EXTRA_SLOT_ID, -1)
        val day = intent.getStringExtra(ReminderScheduler.EXTRA_DAY) ?: return
        val slot = loadSlots(ctx).firstOrNull { it.slotId == slotId }
        val now = System.currentTimeMillis()
        if (prefs(ctx).getBoolean(KEY_ON, false) &&
            slot != null &&
            WaterReminderLogic.shouldShow(slot, day, loadHandled(ctx), now) &&
            // Đã kêu cho lần này (đổi múi giờ hay chỉnh giờ máy lùi lại) thì không kêu lần hai.
            ReminderScheduler.firstRing(ctx, ReminderLogic.RUNG_WATER, WaterReminderLogic.rungId(slot), day)
        ) {
            // Giờ mới thay lần nhắc lại của giờ trước: mỗi lúc chỉ một thông báo nước.
            cancelSnooze(ctx)
            // Trùng giờ với nhắc uống bổ sung: hai thông báo, chỉ thông báo bổ sung kêu.
            show(ctx, slot, day, silent = doseReminderRings(ctx, slot.timeOfDayMinutes, day))
        }
        arm(ctx)
    }

    /** "Nhắc sau 30 phút": hẹn nhắc lại, thông báo đổi thành "Sẽ nhắc lại lúc …". Quá 2 giờ thì giữ nguyên thông báo. */
    fun onSnooze(ctx: Context, intent: Intent) {
        val slot = slotOf(ctx, intent) ?: return
        val day = intent.getStringExtra(ReminderScheduler.EXTRA_DAY) ?: return
        val at = ReminderLogic.snoozeAtMillis(slot.timeOfDayMinutes, day, System.currentTimeMillis()) ?: return
        armSnooze(ctx, PendingWaterSnooze(slot.slotId, day, at))
        val notif = base(ctx, slot)
            .setContentTitle(ReminderLogic.formatSnoozedTitle(at))
            .setOnlyAlertOnce(true)
            .setGroup(SILENT_GROUP)
            .setGroupAlertBehavior(Notification.GROUP_ALERT_SUMMARY)
            .setTimeoutAfter(ReminderLogic.LOGGED_TIMEOUT_MILLIS)
            .setContentIntent(openIntent(ctx))
            .build()
        notifications(ctx).notify(NOTIF_ID, notif)
    }

    fun onSnoozeTrigger(ctx: Context, intent: Intent) {
        prefs(ctx).edit().remove(KEY_SNOOZE).apply()
        val slot = slotOf(ctx, intent)
        val day = intent.getStringExtra(ReminderScheduler.EXTRA_DAY) ?: return
        val on = prefs(ctx).getBoolean(KEY_ON, false)
        if (on && WaterReminderLogic.shouldShow(slot, day, loadHandled(ctx), System.currentTimeMillis())) {
            show(ctx, slot!!, day, repeat = true)
        }
    }

    /** "Đã uống" trên thông báo (Android 12+): đổi thành "Đang ghi", ghi nền; [finish] gọi khi có kết quả hay quá hạn. */
    fun onLog(ctx: Context, intent: Intent, finish: () -> Unit) {
        val slot = slotOf(ctx, intent)
        val day = intent.getStringExtra(ReminderScheduler.EXTRA_DAY)
        if (slot == null || day == null) {
            finish()
            return
        }
        val notif = base(ctx, slot)
            .setContentText(ReminderLogic.TEXT_LOGGING)
            .setOnlyAlertOnce(true)
            .setContentIntent(openIntent(ctx))
            .build()
        notifications(ctx).notify(NOTIF_ID, notif)
        ReminderLogRunner.submit(
            ctx,
            day,
            slot.timeOfDayMinutes,
            emptyList(),
            water = WaterLogTarget(slot.slotId, slot.amountText),
            finish = finish,
        )
    }

    /** Ghi xong: đóng thông báo, Toast "Đã ghi 200 ml nước". Gọi trên luồng chính. */
    fun confirmLogged(ctx: Context, target: WaterLogTarget) {
        closeNotice(ctx, target)
        Toast.makeText(ctx.applicationContext, WaterReminderLogic.loggedToast(target.amountText), Toast.LENGTH_SHORT)
            .show()
    }

    /** Đóng thông báo của giờ [target]; giờ sau vừa thay thông báo đó thì để yên. */
    fun closeNotice(ctx: Context, target: WaterLogTarget) {
        val current = shown(ctx)
        if (current == null || current.first == target.slotId) cancelNotice(ctx)
    }

    /** Chưa ghi được: thay thông báo, có chuông, không tự mất; chạm mở thời gian biểu uống nước. */
    fun showNotLogged(ctx: Context, timeOfDayMinutes: Int, target: WaterLogTarget) {
        ensureChannel(ctx)
        val slot = WaterSlotEntry(target.slotId, timeOfDayMinutes, target.amountText, "")
        val notif = base(ctx, slot)
            .setContentText(WaterReminderLogic.TEXT_LOG_FAILED)
            .setStyle(Notification.BigTextStyle().bigText(WaterReminderLogic.TEXT_LOG_FAILED))
            .setContentIntent(openIntent(ctx))
            .build()
        val nm = notifications(ctx)
        // Gỡ trước để thông báo mới kêu và hiện nổi như thông báo nhắc.
        nm.cancel(NOTIF_ID)
        nm.notify(NOTIF_ID, notif)
        prefs(ctx).edit().remove(KEY_SHOWN).apply()
    }

    fun cancelNotice(ctx: Context) {
        notifications(ctx).cancel(NOTIF_ID)
        prefs(ctx).edit().remove(KEY_SHOWN).apply()
    }

    // ---------------------------------------------------------------- phần trong

    private fun show(
        ctx: Context,
        slot: WaterSlotEntry,
        day: String,
        silent: Boolean = false,
        repeat: Boolean = false,
        quiet: Boolean = false,
    ) {
        ensureChannel(ctx)
        val now = System.currentTimeMillis()
        val open = openIntent(ctx)
        val log = actionIntent(ctx, ACTION_LOG, REQUEST_BASE + 2, slot, day)
        val take = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            Notification.Action.Builder(null, "Đã uống", log).setAuthenticationRequired(true)
        } else {
            // Máy cũ không bắt mở khóa được trước khi ghi: mở app ở thời gian biểu để bấm "Đã uống".
            Notification.Action.Builder(null, "Đã uống", open)
        }
        val builder = base(ctx, slot)
            .setContentText(slot.amountText)
            .setTimeoutAfter(
                if (repeat || quiet) {
                    ReminderLogic.repeatTimeoutMillis(slot.timeOfDayMinutes, day, now)
                } else {
                    ReminderLogic.TIMEOUT_MILLIS
                },
            )
            .setContentIntent(open)
            .addAction(take.build())
        if (ReminderLogic.snoozeAtMillis(slot.timeOfDayMinutes, day, now) != null) {
            val snooze = actionIntent(ctx, ACTION_SNOOZE, REQUEST_BASE + 3, slot, day)
            builder.addAction(Notification.Action.Builder(null, ReminderLogic.TEXT_SNOOZE, snooze).build())
        }
        if (silent) {
            builder.setGroup(SILENT_GROUP).setGroupAlertBehavior(Notification.GROUP_ALERT_SUMMARY)
        }
        if (quiet) builder.setOnlyAlertOnce(true)
        val nm = notifications(ctx)
        // Gỡ trước để lần nhắc lại kêu và hiện nổi như lần đầu.
        if (repeat) nm.cancel(NOTIF_ID)
        nm.notify(NOTIF_ID, builder.build())
        prefs(ctx).edit().putString(KEY_SHOWN, "${slot.slotId}|$day|${slot.amountText}").apply()
    }

    private fun base(ctx: Context, slot: WaterSlotEntry): Notification.Builder =
        Notification.Builder(ctx, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_wholewell)
            .setContentTitle(WaterReminderLogic.title(slot.timeOfDayMinutes))
            // Giờ và lượng nước không nói gì về sức khỏe hay sản phẩm (đặc tả water-schedule): màn hình khóa hiện đủ.
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setAutoCancel(true)

    private fun ensureChannel(ctx: Context) {
        val nm = notifications(ctx)
        if (nm.getNotificationChannel(CHANNEL_ID) != null) return
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL_ID, "Nhắc uống nước", NotificationManager.IMPORTANCE_HIGH).apply {
                description = "Thông báo khi tới giờ uống nước theo thời gian biểu"
            },
        )
    }

    /** Nhắc uống bổ sung có kêu ở đúng giờ này không: còn lịch chưa đánh dấu và người dùng không tắt tiếng kênh đó. */
    private fun doseReminderRings(ctx: Context, timeOfDayMinutes: Int, day: String): Boolean {
        val channel = notifications(ctx).getNotificationChannel(ReminderScheduler.NOTIF_CHANNEL_ID)
        if (channel != null && channel.importance < NotificationManager.IMPORTANCE_DEFAULT) return false
        return ReminderScheduler.loadSlots(ctx).any {
            it.timeOfDayMinutes == timeOfDayMinutes &&
                ReminderLogic.dueEntries(it, day, ReminderScheduler.loadHandled(ctx)).isNotEmpty()
        }
    }

    private fun noticeVisible(ctx: Context): Boolean = notifications(ctx).activeNotifications.any { it.id == NOTIF_ID }

    /** Giờ của thông báo hiện gần nhất: mã, ngày, lượng ghi trên thông báo (người dùng có thể đã vuốt bỏ). */
    private fun shown(ctx: Context): Triple<Int, String, String>? {
        val parts = prefs(ctx).getString(KEY_SHOWN, null)?.split('|', limit = 3) ?: return null
        return if (parts.size == 3) Triple(parts[0].toIntOrNull() ?: return null, parts[1], parts[2]) else null
    }

    private fun slotOf(ctx: Context, intent: Intent): WaterSlotEntry? {
        val slotId = intent.getIntExtra(EXTRA_SLOT_ID, -1)
        return loadSlots(ctx).firstOrNull { it.slotId == slotId }
    }

    private fun broadcast(ctx: Context, action: String, slot: WaterSlotEntry, day: String): Intent =
        Intent(ctx, ReminderReceiver::class.java).apply {
            this.action = action
            putExtra(EXTRA_SLOT_ID, slot.slotId)
            putExtra(ReminderScheduler.EXTRA_DAY, day)
            // Ghi ngay: ưu tiên như nút "Đã uống" của nhắc uống bổ sung để kịp hạn 8 giây.
            if (action == ACTION_LOG) addFlags(Intent.FLAG_RECEIVER_FOREGROUND)
        }

    private fun actionIntent(ctx: Context, action: String, requestCode: Int, slot: WaterSlotEntry, day: String) =
        PendingIntent.getBroadcast(
            ctx,
            requestCode,
            broadcast(ctx, action, slot, day),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    /** Mở app ở thời gian biểu uống nước, mục Hôm nay. */
    private fun openIntent(ctx: Context): PendingIntent =
        PendingIntent.getActivity(
            ctx,
            REQUEST_BASE + 4,
            Intent(ctx, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(ReminderScheduler.EXTRA_ACTION_KIND, "openWaterSchedule")
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    private fun armSnooze(ctx: Context, pending: PendingWaterSnooze) {
        val slot = loadSlots(ctx).firstOrNull { it.slotId == pending.slotId } ?: return
        prefs(ctx).edit().putString(KEY_SNOOZE, WaterReminderLogic.encodeSnooze(pending)).apply()
        val pi = actionIntent(ctx, ACTION_SNOOZE_TRIGGER, REQUEST_BASE + 1, slot, pending.day)
        ReminderScheduler.arm(alarmManager(ctx), pending.atMillis, pi)
    }

    private fun cancelSnooze(ctx: Context) {
        val intent = Intent(ctx, ReminderReceiver::class.java).apply { action = ACTION_SNOOZE_TRIGGER }
        cancelBroadcast(ctx, REQUEST_BASE + 1, intent)
        prefs(ctx).edit().remove(KEY_SNOOZE).apply()
    }

    private fun cancelAlarm(ctx: Context) =
        cancelBroadcast(ctx, REQUEST_BASE, Intent(ctx, ReminderReceiver::class.java).apply { action = ACTION_TRIGGER })

    private fun cancelBroadcast(ctx: Context, requestCode: Int, intent: Intent) {
        PendingIntent.getBroadcast(
            ctx,
            requestCode,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        )?.let {
            alarmManager(ctx).cancel(it)
            it.cancel()
        }
    }
}
