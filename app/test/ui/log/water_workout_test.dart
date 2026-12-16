// Ghi nước và Ghi buổi tập (PR 6.8a): ViewModel và màn, dùng bản giả repository. Luồng thật (nút nhanh trên Hôm nay,
// sửa và vuốt xóa trong Nhật ký) nằm ở test/eligibility_caution_water_test.dart, test/batch1_audit_fixes_test.dart.
import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/log/view_models/water_log_view_model.dart';
import 'package:wholewell/ui/log/view_models/workout_log_view_model.dart';
import 'package:wholewell/ui/log/widgets/water_log_screen.dart';
import 'package:wholewell/ui/log/widgets/workout_log_screen.dart';

import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_activity_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

final _now = DateTime(2026, 11, 29, 9, 30);

WaterLogViewModel _water(FakeJournalDayRepository repo, {DateTime? day, WaterRecord? editing}) {
  final vm = WaterLogViewModel(
    journalDay: repo,
    viewedDay: InMemoryViewedDayRepository(initialDay: day ?? _now),
    editing: editing,
  );
  addTearDown(vm.dispose);
  return vm;
}

WorkoutLogViewModel _workout(FakeJournalDayRepository repo, {WorkoutRecord? editing, SettingsData? settings}) {
  final vm = WorkoutLogViewModel(
    journalDay: repo,
    activities: FakeActivityRepository(),
    viewedDay: InMemoryViewedDayRepository(initialDay: DateTime(2026, 11, 28)),
    settings: FakeSettingsRepository(settings ?? SettingsData.empty),
    pack: testPack,
    editing: editing,
  );
  addTearDown(vm.dispose);
  return vm;
}

