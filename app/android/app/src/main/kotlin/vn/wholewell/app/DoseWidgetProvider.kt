package vn.wholewell.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar

class DoseWidgetProvider : AppWidgetProvider() {
    companion object {
        private const val REFRESH = "vn.wholewell.app.ACTION_DOSE_WIDGET_REFRESH"
        private fun prefs(ctx: Context) = ctx.getSharedPreferences("wholewell_dose_widget", Context.MODE_PRIVATE)

        fun update(ctx: Context, slots: String, hasSchedule: Boolean, handled: HandledDay, details: String = "{}") {
            // Phần giờ luôn lưu để widget mới đặt hiện ngay giờ và nút ghi; chi tiết chỉ khi có widget (đặc tả
            // kiem-toan-s24-muc-2-9-10, mục 10). App cũng không gửi chi tiết khi chưa có widget.
            val kept = DoseWidgetLogic.storedDetails(details, widgetCount(ctx))
            val editor = prefs(ctx).edit()
                .putString("slots", slots)
                .putBoolean("has_schedule", hasSchedule)
                .putString("day", handled.day)
                .putString("handled", ReminderLogic.encodeHandled(handled))
            if (kept == null) editor.remove("details") else editor.putString("details", kept)
            editor.apply()
            refresh(ctx)
        }

        fun widgetCount(ctx: Context): Int =
            AppWidgetManager.getInstance(ctx).getAppWidgetIds(ComponentName(ctx, DoseWidgetProvider::class.java)).size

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
            val rawDetails = store.getString("details", null).takeIf { !it.isNullOrBlank() } ?: "{}"
            val details = runCatching {
                val json = JSONObject(rawDetails)
                json.keys().asSequence().mapNotNull { key ->
                    val id = key.toIntOrNull() ?: return@mapNotNull null
                    val obj = json.optJSONObject(key) ?: return@mapNotNull null
                    val name = obj.optString("name", "")
                    val title = obj.optString("title", "")
                    val partsArr = obj.optJSONArray("parts")
                    val parts = if (partsArr == null) {
                        emptyList()
                    } else {
                        List(partsArr.length()) { partsArr.optString(it, "") }.filter { it.isNotBlank() }
                    }
                    id to DoseItemDetail(name = name, title = title, parts = parts)
                }.toMap()
            }.getOrElse { emptyMap() }
            val handled = ReminderLogic.decodeHandled(store.getString("handled", null))?.scheduleIds.orEmpty()
            return DoseWidgetLogic.state(
                slots,
                store.getBoolean("has_schedule", false),
                store.getString("day", null),
                handled,
                day,
                minutes,
                details,
            )
        }

        fun tapAction(ctx: Context, intent: Intent): WidgetActionMode {
            val cal = Calendar.getInstance()
            val day = ReminderLogic.dayKey(cal.timeInMillis)
            if (day != intent.getStringExtra(ReminderScheduler.EXTRA_DAY)) return WidgetActionMode.NONE
            val time = intent.getIntExtra(ReminderScheduler.EXTRA_TIME_OF_DAY, -1)
            val ids = intent.getIntArrayExtra(ReminderScheduler.EXTRA_SCHEDULE_IDS)?.toList() ?: return WidgetActionMode.NONE
            val nowMinutes = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
            val state = current(ctx, day, nowMinutes)
            if (!DoseWidgetLogic.matches(state, time, ids)) return WidgetActionMode.NONE
            return DoseWidgetLogic.present(state).actionMode
        }

        fun isCurrent(ctx: Context, intent: Intent): Boolean = tapAction(ctx, intent) != WidgetActionMode.NONE

        fun canDirectLog(ctx: Context, intent: Intent): Boolean = tapAction(ctx, intent) == WidgetActionMode.DIRECT_LOG

