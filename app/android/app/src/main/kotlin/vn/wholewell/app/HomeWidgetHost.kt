package vn.wholewell.app

import android.content.Context

class HomeWidgetHost(private val context: Context) : HomeWidgetHostApi {
    override fun updateDoseWidget(slotsJson: String, day: String, hasSchedule: Boolean, handledScheduleIds: List<Long>) {
        DoseWidgetProvider.update(context, slotsJson, hasSchedule, HandledDay(day, handledScheduleIds.map { it.toInt() }.toSet()))
    }

    override fun clearDoseWidget() = DoseWidgetProvider.clear(context)
}