void main() {
  test('Ghi nước: mặc định 50 ml (đặc tả water-quick-add), chọn nhanh 50, 100, 150, 200; giờ hiện tại khi xem hôm '
      'nay, 12:00 khi xem ngày khác; ghi trả mã', () async {
    await withClock(Clock.fixed(_now), () async {
      final repo = FakeJournalDayRepository();
      final today = _water(repo);
      expect((today.initialMl, today.viewingToday), (50.0, true));
      expect(today.initialAt, DateTime(2026, 11, 29, 9, 30));
      expect(WaterLogViewModel.presets, [50.0, 100.0, 150.0, 200.0]);

      final past = _water(repo, day: DateTime(2026, 11, 27));
      expect((past.initialMl, past.viewingToday), (50.0, false));
      expect(past.initialAt, DateTime(2026, 11, 27, 12));

      await today.save.execute((ml: 500, at: DateTime(2026, 11, 29, 8)));
      expect((today.save.result! as Ok<int?>).value, 50);
      await today.undoFor(50)();
      await pumpEventQueue();
      expect(repo.writes, ['water:add:500.0@08:00', 'water:delete:50']);
      expect(WaterLogViewModel.validMl(5001), isFalse);
      expect(WaterLogViewModel.validMl(double.nan), isFalse);
    });
  });

  test('Sửa lần uống nước: lượng và giờ cũ; sửa, xóa', () async {
    final repo = FakeJournalDayRepository();
    final vm = _water(repo, editing: WaterRecord(7, DateTime(2026, 11, 28, 15, 10), 150));
    expect((vm.initialMl, vm.initialAt), (150.0, DateTime(2026, 11, 28, 15, 10)));
    await vm.save.execute((ml: 200, at: DateTime(2026, 11, 28, 15, 10)));
    expect((vm.save.result! as Ok<int?>).value, isNull);
    await vm.delete.execute();
    expect(repo.writes, ['water:update:7:200.0@15:10']);
    expect(repo.deleted, ['water:7']);
  });

  test('Buổi tập: tìm hoạt động, calo theo hồ sơ, ghi vào ngày đang xem; sửa giữ giờ bắt đầu cũ', () async {
    await withClock(Clock.fixed(_now), () async {
      final repo = FakeJournalDayRepository();
      final noProfile = _workout(repo);
      final walk = noProfile.activities('').first;
      expect(noProfile.kcal(walk, 30), isNull);
      expect([for (final a in noProfile.activities(walk.name.toUpperCase())) a.code], contains(walk.code));

      const profile = Profile(
        ageYears: 30,
        sex: Sex.male,
        heightCm: 170,
        weightKg: 70,
        activityLevel: ActivityLevel.active,
      );
      final withProfile = _workout(repo, settings: const SettingsData(profile: profile));
      expect(withProfile.kcal(walk, 30), greaterThan(0));

      await withProfile.save.execute((entry: WorkoutEntry(activityCode: walk.code, minutes: 45), replace: null));
      final edit = _workout(
        repo,
        editing: WorkoutRecord(
          3,
          DateTime(2026, 11, 20, 18, 5),
          '2026-11-20',
          WorkoutEntry(activityCode: walk.code, minutes: 30),
        ),
      );
      await edit.save.execute((entry: WorkoutEntry(activityCode: walk.code, minutes: 20), replace: null));
      expect(repo.writes, ['workout:add:${walk.code}:45.0@09:30', 'workout:update:3:${walk.code}:20.0@18:05']);
    });
  });

  test('Sửa buổi tập: calo xem trước theo cân nặng lúc ghi, không theo hồ sơ (đặc tả workout-weight)', () {
    const profile = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 66);
    const settings = SettingsData(profile: profile);
    final repo = FakeJournalDayRepository();
    final walk = _workout(repo).activities('').first;
    final met = testPack.activities[walk.code]!.met;
    final edit = _workout(
      repo,
      settings: settings,
      editing: WorkoutRecord(
        3,
        DateTime(2026, 11, 20, 18, 5),
        '2026-11-20',
        WorkoutEntry(activityCode: walk.code, minutes: 30, weightKg: 70),
      ),
    );
    expect(edit.kcal(walk, 60), closeTo(met * 70, 1e-9));
    expect(_workout(repo, settings: settings).kcal(walk, 60), closeTo(met * 66, 1e-9), reason: 'buổi mới theo hồ sơ');
  });

  testWidgets('màn Ghi nước: lượng sai báo lỗi; lưu lỗi hiện hộp thoại và giữ biểu mẫu', (tester) async {
    final repo = FakeJournalDayRepository();
    await pumpScreen(tester, WaterLogScreen(viewModel: _water(repo)));
    expect(find.text('Ghi nước'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '6000');
    await tester.tap(find.text('Lưu'));
    await tester.pump();
    expect(find.text('Nhập lượng nước từ 1 đến 5.000 ml.'), findsOneWidget);

    repo.nextWriteError = const StorageException('đầy');
    await tester.enterText(find.byType(TextField), '300');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lưu được'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
    expect(find.text('Ghi nước'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '300');
  });

  testWidgets('màn Ghi nước: "1.500" là 1.500 ml, không phải 1,5 ml (dấu chấm hàng nghìn như số app hiện)', (
    tester,
  ) async {
    final repo = FakeJournalDayRepository();
    await pumpScreen(tester, WaterLogScreen(viewModel: _water(repo)));
    await tester.enterText(find.byType(TextField), '1.500');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(repo.writes.single, startsWith('water:add:1500.0@'));
  });

  testWidgets('màn Ghi nước: giờ chưa tới thì báo dưới ô Giờ và không lưu (rà soát UX 04/12, mục 5)', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      final repo = FakeJournalDayRepository();
      await pumpScreen(tester, WaterLogScreen(viewModel: _water(repo)));

      await tester.tap(find.text('Giờ'));
      await tester.pumpAndSettle();
      await typePickedTime(tester, 23, 0);
      expect(find.text('Giờ này chưa tới.'), findsOneWidget);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(repo.writes, isEmpty);
      expect(find.text('Ghi nước'), findsOneWidget);

      await tester.tap(find.text('Giờ'));
      await tester.pumpAndSettle();
      await typePickedTime(tester, 8, 0);
      expect(find.text('Giờ này chưa tới.'), findsNothing);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(repo.writes, ['water:add:50.0@08:00'], reason: 'mặc định 50 ml');
    });
  });

  testWidgets('màn Thêm buổi tập: chưa chọn thì báo; chọn trong màn tìm rồi Lưu (ui-dong-bo)', (tester) async {
    final repo = FakeJournalDayRepository();
    final target = testPack.activities.values.last;
    await pumpScreen(tester, WorkoutLogScreen(viewModel: _workout(repo)));
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Chọn một hoạt động.'), findsOneWidget);
    expect(repo.writes, isEmpty);

    await tester.tap(find.byType(SearchBar));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'không có hoạt động này');
    await tester.pumpAndSettle();
    expect(find.text('Không có hoạt động khớp.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, target.nameVi);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, target.nameVi).last);
    await tester.pumpAndSettle();
    expect(find.text('Chọn một hoạt động.'), findsNothing);

    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(repo.writes.single, startsWith('workout:add:${target.code}:30.0@'));
  });

  testWidgets('màn Thêm buổi tập: cuộn danh sách thì ô Thời lượng và Tìm hoạt động vẫn ở trên (ui-dong-bo)', (
    tester,
  ) async {
    usePhoneViewport(tester);
    await pumpScreen(tester, WorkoutLogScreen(viewModel: _workout(FakeJournalDayRepository())));
    final field = find.widgetWithText(TextField, 'Thời lượng');
    final search = find.byType(SearchBar);
    final firstCode = tester.widget<RadioRow<String>>(find.byType(RadioRow<String>).first).value;
    final first = find.byWidgetPredicate((w) => w is RadioRow<String> && w.value == firstCode);
    final before = (tester.getRect(field), tester.getRect(search));
    expect(first.hitTestable(), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(first.hitTestable(), findsNothing, reason: 'danh sách đã cuộn');
    expect((tester.getRect(field), tester.getRect(search)), before);
    expect(field.hitTestable(), findsOneWidget);
    expect(search.hitTestable(), findsOneWidget);
    // Thanh tiêu đề và phần ghim đổi nền cùng nhau.
    final cs = Theme.of(tester.element(field)).colorScheme;
    final pinned = tester.widget<Material>(find.ancestor(of: field, matching: find.byType(Material)).first);
    expect(pinned.color, cs.surfaceContainer);
  });

  testWidgets('màn Thêm buổi tập: chỗ thấp (bàn phím mở, chữ 200%) thì phần ghim tự cuộn, không tràn', (tester) async {
    usePhoneViewport(tester, size: const Size(360, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.viewInsets = FakeViewPadding(bottom: 380 * tester.view.devicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await pumpScreen(tester, WorkoutLogScreen(viewModel: _workout(FakeJournalDayRepository())), settle: false);
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('màn Sửa buổi tập: xóa ngay không hỏi, đóng màn, Hoàn tác (ui-dong-bo)', (tester) async {
    final repo = FakeJournalDayRepository();
    final code = testPack.activities.keys.first;
    final vm = _workout(
      repo,
      editing: WorkoutRecord(
        3,
        DateTime(2026, 11, 20, 18, 5),
        '2026-11-20',
        WorkoutEntry(activityCode: code, minutes: 30),
      ),
    );
    // Mở từ một màn gốc để thông báo "Đã xóa" hiện trên màn trước sau khi đóng.
    await pumpScreen(tester, const Scaffold(), settle: false);
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(MaterialPageRoute<void>(builder: (_) => WorkoutLogScreen(viewModel: vm)));
    await tester.pumpAndSettle();
    await expectA11yGuidelines(tester);
    expect(find.text('Sửa buổi tập'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Xóa khỏi nhật ký'),
      300,
      scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa khỏi nhật ký'));
    await tester.pumpAndSettle();
    expect(find.text('Xóa buổi tập?'), findsNothing);
    expect(repo.deleted, ['workout:3']);
    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    expect(repo.restored, ['workout:3']);
  });
}