        fun refresh(ctx: Context) {
            val manager = AppWidgetManager.getInstance(ctx)
            val ids = manager.getAppWidgetIds(ComponentName(ctx, DoseWidgetProvider::class.java))
            if (ids.isEmpty()) return
            val cal = Calendar.getInstance()
            val now = cal.timeInMillis
            val day = ReminderLogic.dayKey(now)
            val state = current(ctx, day, cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE))
            val views = RemoteViews(ctx.packageName, R.layout.widget_dose)
            val display = DoseWidgetLogic.present(state)
            val (chipBg, chipColor, statusColor) = when (display.tone) {
                WidgetTone.SERIES2 -> Triple(R.drawable.widget_chip_series2, R.color.ww_widget_series2_text, R.color.ww_widget_text_secondary)
                WidgetTone.WARNING -> Triple(R.drawable.widget_chip_warning, R.color.ww_widget_warning_text, R.color.ww_widget_warning_text)
                WidgetTone.BRAND -> Triple(R.drawable.widget_chip_brand, R.color.ww_widget_brand, R.color.ww_widget_text_secondary)
                WidgetTone.NEUTRAL -> Triple(R.drawable.widget_chip_neutral, R.color.ww_widget_text_secondary, R.color.ww_widget_text_secondary)
            }
            views.setTextViewText(R.id.widget_chip, display.chipText)
            views.setInt(R.id.widget_chip, "setBackgroundResource", chipBg)
            setRemoteTextColor(ctx, views, R.id.widget_chip, chipColor)
            views.setTextViewText(R.id.widget_status, display.statusText)
            setRemoteTextColor(ctx, views, R.id.widget_status, statusColor)
            views.setTextViewText(R.id.widget_title, display.titleText)
            if (!display.detailText.isNullOrEmpty()) {
                views.setViewVisibility(R.id.widget_detail, View.VISIBLE)
                views.setTextViewText(R.id.widget_detail, display.detailText)
            } else {
                views.setViewVisibility(R.id.widget_detail, View.GONE)
            }
            views.setContentDescription(R.id.widget_content, DoseWidgetLogic.contentDescription(display))
            val kind = if (state == DoseWidgetState.NoSchedule) "openSupplements" else "openTodayDoses"
            views.setOnClickPendingIntent(R.id.widget_content, ReminderScheduler.widgetOpenIntent(ctx, kind, -1, emptyList(), day))
            views.setViewVisibility(
                R.id.widget_button,
                if (display.actionMode != WidgetActionMode.NONE) View.VISIBLE else View.GONE,
            )
            if (state is DoseWidgetState.Next && display.actionMode != WidgetActionMode.NONE) {
                val (btnBg, btnTextColor) = when (display.buttonStyle) {
                    WidgetButtonStyle.EARLY -> R.drawable.widget_button_early to R.color.ww_widget_brand
                    WidgetButtonStyle.WARNING -> R.drawable.widget_button_warning to R.color.ww_widget_warning_text
                    else -> R.drawable.widget_button to R.color.ww_widget_on_brand
                }
                views.setInt(R.id.widget_button, "setBackgroundResource", btnBg)
                setRemoteTextColor(ctx, views, R.id.widget_button, btnTextColor)
                views.setTextViewText(R.id.widget_button, display.buttonText)
                views.setContentDescription(R.id.widget_button, display.buttonDescription)
                val btnIntent = if (display.actionMode == WidgetActionMode.OPEN_CONFIRM) {
                    ReminderScheduler.widgetMarkTakenIntent(ctx, state.minutes, state.ids, day)
                } else {
                    ReminderScheduler.widgetLogIntent(ctx, state.minutes, state.ids, day)
                }
                views.setOnClickPendingIntent(R.id.widget_button, btnIntent)
            }
            manager.updateAppWidget(ids, views)
            val alarm = ctx.getSystemService(AlarmManager::class.java)
            val refresh = refreshIntent(ctx)
            val next = DoseWidgetLogic.nextRefreshMillis(state, now)
            if (next == null) alarm.cancel(refresh) else alarm.set(AlarmManager.RTC, next, refresh)
        }

        private fun setRemoteTextColor(ctx: Context, views: RemoteViews, viewId: Int, colorRes: Int) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                views.setColorStateList(viewId, "setTextColor", colorRes)
            } else {
                views.setTextColor(viewId, ctx.getColor(colorRes))
            }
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

    override fun onDisabled(context: Context) {
        context.getSystemService(AlarmManager::class.java).cancel(refreshIntent(context))
        // Gỡ widget cuối: xóa tên sản phẩm, lượng uống, thành phần; giữ phần giờ (đặc tả kiem-toan-s24-muc-2-9-10, mục 10).
        prefs(context).edit().remove("details").apply()
    }
}
