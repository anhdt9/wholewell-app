/// Chữ dự kiến ngày hết hộp theo lịch (docs/design/planner.md, bảng "Dòng ngày hết").
library;

import 'package:journal_db/models.dart';

import '../../l10n/app_localizations.dart';
import '../core/date_time_format.dart';
import '../labels.dart';

/// Một dòng ở tab Bổ sung.
String forecastShort(AppLocalizations l10n, StockForecast f, DateTime now) => switch (f.kind) {
  StockForecastKind.shortToday => l10n.forecastShortToday,
  StockForecastKind.until => f.daysAhead == 0 ? l10n.forecastToday : l10n.forecastUntil(fmtDayMonth(f.lastDay!, now)),
  StockForecastKind.wholeSchedule => l10n.forecastWholeSchedule,
  StockForecastKind.beyondHorizon => l10n.forecastBeyond,
};

/// Các dòng ở Chi tiết sản phẩm: đủ tới đâu, phần sẽ quá hạn trước khi dùng tới.
/// Không ghi số lẻ còn lại của ngày đầu tiên không đủ trọn lịch (chủ dự án bỏ 20/12/2026).
List<String> forecastLines(AppLocalizations l10n, StockForecast f, CountUnit countUnit, DateTime now) {
  final unit = l10n.countUnit(countUnit);
  final lines = <String>[
    switch (f.kind) {
      StockForecastKind.shortToday => l10n.forecastShortTodayDetail,
      StockForecastKind.until =>
        f.daysAhead == 0 ? l10n.forecastTodayDetail : l10n.forecastUntilDetail(fmtDayMonth(f.lastDay!, now)),
      StockForecastKind.wholeSchedule => l10n.forecastWholeScheduleDetail,
      StockForecastKind.beyondHorizon => l10n.forecastBeyondDetail,
    },
  ];
  if (f.expiringUnits > 0) lines.add(l10n.forecastExpiring(fmt(f.expiringUnits), unit));
  return lines;
}
