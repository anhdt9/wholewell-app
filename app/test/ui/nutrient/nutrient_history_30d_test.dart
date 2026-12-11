// Lịch sử 30 ngày ở Chi tiết chất (đặc tả nutrient-history-30d): use case, ViewModel và màn, dùng bản giả repository.
import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart' show DailyBarChart;
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
// Test dựng dữ liệu nhật ký giả: cần `intakeItemsFor` (chỉ có trong journal_db.dart).
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/journal_day_repository.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/domain/use_cases/nutrient_history_use_case.dart';
import 'package:wholewell/ui/nutrient/view_models/nutrient_detail_view_model.dart';
import 'package:wholewell/ui/nutrient/widgets/nutrient_detail_screen.dart';

import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

final _end = DateTime(2026, 12, 15);
const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.active,
);

var _nextId = 1;

String _key(DateTime d) => dayKey(d);

DoseEntry _magnesiumDose(DateTime day, double mg) => DoseEntry(
  id: _nextId++,
  at: DateTime(day.year, day.month, day.day, 8),
  day: _key(day),
  productId: 1,
  name: 'Magie Citrat',
  kind: DoseKind.oneOff,
  servings: 1,
  packVersion: testPack.version,
  lines: [
    IntakeLine(
      nutrientId: 'magnesium',
      source: IntakeSource.supplement,
      form: 'magnesium_citrate',
      amounts: {'magnesium': mg},
    ),
  ],
  deductions: const [],
);

FoodEntry _magnesiumFood(DateTime day, double mg) => FoodEntry(
  id: _nextId++,
  at: DateTime(day.year, day.month, day.day, 12),
  day: _key(day),
  meal: Meal.lunch,
  name: 'Hạt bí',
  foodRef: null,
  portionUnit: 'g',
  portionQty: 100,
  labelBasisQty: null,
  labelBasisUnit: null,
  addedSugarKnown: true,
  packVersion: testPack.version,
  lines: [
    IntakeLine(nutrientId: 'magnesium', source: IntakeSource.food, amounts: {'magnesium': mg}),
  ],
);

/// Đặt món và lần uống của [day] vào bản giả.
void _put(
  FakeJournalDayRepository journal,
  DateTime day, {
  List<FoodEntry> foods = const [],
  List<DoseEntry> doses = const [],
}) {
  journal.setIntake(day, foods: foods, doses: doses, items: intakeItemsFor(foods, doses));
}

/// 12 ngày có ghi trong 30 ngày tới 15/12: ngày 3/12 uống 400 mg (vượt giới hạn 350 mg chỉ tính bổ sung); ngày 5/12
/// ăn 500 mg và uống 100 mg (không vượt); các ngày khác ăn 200 mg.
FakeJournalDayRepository _twelveDays() {
  final journal = FakeJournalDayRepository();
  _put(journal, DateTime(2026, 12, 3), doses: [_magnesiumDose(DateTime(2026, 12, 3), 400)]);
  _put(
    journal,
    DateTime(2026, 12, 5),
    foods: [_magnesiumFood(DateTime(2026, 12, 5), 500)],
    doses: [_magnesiumDose(DateTime(2026, 12, 5), 100)],
  );
  for (final d in [20, 22, 24, 26, 28, 30]) {
    _put(journal, DateTime(2026, 11, d), foods: [_magnesiumFood(DateTime(2026, 11, d), 200)]);
  }
  for (final d in [7, 9, 11, 15]) {
    _put(journal, DateTime(2026, 12, d), foods: [_magnesiumFood(DateTime(2026, 12, d), 200)]);
  }
  return journal;
}

NutrientDetailViewModel _vm(
  FakeJournalDayRepository journal, {
  SettingsData settings = const SettingsData(profile: _profile),
}) {
  final vm = NutrientDetailViewModel(
    nutrientId: 'magnesium',
    settings: FakeSettingsRepository(settings),
    journalDay: journal,
    viewedDay: InMemoryViewedDayRepository(initialDay: _end),
    pack: testPack,
  );
  addTearDown(vm.dispose);
  return vm;
}

