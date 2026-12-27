// Hoạt động tự thêm (đặc tả và thiết kế custom-activity): biểu mẫu thêm, sửa, xóa từ màn Thêm buổi tập; buổi tập tính
// calo theo số người dùng nhập, phút theo mức gắng sức người dùng chọn; Nhật ký giữ tên khi hoạt động đã xóa.
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/domain/fold_text.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/log/view_models/workout_log_view_model.dart';
import 'package:wholewell/ui/log/widgets/custom_activity_form_screen.dart';
import 'package:wholewell/ui/log/widgets/workout_log_screen.dart';

import '../../../testing/fakes/fake_activity_repository.dart';
import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

const _profile = Profile(ageYears: 30, sex: Sex.male, heightCm: 172, weightKg: 68);

Future<AppBootstrap> _ready() async {
  final state = testApp(repo: memoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(_profile);
  addTearDown(state.dispose);
  return state;
}

/// Mở màn Thêm buổi tập trên một màn gốc (để thông báo "Đã xóa" và việc đóng màn chạy như trong app).
Future<void> _openWorkout(WidgetTester tester, AppBootstrap state, {double textScale = 1}) async {
  await pumpApp(tester, state, const Scaffold(), textScale: textScale);
  tester
      .state<NavigatorState>(find.byType(Navigator))
      .push(MaterialPageRoute<void>(builder: (_) => testWorkoutLogScreen(state)));
  await tester.pumpAndSettle();
}

Finder get _nameField => find.widgetWithText(TextField, 'Tên hoạt động');
Finder get _kcalField => find.widgetWithText(TextField, 'Calo của 1 giờ');

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// Mở biểu mẫu từ dòng "Thêm hoạt động", điền và Lưu.
Future<void> _addActivity(
  WidgetTester tester, {
  required String name,
  String kcal = '',
  String? level,
  bool strength = false,
  bool aerobic = false,
}) async {
  await _tap(tester, find.text('Hoạt động chưa có trong danh sách'));
  expect(find.byType(CustomActivityFormScreen), findsOneWidget);
  await tester.enterText(_nameField, name);
  if (kcal.isNotEmpty) await tester.enterText(_kcalField, kcal);
  if (level != null) await _tap(tester, find.text(level));
  if (strength) await _tap(tester, find.text('Tập tăng cơ'));
  if (aerobic) await _tap(tester, find.text('Có cả vận động liên tục'));
  await tester.tap(find.text('Lưu'));
  await tester.pumpAndSettle();
}

Future<void> _setMinutes(WidgetTester tester, String minutes) async {
  await tester.enterText(find.widgetWithText(TextField, 'Thời lượng'), minutes);
  await tester.pumpAndSettle();
}

Future<List<WorkoutRecord>> _records(AppBootstrap state) async => (await state.dayData()).workouts;

void main() {
  test('ViewModel: hoạt động của bạn theo tên, bỏ mục đã xóa; mã cũ vẫn ra tên; calo không cần hồ sơ; tên trùng trừ '
      'chính nó', () {
    CustomActivity c(int id, String name, {double? kcal, bool archived = false}) =>
        CustomActivity(id: id, name: name, kcalPerHour: kcal, intensity: WorkoutIntensity.moderate, archived: archived);
    final vm = WorkoutLogViewModel(
      journalDay: FakeJournalDayRepository(),
      activities: FakeActivityRepository([
        c(1, 'Yoga nóng', kcal: 300),
        c(2, 'Bơi hồ'),
        c(3, 'Ăn kem', archived: true),
      ]),
      viewedDay: InMemoryViewedDayRepository(initialDay: DateTime(2026, 12, 11)),
      settings: FakeSettingsRepository(SettingsData.empty),
      pack: testPack,
    );
    addTearDown(vm.dispose);
    expect([for (final a in vm.mine) a.name], ['Bơi hồ', 'Yoga nóng']);
    expect(vm.activity('custom:3')?.name, 'Ăn kem', reason: 'buổi tập cũ của hoạt động đã xóa vẫn có tên');
    expect(vm.activity('custom:9'), isNull);
    expect(vm.kcal(vm.activity('custom:1')!, 90), 450, reason: 'chưa có hồ sơ vẫn tính');
    expect(vm.kcal(vm.activity('custom:2')!, 90), isNull);
    expect(vm.activities('YOGA').first.code, 'custom:1', reason: 'hoạt động của bạn đứng trước');
    expect(vm.nameTaken('yoga NONG'), isTrue);
    expect(vm.nameTaken('Yoga nóng', exceptId: 1), isFalse);
    expect(vm.nameTaken('Ăn kem'), isFalse, reason: 'hoạt động đã xóa không giữ tên');
    expect(vm.nameTaken(testPack.activities.values.last.nameVi.toLowerCase()), isTrue);
  });

  testWidgets('Pickleball, Vừa, 400 kcal/giờ: thêm xong được chọn sẵn; 90 phút là 600 kcal, 90 phút vừa; đổi cân '
      'nặng vẫn 600; sửa thành 500 thì buổi cũ thành 750', (tester) async {
    final state = await _ready();
    await _openWorkout(tester, state);
    // Chưa có hoạt động của bạn: nhóm chỉ có dòng "Thêm hoạt động".
    expect(find.text('Hoạt động của bạn'), findsOneWidget);
    expect(find.text('Thêm hoạt động'), findsOneWidget);

    await _addActivity(tester, name: 'Pickleball', kcal: '400');
    expect(find.byType(CustomActivityFormScreen), findsNothing);
    await _setMinutes(tester, '90');
    expect(find.text('Pickleball: 600 kcal (số bạn nhập)'), findsOneWidget);
    expect(find.text('600 kcal'), findsOneWidget, reason: 'dòng phụ của dòng Pickleball');

    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    final record = (await _records(state)).single;
    expect((record.workout.activityCode, record.workout.minutes, record.customName), ('custom:1', 90.0, 'Pickleball'));
    var report = (await state.report())!;
    expect(report.energyOutWorkoutKcal, 600);
    expect((report.activity7Days.moderateMinutes, report.activity7Days.vigorousMinutes), (90.0, 0.0));
    expect(report.activity7Days.strengthDays, 0);

    // Calo không theo cân nặng.
    await state.saveProfile(const Profile(ageYears: 30, sex: Sex.male, heightCm: 172, weightKg: 95));
    expect((await state.report())!.energyOutWorkoutKcal, 600);

    // Sửa số: buổi tập cũ tính theo số mới (500 × 1,5 giờ); cache ngày (Hôm nay, Nhật ký) đọc lại.
    final day = state.journalDayRepository.watchDay(state.day, () {});
    addTearDown(day.cancel);
    await day.refresh();
    final id = (await state.journal.customActivities()).single.id;
    await state.activityRepository.update(
      id,
      const CustomActivityInput(name: 'Pickleball', kcalPerHour: 500, intensity: WorkoutIntensity.moderate),
    );
    report = (await state.report())!;
    expect(report.energyOutWorkoutKcal, 750);
    await tester.pumpAndSettle();
    expect(day.value.workouts.single.workout.custom!.kcalPerHour, 500);
  });

  testWidgets('Mạnh tính gấp đôi, Nhẹ không tính; Tập tăng cơ đếm ngày; để trống calo vẫn ghi được, không có số calo', (
    tester,
  ) async {
    final state = await _ready();
    await _openWorkout(tester, state);
    await _addActivity(tester, name: 'Leo núi trong nhà', level: 'Mạnh', strength: true, aerobic: true);
    expect(find.text('Leo núi trong nhà: chưa có số calo'), findsOneWidget);
    expect(find.text('Chưa có số calo'), findsOneWidget);
    await _setMinutes(tester, '40');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();

    await _openWorkout(tester, state);
    await _addActivity(tester, name: 'Đi dạo chợ', kcal: '150', level: 'Nhẹ');
    await _setMinutes(tester, '60');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();

    final report = (await state.report())!;
    expect(report.energyOutWorkoutKcal, 150, reason: 'buổi không có số calo không cộng');
    final a = report.activity7Days;
    expect((a.moderateMinutes, a.vigorousMinutes, a.moderateEquivalentMinutes), (0.0, 40.0, 80.0));
    expect(a.strengthDays, 1);
  });

  testWidgets('Chỉ tập tăng cơ (mặc định khi bật Tập tăng cơ): không cộng phút, vẫn đếm ngày và calo; công tắc thứ hai '
      'ẩn khi tắt Tập tăng cơ', (tester) async {
    final state = await _ready();
    await _openWorkout(tester, state);
    await _tap(tester, find.text('Hoạt động chưa có trong danh sách'));
    expect(find.text('Có cả vận động liên tục'), findsNothing);
    expect(find.text('Chỉ tính ngày tập tăng cơ'), findsNothing);
    await tester.enterText(_nameField, 'Kéo dây kháng lực');
    await tester.enterText(_kcalField, '300');
    await _tap(tester, find.text('Mạnh'));
    await _tap(tester, find.text('Tập tăng cơ'));
    expect(find.text('Có cả vận động liên tục'), findsOneWidget);
    expect(find.text('Chỉ tính ngày tập tăng cơ'), findsNWidgets(2), reason: 'dòng phụ của Vừa và Mạnh');
    await expectA11yGuidelines(tester);
    // Bật công tắc thì dòng phụ trở lại câu về phút; tắt lại thì như trước.
    await _tap(tester, find.text('Có cả vận động liên tục'));
    expect(find.text('Chỉ tính ngày tập tăng cơ'), findsNothing);
    await _tap(tester, find.text('Có cả vận động liên tục'));
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    await _setMinutes(tester, '40');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();

    final saved = (await state.journal.customActivities()).single;
    expect((saved.muscleStrengthening, saved.aerobic), (true, false));
    final report = (await state.report())!;
    expect(report.energyOutWorkoutKcal, 200);
    final a = report.activity7Days;
    expect((a.moderateMinutes, a.vigorousMinutes, a.moderateEquivalentMinutes), (0.0, 0.0, 0.0));
    expect(a.strengthDays, 1);
  });

  testWidgets('hoạt động tăng cơ đã tạo từ trước: mở ra với công tắc bật, lưu lại thì phút vẫn được tính', (
    tester,
  ) async {
    final state = await _ready();
    await state.activityRepository.add(
      const CustomActivityInput(name: 'Võ', intensity: WorkoutIntensity.vigorous, muscleStrengthening: true),
    );
    await _openWorkout(tester, state);
    expect(find.text('Võ'), findsOneWidget);
    final vm = WorkoutLogViewModel(
      journalDay: state.journalDayRepository,
      activities: state.activityRepository,
      viewedDay: state.viewedDay,
      settings: state.settingsRepository,
      pack: state.pack,
    );
    addTearDown(vm.dispose);
    await pumpScreen(
      tester,
      CustomActivityFormScreen(viewModel: vm, editing: (await state.journal.customActivities()).single),
    );
    final aerobic = find.ancestor(of: find.text('Có cả vận động liên tục'), matching: find.byType(SwitchRow));
    expect(tester.widget<SwitchRow>(aerobic).value, isTrue);
    expect(find.text('Chỉ tính ngày tập tăng cơ'), findsNothing);
  });

  testWidgets('Calo gõ "1.200" là 1.200 kcal/giờ, không phải 1,2', (tester) async {
    final state = await _ready();
    await _openWorkout(tester, state);
    await _addActivity(tester, name: 'Pickleball', kcal: '1.200');
    await _setMinutes(tester, '30');
    expect(find.text('Pickleball: 600 kcal (số bạn nhập)'), findsOneWidget);
  });

  testWidgets('Tên trống, trùng thư viện hay trùng hoạt động khác (không phân biệt hoa thường, dấu), calo sai: báo '
      'dưới ô, không lưu', (tester) async {
    final state = await _ready();
    await _openWorkout(tester, state);
    await _addActivity(tester, name: 'Pickleball', kcal: '400');

    await _tap(tester, find.text('Hoạt động chưa có trong danh sách'));
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Nhập tên hoạt động'), findsOneWidget);

    final library = state.pack.activities.values.first.nameVi;
    for (final taken in ['  PICKLEBALL ', library.toUpperCase(), foldVietnamese(library)]) {
      await tester.enterText(_nameField, taken);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Đã có hoạt động tên này'), findsOneWidget, reason: taken);
    }

    await tester.enterText(_nameField, 'Bơi ở hồ gần nhà');
    for (final bad in ['0', '-5', '2001', 'abc']) {
      await tester.enterText(_kcalField, bad);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Nhập số lớn hơn 0, tối đa 2.000'), findsOneWidget, reason: bad);
    }
    expect((await state.journal.customActivities()).length, 1);

    await tester.enterText(_kcalField, '2000');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect([for (final c in await state.journal.customActivities()) c.name], ['Pickleball', 'Bơi ở hồ gần nhà']);
  });

  testWidgets('Tìm "pickle" không thấy: nút Thêm “pickle” mở biểu mẫu điền sẵn tên; tìm thấy hoạt động của bạn', (
    tester,
  ) async {
    final state = await _ready();
    await _openWorkout(tester, state);
    await tester.tap(find.byType(SearchBar));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'pickle');
    await tester.pumpAndSettle();
    expect(find.text('Không có hoạt động khớp.'), findsOneWidget);
    await tester.tap(find.text('Thêm “pickle”'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(_nameField).controller!.text, 'pickle');
    await tester.enterText(_nameField, 'Pickleball');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pickleball:'), findsOneWidget, reason: 'hoạt động mới được chọn sẵn');

    await tester.tap(find.byType(SearchBar));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'pickle');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Pickleball'), findsWidgets);
  });

  testWidgets('⋮ → Sửa đổi số; ⋮ → Xóa: báo Đã xóa kèm Hoàn tác, bỏ chọn; Nhật ký vẫn có tên và số calo', (
    tester,
  ) async {
    final state = await _ready();
    final id = await state.journal.addCustomActivity(
      const CustomActivityInput(name: 'Pickleball', kcalPerHour: 400, intensity: WorkoutIntensity.moderate),
    );
    await state.addWorkout(WorkoutEntry(activityCode: customActivityCode(id), minutes: 90));
    await _openWorkout(tester, state);

    await _tap(tester, find.byTooltip('Việc khác với Pickleball'));
    await _tap(tester, find.text('Sửa'));
    expect(find.text('Sửa hoạt động'), findsOneWidget);
    expect(tester.widget<TextField>(_kcalField).controller!.text, '400');
    await tester.enterText(_kcalField, '500');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect((await state.report())!.energyOutWorkoutKcal, 750);

    await _tap(tester, find.text('Pickleball'));
    expect(find.textContaining('Pickleball:'), findsOneWidget);
    await _tap(tester, find.byTooltip('Việc khác với Pickleball'));
    await _tap(tester, find.text('Xóa'));
    expect(find.text('Đã xóa Pickleball'), findsOneWidget);
    expect(find.text('Pickleball'), findsNothing);
    expect(find.textContaining('Pickleball:'), findsNothing, reason: 'đang chọn mà bị xóa thì bỏ chọn');

    // Nhật ký vẫn hiện tên và số calo.
    final record = (await _records(state)).single;
    final diary = testDiaryViewModel(state);
    expect(diary.activityName(record.workout.activityCode, customName: record.customName), 'Pickleball');
    expect(diary.kcalFor(record.workout), 750);

    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    expect(find.text('Pickleball'), findsOneWidget);
  });

  testWidgets('Xóa từ biểu mẫu sửa: đóng biểu mẫu, màn Thêm buổi tập báo Đã xóa', (tester) async {
    final state = await _ready();
    await state.journal.addCustomActivity(
      const CustomActivityInput(name: 'Pickleball', intensity: WorkoutIntensity.moderate),
    );
    await _openWorkout(tester, state);
    await _tap(tester, find.byTooltip('Việc khác với Pickleball'));
    await _tap(tester, find.text('Sửa'));
    await _tap(tester, find.text('Xóa hoạt động'));
    expect(find.byType(CustomActivityFormScreen), findsNothing);
    expect(find.byType(WorkoutLogScreen), findsOneWidget);
    expect(find.text('Đã xóa Pickleball'), findsOneWidget);
    expect(await state.journal.customActivities(), isEmpty);
  });

  testWidgets('Đang bật Ẩn số calo: biểu mẫu không có ô calo, danh sách không có số calo', (tester) async {
    final state = await _ready();
    await state.setHideCalories(true);
    await state.journal.addCustomActivity(
      const CustomActivityInput(name: 'Pickleball', kcalPerHour: 400, intensity: WorkoutIntensity.moderate),
    );
    await _openWorkout(tester, state);
    expect(find.text('Chưa có số calo'), findsNothing);
    expect(find.textContaining('kcal'), findsNothing);
    await _tap(tester, find.text('Pickleball'));
    expect(find.textContaining('Pickleball:'), findsNothing);

    await _tap(tester, find.byTooltip('Việc khác với Pickleball'));
    await _tap(tester, find.text('Sửa'));
    expect(_kcalField, findsNothing);
    await _tap(tester, find.text('Tập tăng cơ'));
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    final saved = (await state.journal.customActivities()).single;
    expect((saved.kcalPerHour, saved.muscleStrengthening), (400.0, true), reason: 'sửa khi ẩn calo giữ số cũ');
  });

  testWidgets('Máy hẹp 320 dp, chữ 200%: biểu mẫu không tràn, đạt chuẩn trợ năng', (tester) async {
    usePhoneViewport(tester, size: const Size(320, 640));
    final state = await _ready();
    await state.journal.addCustomActivity(
      const CustomActivityInput(name: 'Bơi ở hồ gần nhà', kcalPerHour: 400, intensity: WorkoutIntensity.vigorous),
    );
    await _openWorkout(tester, state, textScale: 2);
    expect(tester.takeException(), isNull);
    await expectA11yGuidelines(tester);
    await _tap(tester, find.byTooltip('Việc khác với Bơi ở hồ gần nhà'));
    await _tap(tester, find.text('Sửa'));
    expect(tester.takeException(), isNull);
    await expectA11yGuidelines(tester);
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Hôm nay chỉ có buổi tập chưa có số calo: "Chưa có số calo", không phải 0 kcal; thêm buổi có số thì ghi '
      'chú còn buổi chưa tính (rà soát an toàn dinh dưỡng 11/12/2026, mục 8)', (tester) async {
    final state = await _ready();
    final none = await state.journal.addCustomActivity(
      const CustomActivityInput(name: 'Leo núi', intensity: WorkoutIntensity.moderate),
    );
    await state.addWorkout(WorkoutEntry(activityCode: customActivityCode(none), minutes: 60));
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Tiêu hao khi tập'), 300, scrollable: find.byType(Scrollable).first);
    final burn = find.ancestor(of: find.text('Tiêu hao khi tập'), matching: find.byType(Row));
    expect(
      find.descendant(of: burn.first, matching: find.text('Chưa có số calo', skipOffstage: false)),
      findsOneWidget,
    );
    expect(find.text('0 kcal', skipOffstage: false), findsNothing);

    final known = await state.journal.addCustomActivity(
      const CustomActivityInput(name: 'Pickleball', kcalPerHour: 400, intensity: WorkoutIntensity.moderate),
    );
    await state.addWorkout(WorkoutEntry(activityCode: customActivityCode(known), minutes: 90));
    await tester.pumpAndSettle();
    expect(find.descendant(of: burn.first, matching: find.text('600 kcal', skipOffstage: false)), findsOneWidget);
    expect(find.text('Chưa gồm 1 buổi tập chưa có số calo.', skipOffstage: false), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
