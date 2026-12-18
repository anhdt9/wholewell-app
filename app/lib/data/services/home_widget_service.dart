/// Bản chụp widget ngoài CSDL. Mỗi giờ có một nhóm mã lịch cho từng sản phẩm.
library;

import '../../platform/messages.g.dart';

typedef DoseWidgetUpdate = ({String slotsJson, String day, bool hasSchedule, List<int> handledScheduleIds});

abstract interface class HomeWidgetService {
  Future<void> updateDoseWidget(DoseWidgetUpdate snapshot);
  Future<void> clearDoseWidget();
}

class PigeonHomeWidgetService implements HomeWidgetService {
  final _api = HomeWidgetHostApi();

  @override
  Future<void> updateDoseWidget(DoseWidgetUpdate snapshot) =>
      _api.updateDoseWidget(snapshot.slotsJson, snapshot.day, snapshot.hasSchedule, snapshot.handledScheduleIds);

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
