package vn.wholewell.app

import android.content.Context

class HomeWidgetHost(private val context: Context) : HomeWidgetHostApi {
    override fun updateDoseWidget(
        slotsJson: String,
        day: String,
        hasSchedule: Boolean,
        handledScheduleIds: List<Long>,
        detailsJson: String,
    ) {
        DoseWidgetProvider.update(
            context,
            slotsJson,
            hasSchedule,
            HandledDay(day, handledScheduleIds.map { it.toInt() }.toSet()),
            detailsJson,
        )
    }

    override fun clearDoseWidget() = DoseWidgetProvider.clear(context)

    override fun hasDoseWidget(): Boolean = DoseWidgetProvider.widgetCount(context) > 0
}
