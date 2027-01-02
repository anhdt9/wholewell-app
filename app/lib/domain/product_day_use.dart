/// Lượng chủ máy uống mỗi ngày từ riêng một sản phẩm, theo lịch (khối "Bạn uống", đặc tả dung-nhu-nhan, mục 2). Cùng
/// phép tính với màn Tổng các chất theo lịch. Chỉ ghi lượng, không so mức khuyến nghị hay giới hạn.
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import 'timetable.dart' show activeOn;
import 'use_cases/schedule_totals_use_case.dart';

class ProductDayUse {
  const ProductDayUse({required this.units, required this.varies, required this.totals});

  /// Số đơn vị đếm mỗi ngày; các ngày khác nhau thì là ngày nhiều nhất.
  final double units;

  /// Các ngày uống khác nhau.
  final bool varies;

  /// Lượng của từng chất trong ngày đó.
  final List<ScheduleTotal> totals;
}

/// null khi không có ngày nào trong 7 ngày từ [today] có lịch của sản phẩm.
ProductDayUse? productDayUse(
  ReferencePack pack, {
  required ProductSummary summary,
  required List<ProductIngredient> ingredients,
  required List<Schedule> schedules,
  required String today,
}) {
  final product = summary.product;
  final own = [
    for (final s in schedules)
      if (s.productId == product.id) s,
  ];
  final perDay = <double>[];
  var day = today;
  for (var i = 0; i < 7; i++, day = nextDay(day)) {
    perDay.add(activeOn(own, day).fold(0, (sum, s) => sum + s.servings));
  }
  final most = perDay.reduce((a, b) => b > a ? b : a);
  if (most <= 0) return null;
  final totals = ScheduleTotalsUseCase(pack)(
    subject: null,
    schedules: own,
    products: [summary],
    ingredients: {product.id: ingredients},
    today: today,
  );
  return ProductDayUse(
    units: doseUnits(most, product.unitsPerServing),
    varies: perDay.any((v) => (v - most).abs() > 1e-9 * most),
    totals: [...totals.over, ...totals.nutrients, ...totals.noTarget],
  );
}
