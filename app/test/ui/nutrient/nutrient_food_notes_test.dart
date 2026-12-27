// Chi tiết chất: ghi chú về số liệu món ăn chưa đầy đủ, giới hạn của niacin, 5-MTHF ghi theo µg, số ngày có món ăn
// (đặc tả và thiết kế kiem-toan-dinh-duong-quyet-dinh, mục 3, 4, 6, 7).
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
// Test dựng dữ liệu nhật ký giả: cần `intakeItemsFor` (chỉ có trong journal_db.dart).
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/journal_day_repository.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/domain/supplement_ingredient_helper.dart';
import 'package:wholewell/ui/nutrient/view_models/nutrient_detail_view_model.dart';
import 'package:wholewell/ui/nutrient/widgets/nutrient_detail_screen.dart';

import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

final _day = DateTime(2026, 12, 27);
const _profile = Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65);

const _niacinNote = 'Chưa gồm phần cơ thể tự tạo từ chất đạm, nên lượng thật có thể cao hơn.';
const _fattyAcidNote = 'Một số món chỉ có số gộp của nhóm axit béo này, nên lượng thật có thể thấp hơn.';
const _methylNote = 'Nhãn không ghi µg\u00a0DFE, nên 5-MTHF được tính như axit folic.';

FoodEntry _food(DateTime day, String nutrientId, double amount) => FoodEntry(
  id: day.day,
  at: DateTime(day.year, day.month, day.day, 12),
  day: dayKey(day),
  meal: Meal.lunch,
  name: 'Món',
  foodRef: 'usda:1',
  portionUnit: 'g',
  portionQty: 100,
  labelBasisQty: null,
  labelBasisUnit: null,
  addedSugarKnown: true,
  packVersion: testPack.version,
  lines: [
    IntakeLine(nutrientId: nutrientId, source: IntakeSource.food, amounts: {nutrientId: amount}),
  ],
);

DoseEntry _dose(DateTime day, List<IntakeLine> lines) => DoseEntry(
  id: 100 + day.day,
  at: DateTime(day.year, day.month, day.day, 8),
  day: dayKey(day),
  productId: 1,
  name: 'Viên',
  kind: DoseKind.oneOff,
  servings: 1,
  packVersion: testPack.version,
  lines: lines,
  deductions: const [],
);

IntakeLine _supp(String id, double amount) =>
    IntakeLine(nutrientId: id, source: IntakeSource.supplement, amounts: {id: amount});

/// Dòng folate của viên như app đổi từ nhãn.
IntakeLine _folate(String labelForm, double amount, LabelUnit unit, {String form = NutrientForm.unknown}) {
  final c = SupplementIngredientHelper.convertLine(
    testPack,
    nutrientId: 'folate',
    form: form,
    amount: amount,
    unit: unit,
    isCompound: false,
  );
  return IntakeLine(
    nutrientId: 'folate',
    source: IntakeSource.supplement,
    form: form,
    labelAmount: amount,
    labelUnit: unit == LabelUnit.ug ? 'ug' : 'ug_DFE',
    labelForm: labelForm,
    uncertain: c.uncertain,
    amounts: c.amounts,
  );
}

typedef _DayInput = ({int daysBefore, List<FoodEntry> foods, List<DoseEntry> doses});

NutrientDetailViewModel _vm(String id, List<_DayInput> days) {
  final journal = FakeJournalDayRepository();
  final byDay = {for (final d in days) d.daysBefore: d};
  for (final d in days) {
    journal.setIntake(
      _day.subtract(Duration(days: d.daysBefore)),
      foods: d.foods,
      doses: d.doses,
      items: intakeItemsFor(d.foods, d.doses),
    );
  }
  List<IntakeItem> items(int before) =>
      intakeItemsFor(byDay[before]?.foods ?? const [], byDay[before]?.doses ?? const []);
  journal.setDay(
    _day,
    DayJournalData(
      foods: byDay[0]?.foods ?? const [],
      doses: byDay[0]?.doses ?? const [],
      workouts: const [],
      last7: [
        for (var i = 6; i >= 0; i--)
          if (items(i).isNotEmpty) items(i),
      ],
      window7Days: [for (var i = 6; i >= 0; i--) (day: _day.subtract(Duration(days: i)), items: items(i))],
      workouts7: const [],
    ),
  );
  final vm = NutrientDetailViewModel(
    nutrientId: id,
    settings: FakeSettingsRepository(const SettingsData(profile: _profile)),
    journalDay: journal,
    viewedDay: InMemoryViewedDayRepository(initialDay: _day),
    pack: testPack,
  );
  addTearDown(vm.dispose);
  return vm;
}

