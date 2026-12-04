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
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

class ReminderScheduler(
    private val context: Context,
    private val activity: Activity?,
    private val flutterApi: ReminderFlutterApi,
) : ReminderHostApi {

    companion object {
        const val NOTIF_CHANNEL_ID = "wholewell_dose_reminders"
        const val NOTIF_ALERT_CHANNEL_ID = "wholewell_ul_alerts"
        const val PREFS_NAME = "wholewell_reminders_meta"
        /** Dạng cũ (chưa có ngày hiệu lực); chỉ đọc khi chưa có [KEY_SLOTS_V2]. */
        const val KEY_SLOTS = "slots_json"
        const val KEY_SLOTS_V2 = "slots_v2"
        const val KEY_HANDLED = "handled_day"
        const val REQUEST_CODE_PERMISSION = 4201
        const val UL_ALERT_NOTIF_ID = 9001

        const val EXTRA_ACTION_KIND = "wholewell_action_kind"
        const val EXTRA_TIME_OF_DAY = "wholewell_time_of_day"
        const val EXTRA_SCHEDULE_IDS = "wholewell_schedule_ids"

        fun notificationIdForTime(minutesOfDay: Int): Int = 1000 + (minutesOfDay and 0x7FFF)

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

        fun scheduleSingleAlarm(ctx: Context, slot: ReminderSlot, minDelayFromNow: Boolean = false) {
            val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val now = System.currentTimeMillis() + if (minDelayFromNow) 61_000L else 0L
            val triggerAt = ReminderLogic.nextTriggerAtMillis(slot.timeOfDayMinutes, now)
            val intent = Intent(ctx, ReminderReceiver::class.java).apply {
                action = ReminderReceiver.ACTION_TRIGGER
                putExtra(EXTRA_TIME_OF_DAY, slot.timeOfDayMinutes)
            }
            val pi = PendingIntent.getBroadcast(
                ctx,
                slot.timeOfDayMinutes,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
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
            val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(notificationIdForTime(timeOfDayMinutes))
        }

        /** Thông báo cho các lịch cần nhắc [due] của khung (số loại, tên, mã lịch chỉ gồm các lịch này). */
        fun showDoseNotification(ctx: Context, slot: ReminderSlot, due: List<ReminderEntry>) {
            ensureChannels(ctx)
            val idsArray = due.map { it.scheduleId }.toIntArray()
            val detailText = ReminderLogic.detailText(slot, due)

            val openAppIntent = Intent(ctx, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(EXTRA_ACTION_KIND, "openTodayDoses")
                putExtra(EXTRA_TIME_OF_DAY, slot.timeOfDayMinutes)
                putExtra(EXTRA_SCHEDULE_IDS, idsArray)
            }
            val openAppPi = PendingIntent.getActivity(
                ctx,
                slot.timeOfDayMinutes * 2 + 1,
                openAppIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val markTakenIntent = Intent(ctx, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(EXTRA_ACTION_KIND, "markTaken")
                putExtra(EXTRA_TIME_OF_DAY, slot.timeOfDayMinutes)
                putExtra(EXTRA_SCHEDULE_IDS, idsArray)
            }
            val markTakenPi = PendingIntent.getActivity(
                ctx,
                slot.timeOfDayMinutes * 2 + 2,
                markTakenIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val body = ReminderLogic.formatNotificationBody(due.size, detailText)
            val builder = Notification.Builder(ctx, NOTIF_CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_stat_wholewell)
                .setContentTitle(ReminderLogic.formatNotificationTitle(slot.timeOfDayMinutes))
                .setContentText(body)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setAutoCancel(true)
                .setTimeoutAfter(ReminderLogic.TIMEOUT_MILLIS)
                .setContentIntent(openAppPi)
                .addAction(
                    Notification.Action.Builder(null, "Đã uống", markTakenPi).build(),
                )
                .addAction(
                    Notification.Action.Builder(null, "Mở app", openAppPi).build(),
                )
            if (!detailText.isNullOrBlank()) {
                builder.setStyle(Notification.BigTextStyle().bigText(body))
            }
            val notif = builder.build()

            val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(notificationIdForTime(slot.timeOfDayMinutes), notif)
        }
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
        intent.removeExtra(EXTRA_ACTION_KIND)

        if (timeOfDay != null && (kind == "markTaken" || kind == "openTodayDoses")) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(notificationIdForTime(timeOfDay))
        }

        val payload = PbNotificationAction(
            kind = when (kind) {
                "markTaken" -> PbNotificationActionKind.MARK_TAKEN
                "openUlAlerts" -> PbNotificationActionKind.OPEN_UL_ALERTS
                else -> PbNotificationActionKind.OPEN_TODAY_DOSES
            },
            timeOfDayMinutes = timeOfDay?.toLong(),
            scheduleIds = ids.map { it.toLong() },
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
        saveSlots(context, newSlots)
        for (slot in newSlots) {
            scheduleSingleAlarm(context, slot)
        }
    }

    override fun markHandled(day: String, scheduleIds: List<Long>) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit()
            .putString(KEY_HANDLED, ReminderLogic.encodeHandled(HandledDay(day, scheduleIds.map { it.toInt() }.toSet())))
            .apply()
    }

    override fun cancelWindow(timeOfDayMinutes: Long) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(notificationIdForTime(timeOfDayMinutes.toInt()))
    }

    override fun showUlAlertNotice() {
        ensureChannels(context)
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_ACTION_KIND, "openUlAlerts")
        }
        val pi = PendingIntent.getActivity(
            context,
            UL_ALERT_NOTIF_ID,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notif = Notification.Builder(context, NOTIF_ALERT_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_wholewell)
            .setContentTitle("WholeWell")
            .setContentText("Có thông tin mới cần xem trong WholeWell")
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(pi)
            .build()
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(UL_ALERT_NOTIF_ID, notif)
    }

    override fun takePendingAction(): PbNotificationAction? {
        val action = pendingAction
        pendingAction = null
        return action
    }
}
