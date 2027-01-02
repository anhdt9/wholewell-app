// Màn Tôi và Hiển thị (PR 6.1): dựng với ViewModel dùng bản giả repository.
import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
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

  testWidgets('mọi ô biểu tượng ở tab Tôi cùng màu thương hiệu, kể cả Nhắc giờ (chủ dự án 10/12/2026)', (tester) async {
    usePhoneViewport(tester, size: const Size(360, 2000));
    await pumpScreen(tester, Scaffold(body: MeScreen(viewModel: _vm(FakeSettingsRepository()))));
    final badges = tester.widgetList<IconBadge>(find.byType(IconBadge));
    expect(badges, hasLength(10), reason: 'đủ mọi dòng của tab');
    final brand = tester.element(find.byType(MeScreen)).dsColors.brand;
    expect(badges.map((b) => b.tone), everyElement(brand));
  });

  testWidgets('Hiển thị: bật tắt ghi qua Command; ghi lỗi thì báo snack và công tắc giữ nguyên', (tester) async {
    // Nhóm Giao diện (ba lựa chọn) ở đầu màn đẩy các công tắc xuống: dựng màn cao.
    usePhoneViewport(tester, size: const Size(400, 1400));
    final repo = FakeSettingsRepository();
    await pumpScreen(tester, DisplaySettingsScreen(viewModel: _vm(repo)));

    SwitchRow tile(String title) => tester.widget<SwitchRow>(find.widgetWithText(SwitchRow, title));
    expect(tile('Hiện số calo').value, isTrue, reason: 'bật là hiện');
    expect(find.text('Thẻ ở màn Hôm nay'), findsOneWidget);
    expect(tile('Bạn có biết').value, isTrue);
    expect(tile('Lần uống sắp tới').value, isTrue);

    await tester.tap(find.text('Hiện số calo'));
    await tester.pumpAndSettle();
    expect(repo.data.hideCalories, isTrue, reason: 'tắt Hiện số calo là ẩn');
    expect(tile('Hiện số calo').value, isFalse);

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

  testWidgets('Hiển thị: công tắc thẻ Nước uống, Năng lượng (today-compact, phần 4): công tắc theo độ quan trọng giảm '
      'dần, mặc định bật; tắt thì ghi khóa; ghi lỗi thì báo, công tắc giữ nguyên; chữ 200% ở 360 dp không tràn', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(360, 3000));
    final repo = FakeSettingsRepository();
    final vm = _vm(repo);
    await pumpScreen(
      tester,
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
          child: DisplaySettingsScreen(viewModel: vm),
        ),
      ),
    );

    SwitchRow tile(String title) => tester.widget<SwitchRow>(find.widgetWithText(SwitchRow, title));
    // Chủ dự án 10/12/2026: theo độ quan trọng giảm dần (thay thứ tự thẻ trên màn); đơn vị vitamin D vẫn ở cuối.
    const order = ['Lần uống sắp tới', 'Năng lượng', 'Hiện số calo', 'Nước uống', 'Bạn có biết', 'Đơn vị vitamin D'];
    for (final t in order.take(5)) {
      expect(tile(t).value, isTrue, reason: t);
    }
    expect(
      tester.getTopLeft(find.text('Thẻ ở màn Hôm nay')).dy,
      lessThan(tester.getTopLeft(find.text('Lần uống sắp tới')).dy),
      reason: 'nhóm thẻ ở đầu màn',
    );
    for (var i = 1; i < order.length; i++) {
      expect(
        tester.getTopLeft(find.text(order[i])).dy,
        greaterThan(tester.getTopLeft(find.text(order[i - 1])).dy),
        reason: '${order[i]} dưới ${order[i - 1]}',
      );
    }
    expect(find.text('Lượng nước đã uống và nút thêm nhanh. Tắt thì vẫn ghi nước bằng nút Ghi.'), findsOneWidget);
    expect(
      find.text('Calo, đạm, béo, carb và chất xơ của ngày. Tắt thì app vẫn tính; cảnh báo vẫn hiện.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Nước uống'));
    await tester.pumpAndSettle();
    expect(repo.writes, contains('waterCard:hide'));
    expect(tile('Nước uống').value, isFalse);
    expect(vm.showWaterCard, isFalse);

    await tester.tap(find.text('Năng lượng'));
    await tester.pumpAndSettle();
    expect(repo.writes, contains('energyCard:hide'));
    expect(tile('Năng lượng').value, isFalse);

    // Thẻ Vận động tuần này (đặc tả activity-weekly): mặc định tắt, nằm dưới "Hiện số calo".
    expect(tile('Vận động tuần này').value, isFalse);
    expect(
      tester.getTopLeft(find.text('Vận động tuần này')).dy,
      greaterThan(tester.getTopLeft(find.text('Hiện số calo')).dy),
    );
    await tester.tap(find.text('Vận động tuần này'));
    await tester.pumpAndSettle();
    expect(repo.writes, contains('activityCard:show'));
    expect(tile('Vận động tuần này').value, isTrue);

    repo.nextWriteError = const StorageException('lỗi ghi');
    await tester.tap(find.text('Nước uống'));
    await tester.pump();
    expect(find.text('Chưa lưu được. Thử lại'), findsOneWidget);
    expect(tile('Nước uống').value, isFalse, reason: 'ghi lỗi: giữ trạng thái cũ');
    expect(tester.takeException(), isNull);
  });
}
