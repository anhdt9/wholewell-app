// Rà soát UX 04/12/2026, mục 3 (số chưa nhập), 16 (màn buổi tập) và 17 (mức vận động):
// docs/specs/audit-ux-2026-12-04.md, docs/design/audit-ux-2026-12-04.md.
import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/domain/label_food_builder.dart';
import 'package:wholewell/domain/number_format.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/core/activity_icon.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/log/view_models/workout_log_view_model.dart';
import 'package:wholewell/ui/log/widgets/workout_log_screen.dart';
import 'package:wholewell/ui/me/view_models/profile_view_model.dart';
import 'package:wholewell/ui/me/widgets/profile_screen.dart';

import '../testing/fakes/fake_journal_day_repository.dart';
import '../testing/fakes/fake_onboarding_repository.dart';
import '../testing/fakes/fake_activity_repository.dart';
import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/pump_app.dart';

const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.lowActive,
);

/// 29/11/2026 lúc 09:30.
final _now = DateTime(2026, 11, 29, 9, 30);

Future<AppBootstrap> _state() async {
  final state = testApp();
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(_profile);
  addTearDown(state.dispose);
  return state;
}

/// Món tự tạo "Sữa chua nhà làm" (1 hộp) chỉ có các số [numbers].
Future<CustomFood> _custom(AppBootstrap state, Map<String, double> numbers, {String name = 'Sữa chua nhà làm'}) async {
  final id = await state.journal.saveCustomFood(
    CustomFoodInput(
      name: name,
      portionUnit: 'hộp',
      labelBasisQty: 1,
      labelBasisUnit: 'hộp',
      lines: [
        for (final e in numbers.entries)
          CustomFoodLine(
            nutrientId: e.key,
            labelAmount: e.value,
            labelUnit: switch (e.key) {
              'energyKcal' => 'kcal',
              'calcium' => 'mg',
              _ => 'g',
            },
            source: IntakeSource.food,
          ),
      ],
    ),
  );
  return (await state.journal.searchCustomFoods('')).firstWhere((c) => c.id == id);
}

Future<void> _eat(AppBootstrap state, CustomFood food) async {
  final r = await state.foodRepository.recordCustomFood(food, usedQty: 1, meal: Meal.lunch, at: state.atNow());
  expect(r, isA<Ok<Object?>>());
}

const _complete = {'energyKcal': 120.0, 'protein': 6.0, 'fat': 4.0, 'carbohydrate': 15.0};

WorkoutLogViewModel _workoutVm(
  FakeJournalDayRepository repo, {
  WorkoutRecord? editing,
  SettingsData settings = const SettingsData(profile: _profile),
  DateTime? day,
}) {
  final vm = WorkoutLogViewModel(
    journalDay: repo,
    activities: FakeActivityRepository(),
    viewedDay: InMemoryViewedDayRepository(initialDay: day ?? _now),
    settings: FakeSettingsRepository(settings),
    pack: testPack,
    editing: editing,
  );
  addTearDown(vm.dispose);
  return vm;
}

List<Activity> get _acts => testPack.activities.values.toList();

String _name(Activity a) => activityLabel(a.nameVi);

int _kcal(Activity a, double minutes) =>
    workoutKcal(testPack, _profile, WorkoutEntry(activityCode: a.code, minutes: minutes)).round();

List<String> _radioCodes(WidgetTester tester) => [
  for (final t in tester.widgetList<RadioRow<String>>(find.byType(RadioRow<String>))) t.value,
];

Finder _radio(Activity a) => find.byWidgetPredicate((w) => w is RadioRow<String> && w.value == a.code);

Finder get _anyMet => find.textContaining('MET');

/// Lời thường thay chữ MET khi không có calo (rà soát UX 09/12/2026, U6).
String _effort(String met) => 'gắng sức gấp $met lần lúc ngồi yên';

