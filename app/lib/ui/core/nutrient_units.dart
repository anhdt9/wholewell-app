/// Đơn vị hiển thị lượng chất (đặc tả ui-batch-3, mục C): hiện chỉ vitamin D đổi được sang IU, hệ số của gói
/// (`unitConversions.vitD_IU_to_ug`, FDA). Chỉ đổi số hiện; engine, số lưu, số so sánh vẫn theo đơn vị của gói.
library;

import 'package:flutter/widgets.dart';
import 'package:health_engine/health_engine.dart' show NutrientDef, ReferencePack;

import '../labels.dart';

@immutable
class NutrientUnits {
  const NutrientUnits({this.vitaminDIu = false, this.vitDIuToUg = 0.025});

  /// Mặc định: mọi chất theo đơn vị của gói.
  static const standard = NutrientUnits();

  final bool vitaminDIu;

  /// mcg của 1 IU vitamin D (lấy từ gói).
  final double vitDIuToUg;

  bool _iu(String nutrientId) => vitaminDIu && nutrientId == 'vitD' && vitDIuToUg > 0;

  /// Lượng [amount] (đơn vị của gói) đổi sang đơn vị hiển thị.
  double amount(String nutrientId, double amount) => _iu(nutrientId) ? amount / vitDIuToUg : amount;

  /// Lượng đã định dạng theo đơn vị hiển thị.
  String text(String nutrientId, double value) => fmt(amount(nutrientId, value));

  /// Nhãn đơn vị hiển thị của [def].
  String unit(NutrientDef def) => _iu(def.id) ? 'IU' : unitLabel(def.unit);

  /// Nhãn đơn vị hiển thị của chất [nutrientId] trong [pack]; rỗng khi gói không có chất.
  String unitOf(ReferencePack pack, String nutrientId) {
    final def = pack.nutrients[nutrientId];
    return def == null ? '' : unit(def);
  }

  /// Lượng kèm đơn vị, nối bằng khoảng trắng không ngắt để số và đơn vị không bị tách dòng ("200 mg", "35 mg NE").
  String withUnit(ReferencePack pack, String nutrientId, double value) =>
      '${text(nutrientId, value)}\u00a0${unitOf(pack, nutrientId).replaceAll(' ', '\u00a0')}';

  /// Đơn vị hiển thị đang dùng ở gần nhất trong cây; mặc định [standard].
  static NutrientUnits of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NutrientUnitsScope>()?.units ?? standard;

  @override
  bool operator ==(Object other) =>
      other is NutrientUnits && other.vitaminDIu == vitaminDIu && other.vitDIuToUg == vitDIuToUg;

  @override
  int get hashCode => Object.hash(vitaminDIu, vitDIuToUg);
}

/// Cấp [NutrientUnits] cho cây widget bên dưới.
class NutrientUnitsScope extends InheritedWidget {
  const NutrientUnitsScope({super.key, required this.units, required super.child});

  final NutrientUnits units;

  @override
  bool updateShouldNotify(NutrientUnitsScope oldWidget) => oldWidget.units != units;
}
