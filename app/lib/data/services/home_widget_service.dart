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
}

class FakeHomeWidgetService implements HomeWidgetService {
  final updates = <DoseWidgetUpdate>[];
  int clears = 0;
  Exception? nextError;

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
}
