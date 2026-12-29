/// Chất có trên nhãn mà nhãn không ghi lượng: chỉ có % ("Calcium 8%") hay một mức chặn ("Sodium <40 mg"). App không tính
/// vào tổng và cảnh báo (đặc tả dong-nhan-khong-ghi-luong).
library;

import 'package:health_engine/health_engine.dart';

class UncountedIngredient {
  const UncountedIngredient({
    required this.nutrientId,
    required this.value,
    this.sign = '',
    this.unit,
    this.form = NutrientForm.unknown,
    this.labelForm,
  });

  final String nutrientId;

  /// Số in trên nhãn: số % khi [unit] null. Không phải lượng của chất, không dùng để tính.
  final double value;

  /// Dấu in trước số ("<", "~"); rỗng khi không có.
  final String sign;

  /// Đơn vị của [value]; null là %.
  final LabelUnit? unit;

  final String form;

  /// Dạng trên nhãn, để điền sẵn khi người dùng thêm lượng.
  final String? labelForm;
}
