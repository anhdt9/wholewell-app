package vn.wholewell.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar

class DoseWidgetProvider : AppWidgetProvider() {
    companion object {
        private const val REFRESH = "vn.wholewell.app.ACTION_DOSE_WIDGET_REFRESH"
        private fun prefs(ctx: Context) = ctx.getSharedPreferences("wholewell_dose_widget", Context.MODE_PRIVATE)

        fun update(ctx: Context, slots: String, hasSchedule: Boolean, handled: HandledDay) {
            prefs(ctx).edit().putString("slots", slots).putBoolean("has_schedule", hasSchedule)
                .putString("day", handled.day).putString("handled", ReminderLogic.encodeHandled(handled)).apply()
            refresh(ctx)
        }

        fun markHandled(ctx: Context, handled: HandledDay) {
            val store = prefs(ctx)
            if (store.getString("day", null) != handled.day) return
            val encoded = ReminderLogic.encodeHandled(handled)
            if (store.getString("handled", null) == encoded) return
            store.edit().putString("handled", encoded).apply()
            refresh(ctx)
        }

        fun clear(ctx: Context) {
            prefs(ctx).edit().clear().apply()
            refresh(ctx)
        }

        private fun current(ctx: Context, day: String, minutes: Int): DoseWidgetState {
            val store = prefs(ctx)
            val rawSlots = store.getString("slots", null).takeIf { !it.isNullOrBlank() } ?: "{}"
            val slots = runCatching {
                val json = JSONObject(rawSlots)
                json.keys().asSequence().associate { key ->
                    val groups = json.getJSONArray(key)
                    key.toInt() to List(groups.length()) { group ->
                        val ids = groups.getJSONArray(group)
                        List(ids.length()) { ids.getInt(it) }
                    }
                }
            }.getOrElse { emptyMap() }
            val handled = ReminderLogic.decodeHandled(store.getString("handled", null))?.scheduleIds.orEmpty()
            return DoseWidgetLogic.state(slots, store.getBoolean("has_schedule", false), store.getString("day", null), handled, day, minutes)
        }

        fun isCurrent(ctx: Context, intent: Intent): Boolean {
            val day = ReminderScheduler.today()
            if (day != intent.getStringExtra(ReminderScheduler.EXTRA_DAY)) return false
            val time = intent.getIntExtra(ReminderScheduler.EXTRA_TIME_OF_DAY, -1)
            val ids = intent.getIntArrayExtra(ReminderScheduler.EXTRA_SCHEDULE_IDS)?.toList() ?: return false
            return DoseWidgetLogic.matches(current(ctx, day, time), time, ids)
        }

        fun refresh(ctx: Context) {
            val manager = AppWidgetManager.getInstance(ctx)
            val ids = manager.getAppWidgetIds(ComponentName(ctx, DoseWidgetProvider::class.java))
            if (ids.isEmpty()) return
            val cal = Calendar.getInstance()
            val now = cal.timeInMillis
            val day = ReminderLogic.dayKey(now)
            val state = current(ctx, day, cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE))
            val views = RemoteViews(ctx.packageName, R.layout.widget_dose)
            val title = when (state) {
                is DoseWidgetState.Next -> if (state.overdue) "Chưa đánh dấu" else "Lần uống tiếp theo"
                DoseWidgetState.NoSchedule -> "Chưa có lịch"
                else -> "Lần uống hôm nay"
            }
            val detail = when (state) {
                is DoseWidgetState.Next -> "${ReminderLogic.formatHhMm(state.minutes)} · ${state.count} sản phẩm"
                DoseWidgetState.DoneToday -> "Đã xong hôm nay"
                DoseWidgetState.NothingToday -> "Hôm nay không có lần uống"
                DoseWidgetState.NoSchedule -> "Chạm để đặt lịch uống"
                DoseWidgetState.Stale -> "Mở app để xem lịch hôm nay"
            }
            views.setTextViewText(R.id.widget_title, title)
            views.setTextViewText(R.id.widget_detail, detail)
            views.setContentDescription(R.id.widget_content, "$title, $detail")
            val kind = if (state == DoseWidgetState.NoSchedule) "openSupplements" else "openTodayDoses"
            views.setOnClickPendingIntent(R.id.widget_content, ReminderScheduler.widgetOpenIntent(ctx, kind, -1, emptyList(), day))
            views.setViewVisibility(R.id.widget_button, if (state is DoseWidgetState.Next) View.VISIBLE else View.GONE)
            if (state is DoseWidgetState.Next) {
                views.setTextViewText(R.id.widget_button, DoseWidgetLogic.actionButtonText(state.count))
                views.setContentDescription(R.id.widget_button, DoseWidgetLogic.actionButtonDescription(state.minutes, state.count))
                views.setOnClickPendingIntent(R.id.widget_button, ReminderScheduler.widgetLogIntent(ctx, state.minutes, state.ids, day))
            }
            manager.updateAppWidget(ids, views)
            val alarm = ctx.getSystemService(AlarmManager::class.java)
            val refresh = refreshIntent(ctx)
            val next = DoseWidgetLogic.nextRefreshMillis(state, now)
            if (next == null) alarm.cancel(refresh) else alarm.set(AlarmManager.RTC, next, refresh)
        }

        private fun refreshIntent(ctx: Context): PendingIntent = PendingIntent.getBroadcast(
            ctx, NotificationIds.WIDGET_REQUEST + 2, Intent(ctx, DoseWidgetProvider::class.java).setAction(REFRESH),
            PendingIntent.FLAG_IMMUTABLE,
        )
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) = refresh(context)

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == REFRESH) refresh(context)
    }

    override fun onDisabled(context: Context) = context.getSystemService(AlarmManager::class.java).cancel(refreshIntent(context))
}
