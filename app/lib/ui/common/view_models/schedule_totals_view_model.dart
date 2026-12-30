/// Khuôn chung cho ViewModel của màn Tổng các chất theo lịch (đặc tả tong-chat-theo-lich): bản của chủ máy ở
/// `ui/schedule`, bản của người nhà ở `ui/household`, một màn dùng chung.
library;

import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart' show ReferencePack;

import '../../../domain/use_cases/schedule_totals_use_case.dart';

export '../../../domain/use_cases/schedule_totals_use_case.dart' hide ScheduleTotalsUseCase;

abstract class ScheduleTotalsViewModel extends ChangeNotifier {
  ReferencePack get pack;

  bool get loaded;
  bool get failed;

  /// Đọc lại sau khi lỗi.
  Future<void> retry();

  ScheduleTotals get totals;

  /// Tên người nhà; null khi là lịch của chủ máy (chỉ chủ máy mở được Chi tiết chất, vì màn đó là số liệu của chủ máy).
  String? get memberName;

  /// Có so với giới hạn an toàn.
  bool get limitsChecked;

  /// Người nhà của màn đã bị xóa: màn tự đóng.
  bool get gone;
}
