// Màn onboarding (PR 6.3): dựng với ViewModel dùng bản giả repository. Luồng thật qua CSDL và router nằm ở
// test/eligibility_caution_water_test.dart.
import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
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

const _pregnantQuestion = 'Đang mang thai hoặc cho con bú?';
const _notEligibleFemale =
    'WholeWell hiện dành cho người từ 18 tuổi, không mang thai, không cho con bú. Hãy hỏi bác sĩ hoặc dược sĩ '
    'về dinh dưỡng và thực phẩm bổ sung.';
const _notEligibleMale =
    'WholeWell hiện dành cho người từ 18 tuổi. Hãy hỏi bác sĩ hoặc dược sĩ về dinh dưỡng và thực phẩm bổ sung.';

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// Câu mang thai chỉ có khi chọn Nữ ([pregnant] khác null); câu thận trọng luôn là câu Có/Không cuối.
Future<void> _answer(
  WidgetTester tester, {
  required String age,
  required String sex,
  bool? pregnant,
  required bool caution,
}) async {
  await tester.enterText(find.widgetWithText(TextField, 'Tuổi'), age);
  await tester.pumpAndSettle();
  await _tap(tester, find.text(sex));
  if (pregnant != null) await _tap(tester, find.text(pregnant ? 'Có' : 'Không').first);
  await _tap(tester, find.text(caution ? 'Có' : 'Không').last);
}

bool _canTap(WidgetTester tester, String label) =>
    tester.widget<FilledButton>(find.widgetWithText(FilledButton, label)).onPressed != null;

Set<Sex> _selectedSex(WidgetTester tester) => {
  ?tester.widget<PillSegmented<Sex>>(find.byType(PillSegmented<Sex>)).selected,
};

/// Câu trả lời của thanh Có/Không đầu tiên (câu mang thai khi đang chọn Nữ).
Set<bool> _firstYesNo(WidgetTester tester) => {
  ?tester.widget<PillSegmented<bool>>(find.byType(PillSegmented<bool>).first).selected,
};

Future<void> _openEligibility(WidgetTester tester, FakeOnboardingRepository repo) async {
  await pumpScreen(tester, OnboardingFlow(viewModel: _vm(repo)));
  await _tap(tester, find.text('Bắt đầu'));
}

SettingsData _consented({required int age, Sex? sex}) => SettingsData(
  consentProfile: (
    ageYears: age,
    ageEnteredOn: '2026-11-01',
    sex: sex,
    caution: false,
    cautionAnsweredOn: '2026-11-01',
  ),
);