void main() {
  group('use case', () {
    test('12 ngày có ghi: trung bình khớp averageReport, ngày không ghi không làm giảm, cửa sổ 16/11–15/12', () async {
      final journal = _twelveDays();
      final window = (await journal.readIntakeWindow(_end, nutrientHistoryDays)) as Ok<List<DayIntake>>;
      final days = [for (final d in window.value) (day: d.day, items: d.items)];
      final h = NutrientHistoryUseCase(testPack).build(_profile, 'magnesium', days);

      expect(h.days, hasLength(30));
      expect((h.days.first.day, h.days.last.day), (DateTime(2026, 11, 16), _end));
      expect(h.loggedDays, 12);
      final logged = [
        for (final d in days)
          if (d.items.isNotEmpty) d.items,
      ];
      final expected = averageReport(
        testPack,
        _profile,
        logged,
      ).nutrients.firstWhere((n) => n.nutrientId == 'magnesium');
      expect(h.average!.totalAmount, closeTo(expected.totalAmount, 1e-9));
      expect(h.average!.totalAmount, closeTo((400 + 600 + 200 * 10) / 12, 1e-9));
      expect(h.days.where((d) => !d.logged).every((d) => d.total == 0), isTrue);
    });

    test('ngày vượt: theo cờ trong ngày của engine; magie chỉ tính bổ sung nên ngày ăn nhiều không vượt', () async {
      final journal = _twelveDays();
      final window = (await journal.readIntakeWindow(_end, nutrientHistoryDays)) as Ok<List<DayIntake>>;
      final days = [for (final d in window.value) (day: d.day, items: d.items)];
      final h = NutrientHistoryUseCase(testPack).build(_profile, 'magnesium', days);

      expect([for (final d in h.overUlDays) d.day], [DateTime(2026, 12, 3)]);
      final over = h.overUlDays.single;
      expect((over.overUl!.amount, over.overUl!.ul), (400.0, 350.0));
      final dec5 = h.days.firstWhere((d) => d.day == DateTime(2026, 12, 5));
      expect(
        (dec5.total, dec5.fromSupplement, dec5.fromFood, dec5.ulAmount, dec5.overUl),
        (600.0, 100.0, 500.0, 100.0, null),
      );
      for (final d in h.days) {
        final flags = d.logged
            ? checkUlDay(
                testPack,
                _profile,
                days.firstWhere((x) => x.day == d.day).items,
              ).where((f) => f.nutrientId == 'magnesium')
            : const <UlFlag>[];
        expect(d.overUl != null, flags.isNotEmpty, reason: '${d.day}');
      }
    });

    test('không có ngày nào có ghi: không có trung bình, không có ngày vượt', () {
      final days = [for (var i = 29; i >= 0; i--) (day: _end.subtract(Duration(days: i)), items: const <IntakeItem>[])];
      final h = NutrientHistoryUseCase(testPack).build(_profile, 'magnesium', days);
      expect((h.loggedDays, h.average), (0, null));
      expect(h.overUlDays, isEmpty);
    });
  });

  group('ViewModel', () {
    test('chỉ đọc 30 ngày khi mở chế độ 30 ngày; đổi nhật ký thì đọc lại', () async {
      final journal = _twelveDays();
      final vm = _vm(journal);
      expect(vm.todayStatus, isNotNull);
      expect(journal.intakeWindowReads, 0);
      expect(vm.history, isNull);

      await vm.loadHistory();
      expect(journal.intakeWindowReads, 1);
      expect(vm.history!.loggedDays, 12);
      await vm.loadHistory();
      expect(journal.intakeWindowReads, 1, reason: 'đã có dữ liệu thì không đọc lại');

      _put(journal, DateTime(2026, 12, 13), foods: [_magnesiumFood(DateTime(2026, 12, 13), 100)]);
      journal.notifyIntakeChanged();
      await pumpEventQueue();
      expect(journal.intakeWindowReads, 2);
      expect(vm.history!.loggedDays, 13);
    });

    test('chọn một ngày: đóng góp của ngày đó; chọn lại thì bỏ chọn', () async {
      final vm = _vm(_twelveDays());
      await vm.loadHistory();
      vm.showHistoryDay(DateTime(2026, 12, 5));
      final groups = vm.selectedDayGroups;
      expect([for (final g in groups) (g.name, g.amount)], [('Hạt bí', 500.0), ('Magie Citrat', 100.0)]);
      vm.selectHistoryDay(vm.selectedHistoryIndex);
      expect(vm.selectedHistoryIndex, isNull);
      expect(vm.selectedDayGroups, isEmpty);
    });

    test('đọc lỗi: báo lỗi, thử lại thì đọc được', () async {
      final journal = _twelveDays()..nextWindowError = Exception('hỏng');
      final vm = _vm(journal);
      await vm.loadHistory();
      expect((vm.historyFailed, vm.history), (true, null));
      await vm.loadHistory();
      expect((vm.historyFailed, vm.history!.loggedDays), (false, 12));
    });
  });

  group('màn', () {
    Future<void> openThirtyDays(WidgetTester tester, FakeJournalDayRepository journal) async {
      await pumpScreen(tester, NutrientDetailScreen(viewModel: _vm(journal)));
      await tester.tap(find.text('30 ngày'));
      await tester.pumpAndSettle();
    }

    testWidgets('chọn 30 ngày: trung bình, số ngày vượt, biểu đồ đọc được; chạm ngày vượt thì hiện đóng góp ngày đó', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openThirtyDays(tester, _twelveDays());

      expect(find.text('Trung bình 12 ngày có ghi, 16/11–15/12'), findsOneWidget);
      expect(find.text('250 mg/ngày'), findsOneWidget);
      expect(find.text('Vượt giới hạn an toàn 1 ngày'), findsOneWidget);
      expect(find.byType(DailyBarChart), findsNWidgets(2), reason: 'magie: thêm biểu đồ phần tính giới hạn');
      expect(find.bySemanticsLabel('3/12: 400 mg, thực phẩm 0, bổ sung 400, vượt giới hạn an toàn'), findsOneWidget);
      expect(find.bySemanticsLabel('16/11: không ghi'), findsNWidgets(2));

      final row = find.text('400 / 350 mg · vượt 14%');
      await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Đóng góp 3/12'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('Đóng góp 3/12'), findsOneWidget);
      expect(find.text('Magie Citrat · 1 khẩu phần'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('không có ngày nào có ghi: chỉ chuẩn, không biểu đồ', (tester) async {
      await openThirtyDays(tester, FakeJournalDayRepository());
      expect(find.text('Chưa có ngày nào có ghi, 16/11–15/12'), findsOneWidget);
      expect(find.byType(DailyBarChart), findsNothing);
      expect(find.text('Giới hạn an toàn (350 mg)'), findsOneWidget);
    });

    testWidgets('đọc lỗi: báo lỗi và Thử lại', (tester) async {
      final journal = _twelveDays()..nextWindowError = Exception('hỏng');
      await openThirtyDays(tester, journal);
      expect(find.text('Chưa đọc được nhật ký 30 ngày.'), findsOneWidget);
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.text('Trung bình 12 ngày có ghi, 16/11–15/12'), findsOneWidget);
    });

    testWidgets('mở bằng route ?mode=30d: chọn sẵn 30 ngày', (tester) async {
      await pumpScreen(
        tester,
        NutrientDetailScreen(viewModel: _vm(_twelveDays()), initialMode: NutrientDetailMode.thirtyDays),
      );
      await tester.pumpAndSettle();
      expect(find.text('Trung bình 12 ngày có ghi, 16/11–15/12'), findsOneWidget);
    });
  });
}