ProfileViewModel _profileVm(FakeJournalDayRepository repo, FakeSettingsRepository settings) {
  final vm = ProfileViewModel(
    settings: settings,
    journalDay: repo,
    onboarding: FakeOnboardingRepository(),
    pack: testPack,
  );
  addTearDown(vm.dispose);
  return vm;
}

List<WorkoutEntry> _walk(double minutes) => [WorkoutEntry(activityCode: '17200', minutes: minutes, day: '2026-11-28')];

Finder get _suggestion => find.textContaining('Gợi ý từ 7 ngày qua');

void main() {
  group('mục 3: số chưa nhập', () {
    test(
      'bộ dựng món nhãn giữ số 0 đã gõ cho năng lượng, đạm, béo, carb; ô khác bằng 0 hay trống thì không có dòng',
      () {
        final built = LabelFoodBuilder.build(
          LabelFoodDraft(
            name: 'Nước lọc có ga',
            meal: Meal.lunch,
            at: _now,
            labelBasisQty: 100,
            labelBasisUnit: 'ml',
            usedQty: 100,
            energyKcal: 0,
            proteinG: 0,
            fatG: 0,
            carbG: 0,
            fiberG: 0,
            sodiumMg: 0,
          ),
          pack: testPack,
        );
        const four = ['energyKcal', 'protein', 'fat', 'carbohydrate'];
        expect(built.entryInput.lines.map((l) => l.nutrientId), four);
        expect(built.customFoodInput.lines.map((l) => l.nutrientId), four);
      },
    );

    testWidgets('khẩu phần của món chỉ có canxi: ghi "chưa rõ", không hiện 0', (tester) async {
      final state = await _state();
      final food = await _custom(state, {'calcium': 300});
      await pumpApp(tester, state, testPortionScreen(state, custom: food, initialMeal: Meal.snack, initialAt: _now));
      expect(find.text('Năng lượng: chưa rõ'), findsOneWidget);
      expect(find.text('Đạm chưa rõ · Béo chưa rõ · Carb chưa rõ'), findsOneWidget);
    });

    testWidgets('khẩu phần của món nhập một phần: số đã nhập hiện, số còn lại "chưa rõ"; số 0 đã gõ hiện 0', (
      tester,
    ) async {
      final state = await _state();
      final partial = await _custom(state, {'energyKcal': 120, 'protein': 6});
      await pumpApp(tester, state, testPortionScreen(state, custom: partial, initialMeal: Meal.snack, initialAt: _now));
      expect(find.text('Khoảng 120 kcal'), findsOneWidget);
      expect(find.text('Đạm 6 g · Béo chưa rõ · Carb chưa rõ'), findsOneWidget);

      final zero = await _custom(state, {'energyKcal': 0, 'protein': 0, 'fat': 0, 'carbohydrate': 0}, name: 'Trà');
      await tester.pumpWidget(const SizedBox());
      await pumpApp(tester, state, testPortionScreen(state, custom: zero, initialMeal: Meal.snack, initialAt: _now));
      expect(find.text('Khoảng 0 kcal'), findsOneWidget);
      expect(find.text('Đạm 0 g · Béo 0 g · Carb 0 g'), findsOneWidget);
    });

    testWidgets('khẩu phần khi ẩn calo: không có dòng năng lượng, đạm béo carb vẫn ghi "chưa rõ"', (tester) async {
      final state = await _state();
      await state.setHideCalories(true);
      final food = await _custom(state, {'calcium': 300});
      await pumpApp(tester, state, testPortionScreen(state, custom: food, initialMeal: Meal.snack, initialAt: _now));
      expect(find.text('Năng lượng: chưa rõ'), findsNothing);
      expect(find.text('Đạm chưa rõ · Béo chưa rõ · Carb chưa rõ'), findsOneWidget);
    });

    testWidgets('sửa món chưa nhập năng lượng: "Năng lượng: chưa rõ"', (tester) async {
      final state = await _state();
      await _eat(state, await _custom(state, {'calcium': 300}));
      final entry = (await state.dayData()).foods.single;
      await pumpApp(tester, state, testEditFoodScreen(state, entry));
      expect(find.text('Năng lượng: chưa rõ'), findsOneWidget);
      expect(find.textContaining('kcal'), findsNothing);
    });

    testWidgets('Hôm nay: không đánh giá tỷ lệ và nói lý do; năng lượng ghi rõ còn thiếu món nào', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 2400));
      final state = await _state();
      await _eat(state, await _custom(state, {'energyKcal': 120, 'protein': 6}));
      await _eat(state, await _custom(state, {'calcium': 300}, name: 'Viên sữa'));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      expect(find.text('Chưa gồm năng lượng của 1 món chưa nhập.'), findsOneWidget);
      expect(find.text('Chưa đánh giá tỷ lệ: 2 món chưa nhập đủ đạm, béo, carb.'), findsOneWidget);
      expect(find.text('Thấp hơn'), findsNothing);
      expect(find.text('Cao hơn'), findsNothing);
    });

    testWidgets('Hôm nay khi ẩn calo: không có dòng năng lượng, vẫn nói lý do không đánh giá tỷ lệ', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 2400));
      final state = await _state();
      await state.setHideCalories(true);
      await _eat(state, await _custom(state, {'calcium': 300}));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      expect(find.textContaining('Chưa gồm năng lượng'), findsNothing);
      expect(find.text('Chưa đánh giá tỷ lệ: 1 món chưa nhập đủ đạm, béo, carb.'), findsOneWidget);
    });

    testWidgets('Hôm nay chỉ có món đủ số: tỷ lệ như thường', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 2400));
      final state = await _state();
      await _eat(state, await _custom(state, _complete));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      expect(find.textContaining('Chưa gồm năng lượng'), findsNothing);
      expect(find.textContaining('Chưa đánh giá tỷ lệ'), findsNothing);
      // Bảng ("Đạm") hoặc, khi cả ba trong khoảng, hàng chú thích ("Đạm 20%"; đặc tả today-compact, phần 3).
      expect(find.textContaining(RegExp(r'^Đạm')), findsWidgets);
    });
  });

  group('mục 16: màn buổi tập', () {
    testWidgets('Thêm: "Gần đây" ở đầu, mới nhất trước, không lặp bên dưới', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 6000));
      final recent = [_acts[3], _acts[1]];
      final repo = FakeJournalDayRepository()..recentActivities = [for (final a in recent) a.code];
      await pumpScreen(tester, WorkoutLogScreen(viewModel: _workoutVm(repo)));
      expect(find.text('Gần đây'), findsOneWidget);
      expect(find.text('Hoạt động khác'), findsOneWidget);
      final codes = _radioCodes(tester);
      expect(codes.take(2), [for (final a in recent) a.code]);
      expect(codes.toSet().length, codes.length, reason: 'không dòng nào lặp');
      expect(tester.getTopLeft(_radio(recent.last)).dy, lessThan(tester.getTopLeft(find.text('Hoạt động khác')).dy));
    });

    testWidgets('Thêm: chưa ghi buổi nào thì không có nhóm Gần đây; danh sách gần đây không đổi khi đang xem', (
      tester,
    ) async {
      final repo = FakeJournalDayRepository();
      await pumpScreen(tester, WorkoutLogScreen(viewModel: _workoutVm(repo)));
      expect(find.text('Gần đây'), findsNothing);
      // Nhóm "Hoạt động của bạn" luôn hiện (thiết kế custom-activity), nên còn tiêu đề "Hoạt động khác".
      expect(find.text('Hoạt động của bạn'), findsOneWidget);
      expect(find.text('Hoạt động khác'), findsOneWidget);
      repo.setRecentActivities([_acts[5].code]);
      await tester.pumpAndSettle();
      expect(find.text('Gần đây'), findsNothing);
    });

    testWidgets('Thêm: danh sách gần đây chưa đọc xong thì chờ, không chèn sau', (tester) async {
      final repo = FakeJournalDayRepository()
        ..recentActivities = [_acts[2].code]
        ..recentActivitiesLoading = true;
      await pumpScreen(tester, WorkoutLogScreen(viewModel: _workoutVm(repo)), settle: false);
      await tester.pump();
      expect(find.byType(RadioRow<String>), findsNothing);
      repo.finishRecentActivitiesLoading();
      await tester.pumpAndSettle();
      expect(find.text('Gần đây'), findsOneWidget);
      expect(_radioCodes(tester).first, _acts[2].code);
    });

    testWidgets(
      'dòng danh sách chỉ có calo theo số phút; hoạt động đang chọn hiện calo, chưa có calo thì nói mức gắng sức',
      (tester) async {
        final a = _acts.first;
        await pumpScreen(tester, WorkoutLogScreen(viewModel: _workoutVm(FakeJournalDayRepository())));
        expect(find.descendant(of: _radio(a), matching: find.text('${_kcal(a, 30)} kcal')), findsOneWidget);
        expect(_anyMet, findsNothing);

        await tester.enterText(find.widgetWithText(TextField, 'Thời lượng'), '60');
        await tester.pumpAndSettle();
        expect(find.descendant(of: _radio(a), matching: find.text('${_kcal(a, 60)} kcal')), findsOneWidget);

        await tester.tap(_radio(a));
        await tester.pumpAndSettle();
        expect(find.text('${_name(a)}: khoảng ${_kcal(a, 60)} kcal'), findsOneWidget);
        expect(_anyMet, findsNothing, reason: 'không hiện chữ MET');

        await tester.enterText(find.widgetWithText(TextField, 'Thời lượng'), '');
        await tester.pumpAndSettle();
        expect(find.textContaining('kcal'), findsNothing);
        expect(find.text('${_name(a)}: ${_effort(fmt(a.met))}'), findsOneWidget);
      },
    );

    testWidgets('ẩn calo: dòng danh sách không có phụ đề, hoạt động đang chọn chỉ còn mức gắng sức', (tester) async {
      final a = _acts.first;
      final vm = _workoutVm(
        FakeJournalDayRepository(),
        settings: const SettingsData(profile: _profile, hideCalories: true),
      );
      await pumpScreen(tester, WorkoutLogScreen(viewModel: vm));
      expect(tester.widget<RadioRow<String>>(_radio(a)).subtitle, isNull);
      await tester.tap(_radio(a));
      await tester.pumpAndSettle();
      expect(find.text('${_name(a)}: ${_effort(fmt(a.met))}'), findsOneWidget);
      expect(find.textContaining('kcal'), findsNothing);
    });

    testWidgets('Thêm: giờ mặc định là giờ hiện tại trên ngày đang xem; giờ chưa tới không lưu', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        final repo = FakeJournalDayRepository();
        await pumpScreen(tester, WorkoutLogScreen(viewModel: _workoutVm(repo)));
        expect(find.widgetWithText(ListTile, '09:30'), findsOneWidget);
        await tester.tap(_radio(_acts.first));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Giờ'));
        await tester.pumpAndSettle();
        await typePickedTime(tester, 10, 0);
        expect(find.text('Giờ này chưa tới.'), findsOneWidget);
        await tester.tap(find.text('Lưu'));
        await tester.pumpAndSettle();
        expect(repo.writes, isEmpty);

        await tester.tap(find.text('Giờ'));
        await tester.pumpAndSettle();
        await typePickedTime(tester, 7, 15);
        expect(find.text('Giờ này chưa tới.'), findsNothing);
        await tester.tap(find.text('Lưu'));
        await tester.pumpAndSettle();
        expect(repo.writes, ['workout:add:${_acts.first.code}:30.0@07:15']);
      });
    });

    WorkoutRecord record(DateTime at) =>
        WorkoutRecord(3, at, dayKey(at), WorkoutEntry(activityCode: _acts.first.code, minutes: 30));

    testWidgets('Sửa: biểu mẫu ngắn, thấy hoạt động đang chọn cả khi ẩn calo, "Xóa khỏi nhật ký" thấy ngay', (
      tester,
    ) async {
      usePhoneViewport(tester);
      final vm = _workoutVm(
        FakeJournalDayRepository(),
        editing: record(DateTime(2026, 11, 20, 18, 5)),
        settings: const SettingsData(profile: _profile, hideCalories: true),
      );
      await pumpScreen(tester, WorkoutLogScreen(viewModel: vm));
      expect(find.byType(RadioRow<String>), findsNothing);
      expect(find.widgetWithText(ListTile, _name(_acts.first)), findsOneWidget);
      expect(find.text('Hoạt động'), findsOneWidget);
      expect(find.widgetWithText(ListTile, '18:05'), findsOneWidget);
      expect(find.text('Gắng sức gấp ${fmt(_acts.first.met)} lần lúc ngồi yên'), findsOneWidget);
      expect(find.textContaining('kcal'), findsNothing);
      expect(find.text('Xóa khỏi nhật ký').hitTestable(), findsOneWidget);
    });

    testWidgets('Sửa: đổi hoạt động trong màn tìm, phút, giờ rồi Lưu', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        final other = _acts[4];
        final repo = FakeJournalDayRepository()..recentActivities = [other.code, _acts.first.code];
        final vm = _workoutVm(repo, editing: record(DateTime(2026, 11, 20, 18, 5)));
        await pumpScreen(tester, WorkoutLogScreen(viewModel: vm));
        expect(find.text('Khoảng ${_kcal(_acts.first, 30)} kcal'), findsOneWidget);

        await tester.tap(find.text('Hoạt động'));
        await tester.pumpAndSettle();
        expect(find.text('Gần đây'), findsOneWidget);
        expect(find.text('Hoạt động khác'), findsOneWidget);
        expect(find.widgetWithIcon(ListTile, AppIcons.check), findsOneWidget);
        await tester.enterText(find.byType(TextField).last, 'không có hoạt động này');
        await tester.pumpAndSettle();
        expect(find.text('Không có hoạt động khớp.'), findsOneWidget);
        await tester.enterText(find.byType(TextField).last, other.nameVi);
        await tester.pumpAndSettle();
        expect(find.text('Gần đây'), findsNothing, reason: 'đang gõ: một danh sách');
        await tester.tap(find.widgetWithText(ListTile, _name(other)).last);
        await tester.pumpAndSettle();

        await tester.enterText(find.widgetWithText(TextField, 'Thời lượng'), '45');
        await tester.tap(find.text('Giờ'));
        await tester.pumpAndSettle();
        await typePickedTime(tester, 7, 15);
        expect(find.text('Khoảng ${_kcal(other, 45)} kcal'), findsOneWidget);
        await tester.tap(find.text('Lưu'));
        await tester.pumpAndSettle();
        expect(repo.writes, ['workout:update:3:${other.code}:45.0@07:15']);
      });
    });

    testWidgets('Sửa: đổi giờ rồi đóng thì hỏi "Bỏ thay đổi?"; giờ chưa tới không lưu', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        final repo = FakeJournalDayRepository();
        final vm = _workoutVm(repo, editing: record(DateTime(2026, 11, 29, 8, 0)));
        await pumpScreen(tester, const Scaffold(), settle: false);
        tester
            .state<NavigatorState>(find.byType(Navigator))
            .push(MaterialPageRoute<void>(builder: (_) => WorkoutLogScreen(viewModel: vm)));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Giờ'));
        await tester.pumpAndSettle();
        await typePickedTime(tester, 11, 0);
        expect(find.text('Giờ này chưa tới.'), findsOneWidget);
        await tester.tap(find.text('Lưu'));
        await tester.pumpAndSettle();
        expect(repo.writes, isEmpty);

        await closeDialog(tester);
        await tester.pumpAndSettle();
        expect(find.text('Bỏ thay đổi?'), findsOneWidget);
      });
    });

    testWidgets('nhật ký thật: buổi vừa ghi hiện ở "Gần đây" khi mở lại màn', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 6000));
      final state = await _state();
      await state.addWorkout(WorkoutEntry(activityCode: _acts[6].code, minutes: 20));
      await pumpApp(tester, state, testWorkoutLogScreen(state));
      expect(find.text('Gần đây'), findsOneWidget);
      expect(_radioCodes(tester).first, _acts[6].code);
    });
  });

  group('mục 17: mức vận động', () {
    testWidgets('Hồ sơ: bốn mức kèm mô tả từ ngưỡng trong gói và câu chung', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 1800));
      final vm = _profileVm(FakeJournalDayRepository(), FakeSettingsRepository(const SettingsData(profile: _profile)));
      await pumpScreen(tester, ProfileScreen(viewModel: vm));
      expect(find.byType(RadioRow<ActivityLevel>), findsNWidgets(4));
      for (final text in [
        'Dưới 30 phút vận động vừa mỗi ngày',
        '30–59 phút vận động vừa mỗi ngày',
        '60–119 phút vận động vừa mỗi ngày',
        'Từ 120 phút vận động vừa mỗi ngày',
        'Phút vận động mạnh tính gấp đôi. Đây là cách ước lượng của WholeWell.',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    for (final (name, workouts, days, text) in [
      ('3/7 ngày có ghi: không gợi ý', _walk(210), 3, null),
      (
        '4/7 ngày có ghi và một buổi tập: gợi ý kèm số buổi và phút',
        _walk(210),
        4,
        'Gợi ý từ 7 ngày qua (1 buổi, trung bình 30 phút vận động vừa mỗi ngày): Vận động nhẹ.',
      ),
      ('7 ngày có ghi, không buổi tập: không gợi ý', <WorkoutEntry>[], 7, null),
    ]) {
      testWidgets('Hồ sơ, $name', (tester) async {
        usePhoneViewport(tester, size: const Size(400, 1800));
        final repo = FakeJournalDayRepository()..activityWeek = (workouts: workouts, loggedDays: days);
        final vm = _profileVm(repo, FakeSettingsRepository(const SettingsData(profile: _profile)));
        await pumpScreen(tester, ProfileScreen(viewModel: vm));
        expect(_suggestion, text == null ? findsNothing : findsOneWidget);
        if (text != null) expect(find.text(text), findsOneWidget);
      });
    }

    testWidgets('Hồ sơ đang xem ngày cũ: gợi ý vẫn tính 7 ngày tới hôm nay', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 1800));
      final state = await _state();
      final today = clock.now();
      DateTime ago(int days) => DateTime(today.year, today.month, today.day - days, 0, 1);
      await state.journal.addWorkout(ago(1), const WorkoutEntry(activityCode: '17200', minutes: 210));
      for (var i = 2; i <= 4; i++) {
        await state.journal.addWater(ago(i), 200);
      }
      // Ngoài 7 ngày: không tính.
      await state.journal.addWorkout(ago(9), const WorkoutEntry(activityCode: '17200', minutes: 600));
      await state.setDay(ago(20));
      await pumpApp(tester, state, testProfileScreen(state));
      expect(
        find.text('Gợi ý từ 7 ngày qua (1 buổi, trung bình 30 phút vận động vừa mỗi ngày): Vận động nhẹ.'),
        findsOneWidget,
      );
    });

    testWidgets('Hồ sơ: chọn mức rồi Lưu thì lưu đúng mức', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 1800));
      final state = await _state();
      await pumpApp(tester, state, testProfileScreen(state));
      await tester.tap(find.text('Vận động nhiều'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect((await state.profile())!.activityLevel, ActivityLevel.veryActive);
    });
  });
}