Future<void> _fillBody(WidgetTester tester) async {
  await tester.enterText(find.widgetWithText(TextField, 'Chiều cao'), '170');
  await tester.enterText(find.widgetWithText(TextField, 'Cân nặng'), '65');
  await tester.pumpAndSettle();
  await _tap(tester, find.widgetWithText(RadioRow<ActivityLevel>, 'Vận động nhẹ'));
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

    await _answer(tester, age: '16', sex: 'Nữ', pregnant: false, caution: false);
    await _tap(tester, find.text('Tiếp tục'));
    expect(find.text(_notEligibleFemale), findsOneWidget);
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
    expect(repo.calls, ['first:30:female:false']);
    expect(find.text('Chưa lưu được. Thử lại'), findsOneWidget);

    // Không đồng ý -> về Chào mừng.
    await tester.tap(find.text('Không đồng ý'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Về đầu'));
    await tester.pumpAndSettle();
    expect(find.text('Bắt đầu'), findsOneWidget);
  });

  testWidgets('điều kiện: chưa chọn giới tính thì không có câu mang thai, Tiếp tục tắt; Nam không bị hỏi', (
    tester,
  ) async {
    final repo = FakeOnboardingRepository();
    await _openEligibility(tester, repo);
    await tester.enterText(find.widgetWithText(TextField, 'Tuổi'), '30');
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Không'));
    expect(_selectedSex(tester), isEmpty);
    expect(find.text(_pregnantQuestion), findsNothing);
    expect(_canTap(tester, 'Tiếp tục'), isFalse);

    await _tap(tester, find.text('Nam'));
    expect(find.text(_pregnantQuestion), findsNothing);
    await _tap(tester, find.text('Tiếp tục'));
    expect(find.text('2/3'), findsOneWidget);
    await _tap(tester, find.byType(CheckboxRow));
    await _tap(tester, find.text('Đồng ý và tiếp tục'));
    expect(repo.calls, ['first:30:male:false']);
  });

  testWidgets('điều kiện: chọn Có ở câu thuốc hoặc bệnh mạn tính thì nói vẫn dùng được (rà soát UX 09/12, U8)', (
    tester,
  ) async {
    const note = 'Bạn vẫn dùng được ứng dụng. App chỉ thêm dòng nhắc chung và không đổi các con số.';
    final repo = FakeOnboardingRepository();
    await _openEligibility(tester, repo);
    await tester.enterText(find.widgetWithText(TextField, 'Tuổi'), '30');
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Nam'));
    expect(find.text(note), findsNothing);

    await _tap(tester, find.text('Có'));
    expect(find.text(note), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(note)).dy,
      greaterThan(tester.getBottomLeft(find.byType(PillSegmented<bool>).last).dy),
      reason: 'ngay dưới lựa chọn',
    );

    await _tap(tester, find.text('Không'));
    expect(find.text(note), findsNothing);
  });

  testWidgets('điều kiện: Nữ phải trả lời câu mang thai; Có thì chưa dùng được; đổi sang Nam thì dùng được', (
    tester,
  ) async {
    await _openEligibility(tester, FakeOnboardingRepository());
    await _answer(tester, age: '30', sex: 'Nữ', caution: false);
    expect(find.text(_pregnantQuestion), findsOneWidget);
    expect(_firstYesNo(tester), isEmpty);
    // Câu thận trọng đã trả lời, câu mang thai chưa: chưa đi tiếp được.
    expect(_canTap(tester, 'Tiếp tục'), isFalse);

    await _tap(tester, find.text('Có').first);
    await _tap(tester, find.text('Tiếp tục'));
    expect(find.text(_notEligibleFemale), findsOneWidget);
    await _tap(tester, find.text('Quay lại'));

    // Đổi sang Nam: câu mang thai ẩn; đổi lại Nữ: câu trả lời đã chọn vẫn còn.
    await _tap(tester, find.text('Nam'));
    expect(find.text(_pregnantQuestion), findsNothing);
    await _tap(tester, find.text('Nữ'));
    expect(_firstYesNo(tester), {true});
    await _tap(tester, find.text('Nam'));
    await _tap(tester, find.text('Tiếp tục'));
    expect(find.text('2/3'), findsOneWidget);
  });

  testWidgets('điều kiện: Nam dưới 18 tuổi, màn Chưa dùng được không nhắc mang thai', (tester) async {
    await _openEligibility(tester, FakeOnboardingRepository());
    await _answer(tester, age: '16', sex: 'Nam', caution: false);
    await _tap(tester, find.text('Tiếp tục'));
    expect(find.text(_notEligibleMale), findsOneWidget);
    expect(find.textContaining('mang thai'), findsNothing);
  });

  testWidgets('nâng cấp: điền sẵn tuổi đã khai; chưa dùng được thì có nút xóa dữ liệu cũ', (tester) async {
    final repo = FakeOnboardingRepository();
    await pumpScreen(tester, UpgradeConsentFlow(viewModel: _vm(repo, upgrade: true, settings: _consented(age: 16))));
    expect(find.text('Xác nhận điều kiện'), findsOneWidget);
    expect(tester.widget<TextField>(find.widgetWithText(TextField, 'Tuổi')).controller!.text, '16');
    // Dữ liệu cũ chưa có giới tính: không chọn sẵn.
    expect(_selectedSex(tester), isEmpty);

    await _answer(tester, age: '16', sex: 'Nữ', pregnant: false, caution: false);
    await _tap(tester, find.text('Tiếp tục'));
    expect(find.text('Trên máy vẫn còn dữ liệu cũ.'), findsOneWidget);
    expect(find.text('Xóa toàn bộ dữ liệu'), findsOneWidget);
  });

  testWidgets('nâng cấp: điền sẵn giới tính đã khai; Nữ vẫn phải tự trả lời câu mang thai', (tester) async {
    final vm = _vm(FakeOnboardingRepository(), upgrade: true, settings: _consented(age: 35, sex: Sex.female));
    await pumpScreen(tester, UpgradeConsentFlow(viewModel: vm));
    expect(_selectedSex(tester), {Sex.female});
    expect(find.text(_pregnantQuestion), findsOneWidget);
    expect(_firstYesNo(tester), isEmpty);
  });

  testWidgets('nâng cấp: giới tính đã khai là Nam thì không có câu mang thai', (tester) async {
    final vm = _vm(FakeOnboardingRepository(), upgrade: true, settings: _consented(age: 35, sex: Sex.male));
    await pumpScreen(tester, UpgradeConsentFlow(viewModel: vm));
    expect(_selectedSex(tester), {Sex.male});
    expect(find.text(_pregnantQuestion), findsNothing);
  });

  testWidgets('hồ sơ cơ thể: giới tính đã chọn ở bước Điều kiện thì không hỏi lại', (tester) async {
    final repo = FakeOnboardingRepository();
    await pumpScreen(
      tester,
      OnboardingBodyProfileScreen(
        viewModel: _vm(repo, settings: _consented(age: 30, sex: Sex.male)),
      ),
    );
    expect(find.byType(PillSegmented<Sex>), findsNothing);
    expect(find.text('Giới tính sinh học'), findsNothing);

    await _fillBody(tester);
    await _tap(tester, find.text('Xong'));
    expect(repo.savedProfile?.sex, Sex.male);
    expect(repo.savedProfile?.ageYears, 30);
  });

  testWidgets('hồ sơ cơ thể: dữ liệu cũ chưa có giới tính thì vẫn hỏi, chọn mới bấm Xong được', (tester) async {
    final repo = FakeOnboardingRepository();
    await pumpScreen(tester, OnboardingBodyProfileScreen(viewModel: _vm(repo, settings: _consented(age: 30))));
    expect(_selectedSex(tester), isEmpty);
    await _fillBody(tester);
    expect(_canTap(tester, 'Xong'), isFalse);

    await _tap(tester, find.text('Nữ'));
    await _tap(tester, find.text('Xong'));
    expect(repo.savedProfile?.sex, Sex.female);
  });

  testWidgets('hồ sơ cơ thể: tiếp tục bước dở điền sẵn hồ sơ; lưu lỗi báo lỗi', (tester) async {
    final repo = FakeOnboardingRepository()..saveResult = const Result.error(StorageException('lỗi'));
    const settings = SettingsData(
      profile: Profile(
        ageYears: 30,
        sex: Sex.female,
        heightCm: 160,
        weightKg: 54.6,
        activityLevel: ActivityLevel.lowActive,
      ),
    );
    await pumpScreen(tester, OnboardingBodyProfileScreen(viewModel: _vm(repo, settings: settings)));
    expect(find.text('3/3'), findsOneWidget);
    expect(find.widgetWithText(TextField, '160'), findsOneWidget);
    // Phần lẻ đã lưu giữ nguyên, không làm tròn thành 55 (rà soát dinh dưỡng thể thao, mục 6).
    expect(find.widgetWithText(TextField, '54,6'), findsOneWidget);

    await tester.tap(find.text('Xong'));
    await tester.pumpAndSettle();
    expect(repo.savedProfile?.heightCm, 160);
    expect(repo.savedProfile?.weightKg, 54.6);
    expect(find.text('Chưa lưu được. Thử lại'), findsOneWidget);
  });
}
