package vn.wholewell.app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent

/**
 * Nhắc tập (đặc tả planner, đợt 4): **một** chuông cho giờ kế tiếp, **một** thông báo trên kênh riêng "Nhắc tập" (giờ
 * sau thay giờ trước). Thông báo "Đến giờ tập · {giờ}" / "{n} hoạt động · {phút} phút", không tên lịch hay hoạt động,
 * không nút ghi; chạm mở Lịch tập. Lịch đã đánh dấu hay bỏ qua trước giờ thì không nhắc.
 */
object WorkoutReminderScheduler {
    const val CHANNEL_ID = "wholewell_workout"
    const val NOTIF_ID = NotificationIds.WORKOUT

    const val ACTION_TRIGGER = "vn.wholewell.app.ACTION_WORKOUT_TRIGGER"

    private const val EXTRA_MINUTES = "wholewell_workout_minutes"

    private const val KEY_ON = "workout_on"
    private const val KEY_PLANS = "workout_plans"
    private const val KEY_HANDLED = "workout_handled"

    /** Giờ của thông báo đang hiện: "ngày|phút". */
    private const val KEY_SHOWN = "workout_shown"

    /** Mã yêu cầu riêng, tách khỏi nhắc uống bổ sung, "sắp hết" và nhắc uống nước. */
    private const val REQUEST_BASE = NotificationIds.WORKOUT_REQUEST

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(ReminderScheduler.PREFS_NAME, Context.MODE_PRIVATE)

    private fun alarmManager(ctx: Context) = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun notifications(ctx: Context) =
        ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun loadPlans(ctx: Context) = WorkoutReminderLogic.decode(prefs(ctx).getString(KEY_PLANS, null))

    private fun loadHandled(ctx: Context) = ReminderLogic.decodeHandled(prefs(ctx).getString(KEY_HANDLED, null))

    /** Thay toàn bộ các lịch và dấu của [day]; thông báo đang hiện mà không còn cần nhắc thì đóng; đặt lại chuông. */
    fun sync(ctx: Context, enabled: Boolean, plans: List<WorkoutPlanEntry>, day: String, handledPlanIds: Set<Int>) {
        if (!enabled || plans.isEmpty()) {
            prefs(ctx).edit().putBoolean(KEY_ON, false).remove(KEY_PLANS).remove(KEY_HANDLED).apply()
            ReminderScheduler.forgetRung(ctx, ReminderLogic.RUNG_WORKOUT, emptySet())
            cancelAlarm(ctx)
            cancelNotice(ctx)
            return
        }
        val handled = HandledDay(day, handledPlanIds)
        prefs(ctx).edit()
            .putBoolean(KEY_ON, true)
            .putString(KEY_PLANS, WorkoutReminderLogic.encode(plans))
            .putString(KEY_HANDLED, ReminderLogic.encodeHandled(handled))
            .apply()
        ReminderScheduler.forgetRung(ctx, ReminderLogic.RUNG_WORKOUT, plans.map { it.timeOfDayMinutes }.toSet())
        shown(ctx)?.let { (shownDay, minutes) ->
            if (WorkoutReminderLogic.due(plans, shownDay, minutes, handled).isEmpty()) cancelNotice(ctx)
        }
        arm(ctx)
    }

    /** Đặt chuông cho giờ kế tiếp; không còn lịch nào thì hủy chuông. */
    fun arm(ctx: Context) {
        val next = if (prefs(ctx).getBoolean(KEY_ON, false)) {
            WorkoutReminderLogic.nextAlarm(loadPlans(ctx), loadHandled(ctx), System.currentTimeMillis())
        } else {
            null
        }
        if (next == null) {
            cancelAlarm(ctx)
            return
        }
        val intent = Intent(ctx, ReminderReceiver::class.java).apply {
            action = ACTION_TRIGGER
            putExtra(EXTRA_MINUTES, next.plans.first().timeOfDayMinutes)
            putExtra(ReminderScheduler.EXTRA_DAY, next.day)
            putExtra(ReminderScheduler.EXTRA_TRIGGER_AT, next.triggerAt)
        }
        val pi = PendingIntent.getBroadcast(
            ctx,
            REQUEST_BASE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        ReminderScheduler.arm(alarmManager(ctx), next.triggerAt, pi)
    }

    fun onTrigger(ctx: Context, intent: Intent) {
        val minutes = intent.getIntExtra(EXTRA_MINUTES, -1)
        val day = intent.getStringExtra(ReminderScheduler.EXTRA_DAY)
        if (minutes >= 0 && day != null && prefs(ctx).getBoolean(KEY_ON, false)) {
            val plans = loadPlans(ctx)
            val handled = loadHandled(ctx)
            if (WorkoutReminderLogic.shouldShow(plans, day, minutes, handled, System.currentTimeMillis()) &&
                // Đã kêu cho lần này (đổi múi giờ hay chỉnh giờ máy lùi lại) thì không kêu lần hai.
                ReminderScheduler.firstRing(ctx, ReminderLogic.RUNG_WORKOUT, minutes, day)
            ) {
                show(ctx, WorkoutReminderLogic.due(plans, day, minutes, handled), day, minutes)
            }
        }
        arm(ctx)
    }

    fun cancelNotice(ctx: Context) {
        notifications(ctx).cancel(NOTIF_ID)
        prefs(ctx).edit().remove(KEY_SHOWN).apply()
    }

    // ---------------------------------------------------------------- phần trong

    private fun show(ctx: Context, plans: List<WorkoutPlanEntry>, day: String, minutes: Int) {
        ensureChannel(ctx)
        val notif = Notification.Builder(ctx, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_wholewell)
            .setContentTitle(WorkoutReminderLogic.title(minutes))
            .setContentText(WorkoutReminderLogic.body(plans))
            // Giờ, số hoạt động và số phút không nêu tên hoạt động hay sức khỏe: màn hình khóa hiện đủ.
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setTimeoutAfter(ReminderLogic.TIMEOUT_MILLIS)
            .setContentIntent(openIntent(ctx))
            .build()
        notifications(ctx).notify(NOTIF_ID, notif)
        prefs(ctx).edit().putString(KEY_SHOWN, "$day|$minutes").apply()
    }

    private fun ensureChannel(ctx: Context) {
        val nm = notifications(ctx)
        if (nm.getNotificationChannel(CHANNEL_ID) != null) return
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL_ID, "Nhắc tập", NotificationManager.IMPORTANCE_HIGH).apply {
                description = "Thông báo khi tới giờ tập theo lịch tập"
            },
        )
    }

    /** Giờ của thông báo hiện gần nhất: ngày, phút (người dùng có thể đã vuốt bỏ). */
    private fun shown(ctx: Context): Pair<String, Int>? {
        val parts = prefs(ctx).getString(KEY_SHOWN, null)?.split('|') ?: return null
        if (parts.size != 2) return null
        return parts[0] to (parts[1].toIntOrNull() ?: return null)
    }

    /** Mở app ở màn Lịch tập. */
    private fun openIntent(ctx: Context): PendingIntent =
        PendingIntent.getActivity(
            ctx,
            REQUEST_BASE + 1,
            Intent(ctx, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(ReminderScheduler.EXTRA_ACTION_KIND, "openWorkoutPlans")
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    private fun cancelAlarm(ctx: Context) {
        val intent = Intent(ctx, ReminderReceiver::class.java).apply { action = ACTION_TRIGGER }
        PendingIntent.getBroadcast(
            ctx,
            REQUEST_BASE,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        )?.let {
            alarmManager(ctx).cancel(it)
            it.cancel()
        }
    }
}