Future<void> _show(WidgetTester tester, NutrientDetailViewModel vm, {NutrientDetailMode? mode}) async {
  usePhoneViewport(tester, size: const Size(412, 2600));
  await pumpScreen(tester, NutrientDetailScreen(key: UniqueKey(), viewModel: vm));
  if (mode == null) return;
  // Đổi chế độ bằng nút chọn, như người dùng (cột biểu đồ 30 ngày hẹp hơn vùng chạm chuẩn, đã duyệt ở
  // nutrient-history-30d).
  await tester.tap(find.text(mode == NutrientDetailMode.sevenDays ? '7 ngày' : '30 ngày'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('niacin, ALA, omega-6: ghi chú về số liệu món ăn chỉ khi khoảng đang xem có món', (tester) async {
    for (final (id, note) in [('niacin', _niacinNote), ('ala', _fattyAcidNote), ('linoleic', _fattyAcidNote)]) {
      await _show(
        tester,
        _vm(id, [
          (daysBefore: 0, foods: [_food(_day, id, 5)], doses: const []),
        ]),
      );
      expect(find.text(note), findsOneWidget, reason: '$id có món');

      final yesterday = _day.subtract(const Duration(days: 1));
      final pillToday = [
        (daysBefore: 1, foods: [_food(yesterday, id, 5)], doses: const <DoseEntry>[]),
        (
          daysBefore: 0,
          foods: const <FoodEntry>[],
          doses: [
            _dose(_day, [_supp(id, 5)]),
          ],
        ),
      ];
      await _show(tester, _vm(id, pillToday));
      expect(find.text(note), findsNothing, reason: '$id hôm nay chỉ có viên');
      for (final mode in [NutrientDetailMode.sevenDays, NutrientDetailMode.thirtyDays]) {
        await _show(tester, _vm(id, pillToday), mode: mode);
        expect(find.text(note), findsOneWidget, reason: '$id $mode có món hôm qua');
      }
    }
    await _show(
      tester,
      _vm('zinc', [
        (daysBefore: 0, foods: [_food(_day, 'zinc', 5)], doses: const []),
      ]),
    );
    expect(find.text(_niacinNote), findsNothing);
    expect(find.text(_fattyAcidNote), findsNothing);
  });

  testWidgets('giới hạn của niacin nói món thư viện không tách phần thêm vào; vitamin E không có câu này', (
    tester,
  ) async {
    final note = find.textContaining('Món trong thư viện không tách phần niacin thêm vào');
    await _show(tester, _vm('niacin', const []));
    expect(note, findsOneWidget);
    await _show(tester, _vm('vitE', const []));
    expect(note, findsNothing);
    expect(find.textContaining('dạng tổng hợp'), findsNothing);
  });

  testWidgets('7 và 30 ngày: ghi số ngày có món ăn khi ít hơn số ngày có ghi', (tester) async {
    final d1 = _day.subtract(const Duration(days: 1));
    final d2 = _day.subtract(const Duration(days: 2));
    final mixed = [
      (daysBefore: 2, foods: [_food(d2, 'zinc', 9)], doses: const <DoseEntry>[]),
      (
        daysBefore: 1,
        foods: const <FoodEntry>[],
        doses: [
          _dose(d1, [_supp('zinc', 5)]),
        ],
      ),
      (
        daysBefore: 0,
        foods: const <FoodEntry>[],
        doses: [
          _dose(_day, [_supp('zinc', 5)]),
        ],
      ),
    ];
    const line = 'Có món ăn: 1\u00a0ngày.';
    await _show(tester, _vm('zinc', mixed));
    expect(find.text(line), findsNothing, reason: 'một ngày thì không có trung bình');
    for (final mode in [NutrientDetailMode.sevenDays, NutrientDetailMode.thirtyDays]) {
      await _show(tester, _vm('zinc', mixed), mode: mode);
      expect(find.text(line), findsOneWidget, reason: '$mode');
      await _show(tester, _vm('zinc', [mixed.first]), mode: mode);
      expect(find.textContaining('Có món ăn'), findsNothing, reason: '$mode, ngày nào cũng có món');
    }
  });

  testWidgets(
    'folate: viên ghi 5-MTHF theo µg có câu vì sao tính như axit folic; ghi µg DFE hay axit folic thì không',
    (tester) async {
      Future<void> show(IntakeLine line) => _show(
        tester,
        _vm('folate', [
          (
            daysBefore: 0,
            foods: const [],
            doses: [
              _dose(_day, [line]),
            ],
          ),
        ]),
      );
      await show(_folate('L-Methylfolate Calcium', 400, LabelUnit.ug));
      expect(find.text(_methylNote), findsOneWidget);
      await show(_folate('L-Methylfolate', 680, LabelUnit.ugDfe, form: NutrientForm.naturalFolate));
      expect(find.text(_methylNote), findsNothing);
      await show(_folate('Folic Acid', 400, LabelUnit.ug, form: NutrientForm.folicAcid));
      expect(find.text(_methylNote), findsNothing);
    },
  );

  testWidgets('vitamin B2: FMN, FAD làm nổi bật mà không gọi là dạng hoạt động, kể cả nhãn trợ năng', (tester) async {
    await _show(tester, _vm('riboflavin', const []));
    await tester.scrollUntilVisible(find.text('Dạng được làm nổi bật'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.text('Dạng hoạt động'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('dạng hoạt động', caseSensitive: false)), findsNothing);
    expect(_vm('riboflavin', const []).highlightForms, hasLength(2));
  });
}
