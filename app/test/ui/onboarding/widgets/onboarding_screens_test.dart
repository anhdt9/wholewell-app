// Màn onboarding (PR 6.3): dựng với ViewModel dùng bản giả repository. Luồng thật qua CSDL và router nằm ở
// test/eligibility_caution_water_test.dart.
import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/onboarding/view_models/onboarding_view_model.dart';
import 'package:wholewell/ui/onboarding/widgets/body_profile_screen.dart';
import 'package:wholewell/ui/onboarding/widgets/onboarding_flow.dart';

import '../../../../testing/fakes/fake_backup_repository.dart';
import '../../../../testing/fakes/fake_onboarding_repository.dart';
import '../../../../testing/fakes/fake_settings_repository.dart';
import '../../../helpers/pump_app.dart';

OnboardingViewModel _vm(
  FakeOnboardingRepository repo, {
  bool upgrade = false,
  SettingsData settings = SettingsData.empty,
  FakeBackupRepository? backup,
}) {
  final vm = OnboardingViewModel(
    onboarding: repo,
    backup: backup ?? FakeBackupRepository(),
    settings: FakeSettingsRepository(settings),
    pack: testPack,
    upgrade: upgrade,
  );
  addTearDown(vm.dispose);
  return vm;
}

Future<void> _answer(WidgetTester tester, {required String age, required bool pregnant, required bool caution}) async {
  await tester.enterText(find.widgetWithText(TextField, 'Tuổi'), age);
  await tester.pump();
  await tester.tap(find.text(pregnant ? 'Có' : 'Không').first);
  await tester.pump();
  await tester.tap(find.text(caution ? 'Có' : 'Không').last);
  await tester.pump();
}

void main() {
  testWidgets('lần đầu: tuổi sai báo lỗi; dưới tuổi tối thiểu vào Chưa dùng được; đủ điều kiện, lưu lỗi báo lỗi', (
    tester,
  ) async {
    final repo = FakeOnboardingRepository()..saveResult = const Result.error(StorageException('đầy'));
    final backup = FakeBackupRepository()..setPendingDelete(active: true);
    await pumpScreen(tester, OnboardingFlow(viewModel: _vm(repo, backup: backup)));
    expect(find.text('Chưa xóa được bản trên Google Drive. App sẽ thử lại khi có mạng.'), findsOneWidget);

    await tester.tap(find.text('Bắt đầu'));
    await tester.pumpAndSettle();
    expect(find.text('1/3'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Tuổi'), '130');
    await tester.pump();
    expect(find.text('Nhập tuổi từ 1 đến 120.'), findsOneWidget);

    await _answer(tester, age: '16', pregnant: false, caution: false);
    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();
    expect(find.textContaining('WholeWell hiện dành cho người từ 18 tuổi'), findsOneWidget);
    expect(find.text('Xóa toàn bộ dữ liệu'), findsNothing);
    await tester.tap(find.text('Quay lại'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Tuổi'), '30');
    await tester.pump();
    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);
    await tester.tap(find.text('Tôi đồng ý cho app xử lý dữ liệu sức khỏe của tôi cho mục đích trên.'));
    await tester.pump();
    await tester.tap(find.text('Đồng ý và tiếp tục'));
    await tester.pumpAndSettle();
    expect(repo.calls, ['first:30:false']);
    expect(find.text('Chưa lưu được. Thử lại'), findsOneWidget);

    // Không đồng ý -> về Chào mừng.
    await tester.tap(find.text('Không đồng ý'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Về đầu'));
    await tester.pumpAndSettle();
    expect(find.text('Bắt đầu'), findsOneWidget);
  });

  testWidgets('nâng cấp: điền sẵn tuổi đã khai; chưa dùng được thì có nút xóa dữ liệu cũ', (tester) async {
    final repo = FakeOnboardingRepository();
    const settings = SettingsData(
      consentProfile: (ageYears: 16, ageEnteredOn: '2026-11-01', caution: false, cautionAnsweredOn: '2026-11-01'),
    );
    await pumpScreen(tester, UpgradeConsentFlow(viewModel: _vm(repo, upgrade: true, settings: settings)));
    expect(find.text('Xác nhận điều kiện'), findsOneWidget);
    expect(tester.widget<TextField>(find.widgetWithText(TextField, 'Tuổi')).controller!.text, '16');

    await _answer(tester, age: '16', pregnant: false, caution: false);
    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();
    expect(find.text('Trên máy vẫn còn dữ liệu cũ.'), findsOneWidget);
    expect(find.text('Xóa toàn bộ dữ liệu'), findsOneWidget);
  });

  testWidgets('hồ sơ cơ thể: tiếp tục bước dở điền sẵn hồ sơ; lưu lỗi báo lỗi', (tester) async {
    final repo = FakeOnboardingRepository()..saveResult = const Result.error(StorageException('lỗi'));
    const settings = SettingsData(
      profile: Profile(
        ageYears: 30,
        sex: Sex.female,
        heightCm: 160,
        weightKg: 55,
        activityLevel: ActivityLevel.lowActive,
      ),
    );
    await pumpScreen(tester, OnboardingBodyProfileScreen(viewModel: _vm(repo, settings: settings)));
    expect(find.text('3/3'), findsOneWidget);
    expect(find.widgetWithText(TextField, '160'), findsOneWidget);

    await tester.tap(find.text('Xong'));
    await tester.pumpAndSettle();
    expect(repo.savedProfile?.heightCm, 160);
    expect(find.text('Chưa lưu được. Thử lại'), findsOneWidget);
  });
}
