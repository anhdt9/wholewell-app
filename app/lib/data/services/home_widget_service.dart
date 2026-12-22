/// Bản chụp widget ngoài CSDL: giờ, nhóm mã lịch và chi tiết hiển thị sản phẩm, thành phần chất đã xác nhận.
library;

import '../../platform/messages.g.dart';

typedef DoseWidgetUpdate = ({
  String slotsJson,
  String day,
  bool hasSchedule,
  List<int> handledScheduleIds,
  String detailsJson,
});

abstract interface class HomeWidgetService {
  Future<void> updateDoseWidget(DoseWidgetUpdate snapshot);
  Future<void> clearDoseWidget();

  /// Màn hình chính đang có widget lần uống: chỉ khi có mới gửi chi tiết (tên sản phẩm, lượng uống, thành phần).
  Future<bool> hasDoseWidget();
}

class PigeonHomeWidgetService implements HomeWidgetService {
  final _api = HomeWidgetHostApi();

  @override
  Future<void> updateDoseWidget(DoseWidgetUpdate snapshot) => _api.updateDoseWidget(
    snapshot.slotsJson,
    snapshot.day,
    snapshot.hasSchedule,
    snapshot.handledScheduleIds,
    snapshot.detailsJson,
  );

  @override
  Future<void> clearDoseWidget() => _api.clearDoseWidget();

  @override
  Future<bool> hasDoseWidget() => _api.hasDoseWidget();
}

class FakeHomeWidgetService implements HomeWidgetService {
  final updates = <DoseWidgetUpdate>[];
  int clears = 0;
  Exception? nextError;

  /// Màn hình chính có widget (mặc định có, để các test cũ vẫn thấy chi tiết).
  bool hasWidget = true;
  int widgetChecks = 0;

  @override
  Future<void> updateDoseWidget(DoseWidgetUpdate snapshot) async {
    if (nextError case final error?) {
      nextError = null;
      throw error;
    }
    updates.add(snapshot);
  }

  @override
  Future<void> clearDoseWidget() async => clears++;

  @override
  Future<bool> hasDoseWidget() async {
    widgetChecks++;
    return hasWidget;
  }
}
