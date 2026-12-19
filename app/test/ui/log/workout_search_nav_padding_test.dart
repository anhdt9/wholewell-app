// Ô tìm buổi tập chừa thanh điều hướng 3 nút.
// (Tách từ `audit_flutter_best_practices_2026_12_09_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/log/view_models/workout_log_view_model.dart';
import 'package:wholewell/ui/log/widgets/workout_log_screen.dart';

import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_activity_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

const _profile = Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55);

void main() {
  testWidgets('9.1: ô tìm buổi tập: bàn phím ẩn thì kết quả chừa thanh điều hướng 3 nút', (tester) async {
    tester.view.padding = const FakeViewPadding(bottom: 144);
    tester.view.viewPadding = const FakeViewPadding(bottom: 144);
    addTearDown(tester.view.reset);
    final vm = WorkoutLogViewModel(
      journalDay: FakeJournalDayRepository(),
      activities: FakeActivityRepository(),
      viewedDay: InMemoryViewedDayRepository(initialDay: DateTime(2026, 12, 9, 9)),
      settings: FakeSettingsRepository(const SettingsData(profile: _profile)),
      pack: testPack,
    );
    addTearDown(vm.dispose);
    await pumpScreen(tester, WorkoutLogScreen(viewModel: vm));
    // Lọc tại chỗ (đặc tả bot-thao-tac-thua, mục B): kết quả nằm trong thân biểu mẫu, phía trên thanh điều hướng.
    await searchFor(tester, 'di bo');
    final bar = 144 / tester.view.devicePixelRatio;
    final screen = tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(find.byType(InlineSearchField), findsOneWidget);
    expect(tester.getBottomLeft(find.byType(ListView)).dy, lessThanOrEqualTo(screen - bar));
  });
}
