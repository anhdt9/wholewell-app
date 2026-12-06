// Màn Tôi và Hiển thị (PR 6.1): dựng với ViewModel dùng bản giả repository.
import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/me/view_models/me_view_model.dart';
import 'package:wholewell/ui/me/widgets/display_settings_screen.dart';
import 'package:wholewell/ui/me/widgets/me_screen.dart';

import '../../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../../testing/fakes/fake_settings_repository.dart';
import '../../../helpers/pump_app.dart';

MeViewModel _vm(FakeSettingsRepository repo) {
  final vm = MeViewModel(settings: repo, schedules: FakeScheduleRepository(), notifications: FakeNotificationService());
  addTearDown(vm.dispose);
  return vm;
}

void main() {
  testWidgets('tab Tôi: tóm tắt hồ sơ, giờ bữa, nhắc giờ, hiển thị, sao lưu; đổi dữ liệu thì cập nhật', (tester) async {
    final repo = FakeSettingsRepository(
      const SettingsData(
        profile: Profile(
          ageYears: 30,
          sex: Sex.female,
          heightCm: 160.4,
          weightKg: 54.6,
          activityLevel: ActivityLevel.active,
        ),
        hideCalories: true,
        dayTimes: DayTimesSettings(hasLunch: false),
      ),
    );
    await pumpScreen(tester, Scaffold(body: MeScreen(viewModel: _vm(repo))));

    expect(find.text('Hồ sơ và lịch sinh hoạt'), findsOneWidget);
    expect(find.text('Nữ · 30 tuổi · 160 cm · 55 kg'), findsOneWidget);
    // Bữa và giờ nối bằng dấu cách không ngắt.
    expect(find.textContaining('Sáng '), findsOneWidget);
    expect(find.textContaining('Trưa '), findsNothing);
    expect(find.text('Chưa bật'), findsOneWidget);
    expect(find.text('Đang ẩn số calo'), findsOneWidget);
    expect(find.text('Chưa sao lưu'), findsOneWidget);

    repo.data = const SettingsData(dayTimes: DayTimesSettings(hasBreakfast: false, hasLunch: false, hasDinner: false));
    await tester.pump();
    expect(find.text('Chưa có thông tin'), findsOneWidget);
    expect(find.text('Chỉ bữa phụ'), findsOneWidget);
    expect(find.text('Đang hiện số calo'), findsOneWidget);
  });

  testWidgets('Hiển thị: bật tắt ghi qua Command; ghi lỗi thì báo snack và công tắc giữ nguyên', (tester) async {
    // Nhóm Giao diện (ba lựa chọn) ở đầu màn đẩy các công tắc xuống: dựng màn cao.
    usePhoneViewport(tester, size: const Size(400, 1400));
    final repo = FakeSettingsRepository();
    await pumpScreen(tester, DisplaySettingsScreen(viewModel: _vm(repo)));

    SwitchListTile tile(String title) => tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, title));
    expect(tile('Ẩn số calo').value, isFalse);
    expect(find.text('Thẻ ở màn Hôm nay'), findsOneWidget);
    expect(tile('Bạn có biết').value, isTrue);
    expect(tile('Lần uống sắp tới').value, isTrue);

    await tester.tap(find.text('Ẩn số calo'));
    await tester.pumpAndSettle();
    expect(repo.data.hideCalories, isTrue);
    expect(tile('Ẩn số calo').value, isTrue);

    await tester.tap(find.text('Lần uống sắp tới'));
    await tester.pumpAndSettle();
    expect(repo.writes, contains('upcomingDose:hide'));
    expect(tile('Lần uống sắp tới').value, isFalse);

    repo.nextWriteError = const StorageException('lỗi ghi');
    await tester.tap(find.text('Bạn có biết'));
    await tester.pump();
    expect(find.text('Chưa lưu được. Thử lại'), findsOneWidget);
    expect(tile('Bạn có biết').value, isTrue);
  });
}
