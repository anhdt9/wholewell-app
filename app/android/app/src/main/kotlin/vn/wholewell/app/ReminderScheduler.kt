package vn.wholewell.app

import android.app.Activity
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.widget.Toast
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

/** Phía Android của kênh nhắc giờ; [background]: gắn với engine không giao diện ghi từ nút "Đã uống". */
class ReminderScheduler(
    private val context: Context,
    private val activity: Activity?,
    private val flutterApi: ReminderFlutterApi,
    private val background: Boolean = false,
) : ReminderHostApi {

    companion object {
        const val NOTIF_CHANNEL_ID = "wholewell_dose_reminders"
        const val NOTIF_ALERT_CHANNEL_ID = "wholewell_ul_alerts"
        const val NOTIF_LOW_STOCK_CHANNEL_ID = "wholewell_low_stock"
        const val PREFS_NAME = "wholewell_reminders_meta"
        /** Dạng cũ (chưa có ngày hiệu lực); chỉ đọc khi chưa có [KEY_SLOTS_V2]. */
        const val KEY_SLOTS = "slots_json"
        const val KEY_SLOTS_V2 = "slots_v2"
        const val KEY_HANDLED = "handled_day"
        const val KEY_SNOOZES = "snoozes"
        const val KEY_LOW_ON = "low_stock_on"
        const val KEY_LOW_ENTRIES = "low_stock_entries"
        const val KEY_LOW_FIRED = "low_stock_fired"
        const val KEY_EXPIRY_ON = "expiry_on"
        const val KEY_EXPIRY_ENTRIES = "expiry_entries"
        const val KEY_EXPIRY_FIRED = "expiry_fired"
        /** Các lần nhắc đã kêu (bổ sung, nước, tập) của hôm qua và hôm nay, xem [ReminderLogic.rungKey]. */
        const val KEY_RUNG = "rung"
        const val REQUEST_CODE_PERMISSION = 4201
        /** Nhóm không có bản tóm tắt, chỉ để thông báo không kêu. */
        private const val SILENT_GROUP = "wholewell_silent"

        const val EXTRA_ACTION_KIND = "wholewell_action_kind"
        const val EXTRA_TIME_OF_DAY = "wholewell_time_of_day"
        const val EXTRA_SCHEDULE_IDS = "wholewell_schedule_ids"
        /** Ngày của lần nhắc trên thông báo (`YYYY-MM-DD`). */
        const val EXTRA_DAY = "wholewell_day"
        /** Giờ đã đặt của chuông (mili giây từ epoch). */
        const val EXTRA_TRIGGER_AT = "wholewell_trigger_at"

        /** Mã yêu cầu của nút "Nhắc sau 30 phút" và của chuông nhắc lại (cộng với giờ nhắc, tách khỏi chuông chính). */
        private const val SNOOZE_ACTION_BASE = 200_000
        private const val SNOOZE_TRIGGER_BASE = 300_000
        private const val LOW_STOCK_REQUEST = NotificationIds.LOW_STOCK_REQUEST
        private const val EXPIRY_REQUEST = NotificationIds.EXPIRY_REQUEST

        fun notificationIdForTime(minutesOfDay: Int): Int = NotificationIds.forDoseTime(minutesOfDay)

        fun ensureChannels(ctx: Context) {
            val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.getNotificationChannel(NOTIF_CHANNEL_ID) == null) {
                nm.createNotificationChannel(
                    NotificationChannel(
                        NOTIF_CHANNEL_ID,
                        "Nhắc giờ uống bổ sung",
                        NotificationManager.IMPORTANCE_HIGH,
                    ).apply {
                        description = "Thông báo chung khi tới giờ uống theo lịch"
                    },
                )
            }
            if (nm.getNotificationChannel(NOTIF_LOW_STOCK_CHANNEL_ID) == null) {
                nm.createNotificationChannel(
                    NotificationChannel(
                        NOTIF_LOW_STOCK_CHANNEL_ID,
                        "Kho sắp hết",
                        NotificationManager.IMPORTANCE_DEFAULT,
                    ).apply {
                        description = "Thông báo chung khi có sản phẩm sắp hết"
                    },
                )
            }
            if (nm.getNotificationChannel(NOTIF_ALERT_CHANNEL_ID) == null) {
                nm.createNotificationChannel(
                    NotificationChannel(
                        NOTIF_ALERT_CHANNEL_ID,
                        "Thông báo cảnh báo giới hạn",
                        NotificationManager.IMPORTANCE_HIGH,
                    ).apply {
                        description = "Thông báo chung khi có thông tin mới cần xem"
                    },
                )
            }
        }

        fun canScheduleExact(am: AlarmManager): Boolean =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) am.canScheduleExactAlarms() else true

        /** Khung giờ đã lưu; chưa có dạng mới thì đọc dạng cũ. */
        fun loadSlots(ctx: Context): List<ReminderSlot> {
            val prefs = ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            return if (prefs.contains(KEY_SLOTS_V2)) {
                ReminderLogic.decodeSlots(prefs.getString(KEY_SLOTS_V2, null))
            } else {
                ReminderLogic.decodeLegacySlots(prefs.getString(KEY_SLOTS, null))
            }
        }

        fun saveSlots(ctx: Context, slots: List<ReminderSlot>) {
            ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit()
                .putString(KEY_SLOTS_V2, ReminderLogic.encodeSlots(slots))
                .remove(KEY_SLOTS)
                .apply()
        }

        fun loadHandled(ctx: Context): HandledDay? =
            ReminderLogic.decodeHandled(
                ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).getString(KEY_HANDLED, null),
            )

        fun today(): String = ReminderLogic.dayKey(System.currentTimeMillis())

        /**
         * Lần nhắc [kind]/[id] của [day] chưa kêu thì ghi là đã kêu và trả true; đã kêu thì false (đổi múi giờ hay chỉnh
         * giờ máy lùi lại làm chuông của lần đó được đặt lại).
         */
        fun firstRing(ctx: Context, kind: String, id: Int, day: String): Boolean {
            val prefs = ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val rung = ReminderLogic.decodeRung(prefs.getString(KEY_RUNG, null))
            val key = ReminderLogic.rungKey(kind, id, day)
            if (key in rung) return false
            prefs.edit().putString(KEY_RUNG, ReminderLogic.encodeRung(ReminderLogic.addRung(rung, key, today()))).apply()
            return true
        }

        /** Quên các lần đã kêu của [kind] có mã không còn trong [ids] (bỏ giờ, tắt nhắc, rút đồng ý). */
        fun forgetRung(ctx: Context, kind: String, ids: Set<Int>) {
            val prefs = ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val rung = ReminderLogic.decodeRung(prefs.getString(KEY_RUNG, null))
            val kept = ReminderLogic.keepRung(rung, kind, ids)
            if (kept == rung) return
            prefs.edit().apply {
                if (kept.isEmpty()) remove(KEY_RUNG) else putString(KEY_RUNG, ReminderLogic.encodeRung(kept))
            }.apply()
        }

        fun scheduleSingleAlarm(ctx: Context, slot: ReminderSlot, minDelayFromNow: Boolean = false) {
            val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val now = System.currentTimeMillis() + if (minDelayFromNow) 61_000L else 0L
            val triggerAt = ReminderLogic.nextTriggerAtMillis(slot.timeOfDayMinutes, now)
            val intent = Intent(ctx, ReminderReceiver::class.java).apply {
                action = ReminderReceiver.ACTION_TRIGGER
                putExtra(EXTRA_TIME_OF_DAY, slot.timeOfDayMinutes)
                putExtra(EXTRA_TRIGGER_AT, triggerAt)
            }
            val pi = PendingIntent.getBroadcast(
                ctx,
                slot.timeOfDayMinutes,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            arm(am, triggerAt, pi)
        }

        /** Đặt báo thức đúng giờ khi được phép, không thì gần đúng giờ. */
        internal fun arm(am: AlarmManager, triggerAt: Long, pi: PendingIntent) {
            try {
                if (canScheduleExact(am)) {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
                } else {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
                }
            } catch (_: SecurityException) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
            }
        }

        fun loadSnoozes(ctx: Context): List<PendingSnooze> =
            ReminderLogic.decodeSnoozes(
                ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).getString(KEY_SNOOZES, null),
            )

        private fun saveSnoozes(ctx: Context, snoozes: List<PendingSnooze>) {
            ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit()
                .putString(KEY_SNOOZES, ReminderLogic.encodeSnoozes(snoozes))
                .apply()
        }

        private fun snoozePendingIntent(ctx: Context, tod: Int, flags: Int, day: String? = null, at: Long = 0L): PendingIntent? {
            val intent = Intent(ctx, ReminderReceiver::class.java).apply {
                action = ReminderReceiver.ACTION_SNOOZE_TRIGGER
                putExtra(EXTRA_TIME_OF_DAY, tod)
                if (day != null) putExtra(EXTRA_DAY, day)
                putExtra(EXTRA_TRIGGER_AT, at)
            }
            return PendingIntent.getBroadcast(ctx, SNOOZE_TRIGGER_BASE + tod, intent, flags or PendingIntent.FLAG_IMMUTABLE)
        }

        /** Đặt lần nhắc lại của giờ [tod] ngày [day] lúc [atMillis]; thay lần nhắc lại trước của giờ đó. */
        fun scheduleSnooze(ctx: Context, tod: Int, day: String, atMillis: Long) {
            val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val pi = snoozePendingIntent(ctx, tod, PendingIntent.FLAG_UPDATE_CURRENT, day, atMillis) ?: return
            arm(am, atMillis, pi)
            saveSnoozes(ctx, loadSnoozes(ctx).filterNot { it.timeOfDayMinutes == tod } + PendingSnooze(tod, day, atMillis))
        }

        /** Hủy lần nhắc lại đang chờ của giờ [tod] (đã đánh dấu, giờ bị bỏ, hoặc tắt nhắc giờ). */
        fun cancelSnooze(ctx: Context, tod: Int) {
            val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            snoozePendingIntent(ctx, tod, PendingIntent.FLAG_NO_CREATE)?.let {
                am.cancel(it)
                it.cancel()
            }
            saveSnoozes(ctx, loadSnoozes(ctx).filterNot { it.timeOfDayMinutes == tod })
        }

        /** Lần nhắc lại của giờ [tod] vừa tới (hoặc không còn cần): bỏ khỏi danh sách chờ. */
        fun finishSnooze(ctx: Context, tod: Int) =
            saveSnoozes(ctx, loadSnoozes(ctx).filterNot { it.timeOfDayMinutes == tod })

        private fun lowStockPendingIntent(ctx: Context, flags: Int): PendingIntent? {
            val intent = Intent(ctx, ReminderReceiver::class.java).apply { action = ReminderReceiver.ACTION_LOW_STOCK }
            return PendingIntent.getBroadcast(ctx, LOW_STOCK_REQUEST, intent, flags or PendingIntent.FLAG_IMMUTABLE)
        }

        /** Đặt (hoặc hủy) chuông "sắp hết" kế tiếp theo danh sách đã lưu. */
        fun armLowStock(ctx: Context) {
            val prefs = ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val at = if (prefs.getBoolean(KEY_LOW_ON, false)) {
                ReminderLogic.nextLowStockAlarmMillis(
                    ReminderLogic.decodeLowStock(prefs.getString(KEY_LOW_ENTRIES, null)),
                    ReminderLogic.decodeIds(prefs.getString(KEY_LOW_FIRED, null)),
                    System.currentTimeMillis(),
                )
            } else {
                null
            }
            if (at == null) {
                lowStockPendingIntent(ctx, PendingIntent.FLAG_NO_CREATE)?.let {
                    am.cancel(it)
                    it.cancel()
                }
                return
            }
            lowStockPendingIntent(ctx, PendingIntent.FLAG_UPDATE_CURRENT)?.let { arm(am, at, it) }
        }

        /**
         * Chuông "sắp hết" tới: báo một thông báo chung nếu có sản phẩm đã tới ngày sắp hết mà chưa báo, ghi nhớ đã báo,
         * rồi đặt chuông kế tiếp.
         */
        fun fireLowStock(ctx: Context) {
            val prefs = ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            if (prefs.getBoolean(KEY_LOW_ON, false)) {
                val entries = ReminderLogic.decodeLowStock(prefs.getString(KEY_LOW_ENTRIES, null))
                val fired = ReminderLogic.decodeIds(prefs.getString(KEY_LOW_FIRED, null))
                val due = ReminderLogic.lowStockDue(entries, fired, today())
                if (due.isNotEmpty()) {
                    showLowStockNotice(ctx, ReminderLogic.lowStockBody(due))
                    prefs.edit().putString(KEY_LOW_FIRED, ReminderLogic.encodeIds(fired + due.map { it.productId })).apply()
                }
            }
            armLowStock(ctx)
        }

        private fun showLowStockNotice(ctx: Context, body: String) {
            ensureChannels(ctx)
            val notif = Notification.Builder(ctx, NOTIF_LOW_STOCK_CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_stat_wholewell)
                .setContentTitle(ReminderLogic.TEXT_LOW_STOCK_TITLE)
                .setContentText(body)
                // Nhiều sản phẩm: kéo xuống thấy đủ mỗi sản phẩm một dòng.
                .setStyle(Notification.BigTextStyle().bigText(body))
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setAutoCancel(true)
                // Đặc tả stock-overview-expiry: chạm mở màn Kho.
                .setContentIntent(activityIntent(ctx, "openStock", LOW_STOCK_REQUEST + 1, 0, emptyList(), ""))
                .build()
            notificationManager(ctx).notify(NotificationIds.LOW_STOCK, notif)
        }

        private fun expiryPendingIntent(ctx: Context, flags: Int): PendingIntent? {
            val intent = Intent(ctx, ReminderReceiver::class.java).apply { action = ReminderReceiver.ACTION_EXPIRY }
            return PendingIntent.getBroadcast(ctx, EXPIRY_REQUEST, intent, flags or PendingIntent.FLAG_IMMUTABLE)
        }

        /** Đặt (hoặc hủy) chuông "tới tháng hết hạn" kế tiếp theo danh sách đã lưu (mỗi mục là một hộp). */
        fun armExpiry(ctx: Context) {
            val prefs = ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val at = if (prefs.getBoolean(KEY_EXPIRY_ON, false)) {
                ReminderLogic.nextLowStockAlarmMillis(
                    ReminderLogic.decodeLowStock(prefs.getString(KEY_EXPIRY_ENTRIES, null)),
                    ReminderLogic.decodeIds(prefs.getString(KEY_EXPIRY_FIRED, null)),
                    System.currentTimeMillis(),
                )
            } else {
                null
            }
            if (at == null) {
                expiryPendingIntent(ctx, PendingIntent.FLAG_NO_CREATE)?.let {
                    am.cancel(it)
                    it.cancel()
                }
                return
            }
            expiryPendingIntent(ctx, PendingIntent.FLAG_UPDATE_CURRENT)?.let { arm(am, at, it) }
        }

        /** Chuông "tới tháng hết hạn" tới: báo các hộp đã tới ngày nhắc mà chưa báo, ghi nhớ, rồi đặt chuông kế tiếp. */
        fun fireExpiry(ctx: Context) {
            val prefs = ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            if (prefs.getBoolean(KEY_EXPIRY_ON, false)) {
                val entries = ReminderLogic.decodeLowStock(prefs.getString(KEY_EXPIRY_ENTRIES, null))
                val fired = ReminderLogic.decodeIds(prefs.getString(KEY_EXPIRY_FIRED, null))
                val due = ReminderLogic.lowStockDue(entries, fired, today())
                if (due.isNotEmpty()) {
                    showExpiryNotice(ctx, ReminderLogic.lowStockBody(due))
                    prefs.edit().putString(KEY_EXPIRY_FIRED, ReminderLogic.encodeIds(fired + due.map { it.productId })).apply()
                }
            }
            armExpiry(ctx)
        }

        private fun showExpiryNotice(ctx: Context, body: String) {
            ensureChannels(ctx)
            val notif = Notification.Builder(ctx, NOTIF_LOW_STOCK_CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_stat_wholewell)
                .setContentTitle(ReminderLogic.TEXT_EXPIRY_TITLE)
                .setContentText(body)
                .setStyle(Notification.BigTextStyle().bigText(body))
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setAutoCancel(true)
                .setContentIntent(activityIntent(ctx, "openExpiring", EXPIRY_REQUEST + 1, 0, emptyList(), ""))
                .build()
            notificationManager(ctx).notify(NotificationIds.EXPIRY, notif)
        }

        /** Máy khởi động lại hay đổi giờ: đặt lại các lần nhắc lại còn trong khung 2 giờ. */
        fun rearmSnoozes(ctx: Context) {
            val keep = ReminderLogic.rearmSnoozes(loadSnoozes(ctx), System.currentTimeMillis())
            saveSnoozes(ctx, keep)
            val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            for (s in keep) {
                val pi = snoozePendingIntent(ctx, s.timeOfDayMinutes, PendingIntent.FLAG_UPDATE_CURRENT, s.day, s.atMillis)
                if (pi != null) arm(am, s.atMillis, pi)
            }
        }

        /**
         * Máy vừa bật lại: nhắc bù các giờ đã lỡ trong lúc tắt máy, còn trong khung 2 giờ và chưa đánh dấu (đặc tả
         * schedule-reminders, bổ sung 17/12/2026). Gọi sau [rearmSnoozes]: giờ đang hoãn thì để lần nhắc lại lo.
         */
        fun remindMissed(ctx: Context) {
            val shown = notificationManager(ctx).activeNotifications.map { it.id }.toSet()
            val handled = loadHandled(ctx)
            for ((slot, day) in ReminderLogic.missedSlots(loadSlots(ctx), handled, loadSnoozes(ctx), System.currentTimeMillis())) {
                if (notificationIdForTime(slot.timeOfDayMinutes) in shown) continue
                showDoseNotification(ctx, slot, ReminderLogic.dueEntries(slot, day, handled), day, repeat = true)
            }
        }

        fun cancelAlarmAndNotification(ctx: Context, timeOfDayMinutes: Int) {
            val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(ctx, ReminderReceiver::class.java).apply {
                action = ReminderReceiver.ACTION_TRIGGER
            }
            val pi = PendingIntent.getBroadcast(
                ctx,
                timeOfDayMinutes,
                intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
            )
            if (pi != null) {
                am.cancel(pi)
                pi.cancel()
            }
            cancelNotice(ctx, timeOfDayMinutes)
            cancelSnooze(ctx, timeOfDayMinutes)
        }

        /**
         * Thông báo cho các lịch cần nhắc [due] của khung trong ngày [day] (số loại, tên, mã lịch chỉ gồm các lịch
         * này). Android 12+: "Đã uống" ghi ngay, bắt mở khóa máy trước; máy cũ hơn không có cờ đó nên mở app.
         */
        fun showDoseNotification(
            ctx: Context,
            slot: ReminderSlot,
            due: List<ReminderEntry>,
            day: String,
            repeat: Boolean = false,
        ) {
            ensureChannels(ctx)
            val tod = slot.timeOfDayMinutes
            val ids = due.map { it.scheduleId }
            val detailText = ReminderLogic.detailText(slot, due)
            val openApp = openAppIntent(ctx, tod, ids, day)

            val take = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                Notification.Action.Builder(
                    null,
                    ReminderLogic.takeActionLabel(due.size, logsDirectly = true),
                    logDoseIntent(ctx, tod, ids, day),
                ).setAuthenticationRequired(true)
            } else {
                Notification.Action.Builder(
                    null,
                    ReminderLogic.takeActionLabel(due.size, logsDirectly = false),
                    markTakenIntent(ctx, tod, ids, day),
                )
            }
            val now = System.currentTimeMillis()
            // Nhắc lại không hiện quá khung 2 giờ sau giờ lịch.
            val timeout = if (repeat) ReminderLogic.repeatTimeoutMillis(tod, day, now) else ReminderLogic.TIMEOUT_MILLIS
            val builder = slotNotification(ctx, tod)
                .setTimeoutAfter(timeout)
                .setContentIntent(openApp)
                .addAction(take.build())
            // Còn trong khung 2 giờ thì có nút "Nhắc sau 30 phút" (không cần mở khóa: nút không ghi gì).
            if (ReminderLogic.snoozeAtMillis(tod, day, now) != null) {
                builder.addAction(Notification.Action.Builder(null, ReminderLogic.TEXT_SNOOZE, snoozeIntent(ctx, tod, ids, day)).build())
            }
            builder.addAction(Notification.Action.Builder(null, ReminderLogic.TEXT_OPEN_APP, openApp).build())
            val body = ReminderLogic.formatNotificationBody(due.size, detailText)
            if (body != null) {
                builder.setContentText(body)
                // Mở rộng thì mỗi sản phẩm một dòng.
                val lines = ReminderLogic.detailText(slot, due, separator = "\n")
                if (!lines.isNullOrBlank()) builder.setStyle(Notification.BigTextStyle().bigText(lines))
            }
            val nm = notificationManager(ctx)
            // Gỡ trước để lần nhắc lại kêu và hiện nổi như lần đầu.
            if (repeat) cancelNotice(ctx, tod)
            val script = ReminderSpeech.script(tod, due)
            val speaks = script.isNotEmpty() && nm.areNotificationsEnabled() && ReminderSpeech.audibleNow(ctx)
            // Gạt thông báo thì dừng đọc.
            if (speaks) builder.setDeleteIntent(ReminderSpeechService.stopIntent(ctx, notificationIdForTime(tod)))
            nm.notify(notificationIdForTime(tod), builder.build())
            // Hiện thông báo trước rồi mới đọc: phần đọc hỏng thì lời nhắc vẫn còn nguyên.
            if (speaks) {
                ReminderSpeechService.start(ctx, notificationIdForTime(tod), builder.setOnlyAlertOnce(true), script)
            }
        }

        /**
         * Sau khi bấm "Nhắc sau 30 phút": thay thông báo của giờ nhắc bằng "Sẽ nhắc lại lúc {giờ}", không kêu, tự mất sau
         * vài giây; chạm thì mở "Lần uống hôm nay".
         */
        fun showSnoozedNotice(ctx: Context, tod: Int, ids: List<Int>, day: String, atMillis: Long) {
            ReminderSpeechService.stop(notificationIdForTime(tod))
            ensureChannels(ctx)
            val notif = slotNotification(ctx, tod)
                .setContentTitle(ReminderLogic.formatSnoozedTitle(atMillis))
                .setOnlyAlertOnce(true)
                .setGroup(SILENT_GROUP)
                .setGroupAlertBehavior(Notification.GROUP_ALERT_SUMMARY)
                .setTimeoutAfter(ReminderLogic.LOGGED_TIMEOUT_MILLIS)
                .setContentIntent(openAppIntent(ctx, tod, ids, day))
                .build()
            notificationManager(ctx).notify(notificationIdForTime(tod), notif)
        }

        /** Hiện có thông báo nhắc giờ [tod] đang mở trên thanh thông báo không. */
        fun hasActiveNotice(ctx: Context, tod: Int): Boolean =
            notificationManager(ctx).activeNotifications.any { it.id == notificationIdForTime(tod) }

        /** Ngay sau khi bấm "Đã uống": bỏ hai nút, không kêu lại; ở lại tới khi có kết quả. */
        fun showLoggingNotice(ctx: Context, tod: Int, ids: List<Int>, day: String) {
            ReminderSpeechService.stop(notificationIdForTime(tod))
            ensureChannels(ctx)
            val notif = slotNotification(ctx, tod)
                .setContentText(ReminderLogic.TEXT_LOGGING)
                .setOnlyAlertOnce(true)
                .setContentIntent(openAppIntent(ctx, tod, ids, day))
                .build()
            notificationManager(ctx).notify(notificationIdForTime(tod), notif)
        }

        /**
         * Đã ghi [count] lần uống: đóng thông báo của giờ nhắc ngay và hiện Toast "Đã đánh dấu đã uống" (Toast chữ vẫn hiện
         * được khi app đang ở nền). Gọi trên luồng chính.
         */
        fun showLoggedToast(ctx: Context, tod: Int, count: Int) {
            cancelNotice(ctx, tod)
            Toast.makeText(ctx.applicationContext, ReminderLogic.formatLoggedToast(count), Toast.LENGTH_SHORT).show()
        }

        /**
         * Chưa ghi được lần uống ([expiredBox]: vì có hộp đã hết hạn): thay thông báo của giờ nhắc, có chuông, không tự
         * mất; chạm thì mở app và bảng "Đến giờ uống" của đúng giờ, đúng ngày.
         */
        fun showNotLoggedNotice(ctx: Context, job: ReminderLogJob, expiredBox: Boolean) {
            ensureChannels(ctx)
            val tod = job.timeOfDayMinutes
            val nm = notificationManager(ctx)
            val channelMuted =
                nm.getNotificationChannel(NOTIF_CHANNEL_ID)?.importance == NotificationManager.IMPORTANCE_NONE
            if (ReminderLogic.shouldFallbackToToast(
                    nm.areNotificationsEnabled(),
                    channelMuted,
                    job.fromWidget,
                    hasActiveNotice(ctx, tod),
                )
            ) {
                // Widget (khi chưa bật thông báo cho giờ đó) hoặc khi thông báo/kênh đang tắt: chỉ hiện Toast.
                val message =
                    if (expiredBox) "Có hộp hết hạn. Mở app để chọn cách ghi." else "Chưa ghi được lần uống. Mở app để thử lại."
                Toast.makeText(ctx.applicationContext, message, Toast.LENGTH_LONG).show()
                return
            }
            val text = if (expiredBox) ReminderLogic.TEXT_EXPIRED_BOX else ReminderLogic.TEXT_LOG_FAILED
            val notif = slotNotification(ctx, tod)
                .setContentText(text)
                .setStyle(Notification.BigTextStyle().bigText(text))
                .setContentIntent(markTakenIntent(ctx, tod, job.scheduleIds, job.day))
                .build()
            // Gỡ trước để thông báo mới kêu và hiện nổi như thông báo nhắc.
            cancelNotice(ctx, tod)
            nm.notify(notificationIdForTime(tod), notif)
        }

        /** Đóng thông báo đang hiện của giờ nhắc; đang đọc to giờ đó thì dừng đọc trước (đang đọc thì không đóng được). */
        fun cancelNotice(ctx: Context, tod: Int) {
            ReminderSpeechService.stop(notificationIdForTime(tod), removeNotice = true)
            notificationManager(ctx).cancel(notificationIdForTime(tod))
        }

        private fun notificationManager(ctx: Context) =
            ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        /** Phần chung của mọi thông báo của một giờ nhắc. */
        private fun slotNotification(ctx: Context, tod: Int): Notification.Builder =
            Notification.Builder(ctx, NOTIF_CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_stat_wholewell)
                .setContentTitle(ReminderLogic.formatNotificationTitle(tod))
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setAutoCancel(true)

        private fun Intent.putSlotExtras(tod: Int, ids: List<Int>, day: String): Intent = apply {
            putExtra(EXTRA_TIME_OF_DAY, tod)
            putExtra(EXTRA_SCHEDULE_IDS, ids.toIntArray())
            putExtra(EXTRA_DAY, day)
        }

        private fun activityIntent(
            ctx: Context,
            kind: String,
            requestCode: Int,
            tod: Int,
            ids: List<Int>,
            day: String,
        ): PendingIntent {
            val intent = Intent(ctx, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(EXTRA_ACTION_KIND, kind)
            }.putSlotExtras(tod, ids, day)
            return PendingIntent.getActivity(
                ctx,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        /** Mở app ở "Lần uống hôm nay". */
        private fun openAppIntent(ctx: Context, tod: Int, ids: List<Int>, day: String): PendingIntent =
            activityIntent(ctx, "openTodayDoses", tod * 2 + 1, tod, ids, day)

        /** Mở app và bảng "Đến giờ uống". */
        private fun markTakenIntent(ctx: Context, tod: Int, ids: List<Int>, day: String): PendingIntent =
            activityIntent(ctx, "markTaken", tod * 2 + 2, tod, ids, day)

        /** "Nhắc sau 30 phút": không mở app. */
        private fun snoozeIntent(ctx: Context, tod: Int, ids: List<Int>, day: String): PendingIntent {
            val intent = Intent(ctx, ReminderReceiver::class.java).apply {
                action = ReminderReceiver.ACTION_SNOOZE
            }.putSlotExtras(tod, ids, day)
            return PendingIntent.getBroadcast(
                ctx,
                SNOOZE_ACTION_BASE + tod,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        private fun logDoseIntent(ctx: Context, tod: Int, ids: List<Int>, day: String): PendingIntent {
            val intent = Intent(ctx, ReminderReceiver::class.java).apply {
                action = ReminderReceiver.ACTION_LOG_DOSE
                addFlags(Intent.FLAG_RECEIVER_FOREGROUND)
            }.putSlotExtras(tod, ids, day)
            return PendingIntent.getBroadcast(
                ctx,
                tod,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        /** Widget (đặc tả home-widget): chạm thân mở app ([kind]: "openTodayDoses" hay "openSupplements"). */
        fun widgetOpenIntent(ctx: Context, kind: String, tod: Int, ids: List<Int>, day: String): PendingIntent =
            activityIntent(ctx, kind, NotificationIds.WIDGET_REQUEST, tod, ids, day)

        /** Widget: nút "Đã uống" ghi cả khung như nút trên thông báo, không mở app. */
        fun widgetLogIntent(ctx: Context, tod: Int, ids: List<Int>, day: String): PendingIntent =
            PendingIntent.getActivity(
                ctx,
                NotificationIds.WIDGET_REQUEST + 1,
                Intent(ctx, DoseWidgetActionActivity::class.java).apply {
                    // Android bỏ qua extras khi so PendingIntent. Nút cũ phải giữ đúng ngày và khung cũ.
                    data = android.net.Uri.Builder().scheme("wholewell-widget").authority("dose")
                        .appendPath(day).appendPath(tod.toString()).appendPath(ids.joinToString(",")).build()
                }.putSlotExtras(tod, ids, day),
                PendingIntent.FLAG_IMMUTABLE,
            )
    }

    private var pendingPermResult: CompletableDeferred<Boolean>? = null
    private var pendingAction: PbNotificationAction? = null
    private val main = CoroutineScope(Dispatchers.Main)

    fun handleLaunchIntent(intent: Intent?, deliverOverChannel: Boolean) {
        if (intent == null) return
        val kind = intent.getStringExtra(EXTRA_ACTION_KIND) ?: return
        val timeOfDay = if (intent.hasExtra(EXTRA_TIME_OF_DAY)) {
            intent.getIntExtra(EXTRA_TIME_OF_DAY, -1).takeIf { it >= 0 }
        } else {
            null
        }
        val ids = intent.getIntArrayExtra(EXTRA_SCHEDULE_IDS)?.toList() ?: emptyList()
        val day = intent.getStringExtra(EXTRA_DAY)
        intent.removeExtra(EXTRA_ACTION_KIND)

        if (timeOfDay != null && (kind == "markTaken" || kind == "openTodayDoses")) {
            cancelNotice(context, timeOfDay)
        }
        // Nút trên thông báo không tự đóng thông báo như khi chạm thân.
        if (kind == "openWaterSchedule") WaterReminderScheduler.cancelNotice(context)
        if (kind == "openWorkoutPlans") WorkoutReminderScheduler.cancelNotice(context)

        val payload = PbNotificationAction(
            kind = when (kind) {
                "markTaken" -> PbNotificationActionKind.MARK_TAKEN
                "openUlAlerts" -> PbNotificationActionKind.OPEN_UL_ALERTS
                "openSupplements" -> PbNotificationActionKind.OPEN_SUPPLEMENTS
                "openWaterSchedule" -> PbNotificationActionKind.OPEN_WATER_SCHEDULE
                "openStock" -> PbNotificationActionKind.OPEN_STOCK
                "openWorkoutPlans" -> PbNotificationActionKind.OPEN_WORKOUT_PLANS
                "openExpiring" -> PbNotificationActionKind.OPEN_EXPIRING
                else -> PbNotificationActionKind.OPEN_TODAY_DOSES
            },
            timeOfDayMinutes = timeOfDay?.toLong(),
            scheduleIds = ids.map { it.toLong() },
            day = day,
        )
        pendingAction = payload
        if (deliverOverChannel) {
            main.launch {
                try {
                    flutterApi.onNotificationAction(payload)
                } catch (_: Exception) {
                    // Dart chưa sẵn sàng: bỏ qua như kênh cũ (thao tác chỉ mở màn).
                }
            }
            pendingAction = null
        }
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != REQUEST_CODE_PERMISSION) return false
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        pendingPermResult?.complete(granted)
        pendingPermResult = null
        return true
    }

    override fun hasPermission(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            true
        }

    override suspend fun requestPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        val already = context.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        if (already) return true
        val act = activity ?: return false
        val deferred = CompletableDeferred<Boolean>()
        pendingPermResult = deferred
        act.requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), REQUEST_CODE_PERMISSION)
        return deferred.await()
    }

    override fun canScheduleExactAlarms(): Boolean {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return canScheduleExact(am)
    }

    override fun openExactAlarmSettings() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        openSettings(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, packageUri()))
    }

    override fun openNotificationSettings() {
        openSettings(
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
            },
        )
    }

    /** Mở một màn cài đặt của máy; máy không có màn đó thì mở trang thông tin app. */
    private fun openSettings(intent: Intent) {
        try {
            context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (_: Exception) {
            val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, packageUri())
            context.startActivity(fallback.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        }
    }

    private fun packageUri(): Uri = Uri.fromParts("package", context.packageName, null)

    override fun syncSchedules(slots: List<PbReminderSlot>) {
        val day = today()
        val newSlots = slots.map { m ->
            ReminderSlot(
                m.timeOfDayMinutes.toInt(),
                m.entries.map { e ->
                    ReminderEntry(
                        e.scheduleId.toInt(),
                        e.validFrom,
                        e.validTo?.takeIf { it.isNotEmpty() },
                        e.name?.trim()?.takeIf { it.isNotEmpty() },
                        e.weekdays.toInt(),
                        e.amountText,
                        e.speech.map { SpeechPart(it.lang, it.text) },
                    )
                },
            )
        }.filter { ReminderLogic.hasEntriesFrom(it, day) }
        val newTimes = newSlots.map { it.timeOfDayMinutes }.toSet()
        for (old in loadSlots(context)) {
            if (old.timeOfDayMinutes !in newTimes) {
                cancelAlarmAndNotification(context, old.timeOfDayMinutes)
            }
        }
        // Tắt nhắc giờ hay bỏ giờ: không còn lần nhắc lại nào của giờ đó.
        for (s in loadSnoozes(context)) {
            if (s.timeOfDayMinutes !in newTimes) cancelSnooze(context, s.timeOfDayMinutes)
        }
        saveSlots(context, newSlots)
        forgetRung(context, ReminderLogic.RUNG_DOSE, newTimes)
        for (slot in newSlots) {
            scheduleSingleAlarm(context, slot)
        }
        // Cập nhật app xóa báo thức của app: đặt lại các lần "Nhắc sau 30 phút" còn trong khung 2 giờ.
        rearmSnoozes(context)
    }

    override fun syncLowStock(enabled: Boolean, entries: List<PbLowStockEntry>, lowProductIds: List<Long>) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val fired = if (enabled) {
            ReminderLogic.pruneFired(
                ReminderLogic.decodeIds(prefs.getString(KEY_LOW_FIRED, null)),
                lowProductIds.map { it.toInt() }.toSet(),
            )
        } else {
            emptySet()
        }
        prefs.edit()
            .putBoolean(KEY_LOW_ON, enabled)
            .putString(KEY_LOW_ENTRIES, ReminderLogic.encodeLowStock(if (enabled) entries.map { LowStockEntry(it.productId.toInt(), it.day, it.text) } else emptyList()))
            .putString(KEY_LOW_FIRED, ReminderLogic.encodeIds(fired))
            .apply()
        if (!enabled) notificationManager(context).cancel(NotificationIds.LOW_STOCK)
        armLowStock(context)
    }

    override fun syncExpiry(enabled: Boolean, entries: List<PbExpiryEntry>, dueBoxIds: List<Long>) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        // Hộp không còn tới ngày nhắc (đổi hạn dùng sang tháng sau, dùng hết, xóa) thì quên, để hạn mới nhắc được lại.
        val fired = if (enabled) {
            ReminderLogic.pruneFired(
                ReminderLogic.decodeIds(prefs.getString(KEY_EXPIRY_FIRED, null)),
                dueBoxIds.map { it.toInt() }.toSet(),
            )
        } else {
            emptySet()
        }
        prefs.edit()
            .putBoolean(KEY_EXPIRY_ON, enabled)
            .putString(KEY_EXPIRY_ENTRIES, ReminderLogic.encodeLowStock(if (enabled) entries.map { LowStockEntry(it.boxId.toInt(), it.day, it.text) } else emptyList()))
            .putString(KEY_EXPIRY_FIRED, ReminderLogic.encodeIds(fired))
            .apply()
        if (!enabled) notificationManager(context).cancel(NotificationIds.EXPIRY)
        armExpiry(context)
    }

    override fun syncWater(enabled: Boolean, slots: List<PbWaterSlot>, day: String, handledSlotIds: List<Long>) {
        WaterReminderScheduler.sync(
            context,
            enabled,
            slots.map { WaterSlotEntry(it.slotId.toInt(), it.timeOfDayMinutes.toInt(), it.amountText, it.startsOn) },
            day,
            handledSlotIds.map { it.toInt() }.toSet(),
        )
    }

    override fun syncWorkouts(enabled: Boolean, plans: List<PbWorkoutPlan>, day: String, handledPlanIds: List<Long>) {
        WorkoutReminderScheduler.sync(
            context,
            enabled,
            plans.map {
                WorkoutPlanEntry(
                    it.planId.toInt(),
                    it.timeOfDayMinutes.toInt(),
                    it.validFrom,
                    it.validTo,
                    it.weekdays.toInt(),
                    it.text,
                )
            },
            day,
            handledPlanIds.map { it.toInt() }.toSet(),
        )
    }

    override fun markHandled(day: String, scheduleIds: List<Long>) {
        val handled = HandledDay(day, scheduleIds.map { it.toInt() }.toSet())
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit()
            .putString(KEY_HANDLED, ReminderLogic.encodeHandled(handled))
            .apply()
        // Ghi từ nút "Đã uống" (cả khi app đã đóng) cũng đi qua đây: widget chuyển sang khung kế tiếp.
        DoseWidgetProvider.markHandled(context, handled)
    }

    override fun cancelWindow(timeOfDayMinutes: Long) {
        cancelNotice(context, timeOfDayMinutes.toInt())
        // Giờ đã xử lý hết (uống hoặc bỏ qua): không nhắc lại nữa.
        cancelSnooze(context, timeOfDayMinutes.toInt())
    }

    override fun showUlAlertNotice(doseLogged: Boolean) {
        ensureChannels(context)
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_ACTION_KIND, "openUlAlerts")
        }
        val pi = PendingIntent.getActivity(
            context,
            NotificationIds.UL_ALERT,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notif = Notification.Builder(context, NOTIF_ALERT_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_wholewell)
            .setContentTitle(ReminderLogic.TEXT_UL_NOTICE)
            .apply { if (doseLogged) setContentText(ReminderLogic.TEXT_DOSE_LOGGED) }
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(pi)
            .build()
        notificationManager(context).notify(NotificationIds.UL_ALERT, notif)
    }

    override fun takePendingAction(): PbNotificationAction? {
        val action = pendingAction
        pendingAction = null
        return action
    }

    override fun takeLogRequest(): PbReminderLogRequest? = ReminderLogRunner.take()?.let { job ->
        PbReminderLogRequest(
            id = job.id,
            day = job.day,
            timeOfDayMinutes = job.timeOfDayMinutes.toLong(),
            scheduleIds = job.scheduleIds.map { it.toLong() },
            tappedAtMillis = job.tappedAtMillis,
            deadlineMillis = job.deadlineMillis,
            waterSlotId = job.water?.slotId?.toLong(),
        )
    }

    override fun completeLogRequest(requestId: Long, result: PbReminderLogResult, confirmCount: Long) =
        ReminderLogRunner.complete(context, requestId, result, confirmCount.toInt())

    override suspend fun waitForBackgroundLog() = ReminderLogRunner.waitForBackground()

    override fun finishBackgroundLog(): Boolean = background && ReminderLogRunner.finishBackground()
}
