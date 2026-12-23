// Chi tiết chất: tên dạng nổi bật ở phần đóng góp, dòng "Cơ thể chuyển sang dạng hoạt động", mục "Dạng được làm nổi
// bật" và "Dạng trong viên bổ sung" (đặc tả và thiết kế dang-chat-hap-thu, chủ dự án duyệt 23/12/2026).
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/journal_day_repository.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/nutrient/view_models/nutrient_detail_view_model.dart';
import 'package:wholewell/ui/nutrient/widgets/nutrient_detail_screen.dart';

import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

final _day = DateTime(2026, 12, 23);
const _profile = Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65);

DoseEntry _dose(int id, String name, List<IntakeLine> lines) => DoseEntry(
  id: id,
  at: DateTime(2026, 12, 23, 8 + id),
  day: '2026-12-23',
  productId: id,
  name: name,
  kind: DoseKind.oneOff,
  servings: 1,
  packVersion: testPack.version,
  lines: lines,
  deductions: const [],
);

IntakeLine _b12(double ug, String labelForm) => IntakeLine(
  nutrientId: 'vitB12',
  source: IntakeSource.supplement,
  labelAmount: ug,
  labelUnit: 'ug',
  amounts: {'vitB12': ug},
  labelForm: labelForm,
);

DayJournalData _data(List<DoseEntry> doses) {
  final items = intakeItemsFor(const [], doses);
  return DayJournalData(
    foods: const [],
    doses: doses,
    workouts: const [],
    last7: [items],
    window7Days: [
      for (var i = 6; i >= 0; i--)
        (day: _day.subtract(Duration(days: i)), items: i == 0 ? items : const <IntakeItem>[]),
    ],
    workouts7: const [],
  );
}

NutrientDetailViewModel _vm(String id, List<DoseEntry> doses) {
  final vm = NutrientDetailViewModel(
    nutrientId: id,
    settings: FakeSettingsRepository(const SettingsData(profile: _profile)),
    journalDay: FakeJournalDayRepository()..setDay(_day, _data(doses)),
    viewedDay: InMemoryViewedDayRepository(initialDay: _day),
    pack: testPack,
  );
  addTearDown(vm.dispose);
  return vm;
}

TextStyle? _spanStyle(WidgetTester tester, String text) {
  for (final rt in tester.widgetList<RichText>(find.byType(RichText))) {
    TextStyle? found;
    rt.text.visitChildren((s) {
      if (s is TextSpan && s.text == text) {
        found = s.style;
        return false;
      }
      return true;
    });
    if (found != null) return found;
  }
  return null;
}

Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
}

void main() {
  test('ViewModel: tên dạng của dòng đóng góp, mục làm nổi bật và câu so sánh lấy từ gói', () {
    final vm = _vm('vitB12', [
      _dose(1, 'B-Complex', [_b12(300, 'Methylcobalamin')]),
      _dose(2, 'Multi', [_b12(24, 'Cyanocobalamin')]),
    ]);
    final c = vm.contributions.cast<DoseContribution>();
    expect(c.first.formNames.single.active, isTrue);
    expect(c.last.converts, isTrue);
    expect(
      [for (final h in vm.highlightForms) (h.nameVi, h.active)],
      [('Methylcobalamin', true), ('Adenosylcobalamin', true)],
    );
    expect(vm.highlightForms.first.pageName, 'Vitamin B12');
    expect(vm.formConversions.single.textVi, startsWith('Cyanocobalamin'));

    final niacin = _vm('niacin', const []);
    expect(niacin.highlightForms.single.noteVi, 'Không gây đỏ bừng da.');
    final biotin = _vm('biotin', const []);
    expect(biotin.highlightForms.single.url, isNull);
    expect(_vm('magnesium', const []).formNotes.single.amountNote, FormAmountNote.same);
    expect(_vm('vitE', const []).formNotes.single.amountNote, FormAmountNote.vitaminE);
    expect(_vm('vitC', const []).formNotes.single.amountNote, isNull);
    final zinc = _vm('zinc', const []);
    expect(zinc.highlightForms, isEmpty);
    expect(zinc.formNotes, isEmpty);
  });

  testWidgets('Vitamin B12: tên Methylcobalamin nổi bật ở đóng góp, Cyanocobalamin có dòng chuyển đổi; mục "Dạng được '
      'làm nổi bật" có nút Nguồn mở NIH ODS', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 2400));
    final opened = <String>[];
    final vm = _vm('vitB12', [
      _dose(1, 'B-Complex', [_b12(300, 'Methylcobalamin')]),
      _dose(2, 'Multi', [_b12(24, 'Cyanocobalamin')]),
    ]);
    await pumpScreen(
      tester,
      NutrientDetailScreen(
        viewModel: vm,
        openUrl: (url) async {
          opened.add(url);
          return true;
        },
      ),
    );
    final ds = Theme.of(tester.element(find.byType(Scaffold).first)).extension<DsColors>()!;
    expect(_spanStyle(tester, 'Methylcobalamin')?.color, ds.brand.text);
    expect(find.text('Cơ thể chuyển sang dạng hoạt động'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('dạng Methylcobalamin, dạng hoạt động')), findsOneWidget);

    await _scrollTo(tester, find.text('Nguồn: NIH ODS, Vitamin B12'));
    expect(find.text('Dạng được làm nổi bật'), findsOneWidget);
    expect(find.text('Dạng hoạt động'), findsNWidgets(2));
    expect(find.text('Dạng trong viên bổ sung'), findsNothing, reason: 'B12 không có câu so sánh dạng');
    // Một trang nguồn chỉ một dòng.
    expect(find.text('Nguồn: NIH ODS, Vitamin B12'), findsOneWidget);
    await tester.tap(find.text('Nguồn: NIH ODS, Vitamin B12'));
    await tester.pumpAndSettle();
    expect(opened, ['https://ods.od.nih.gov/factsheets/VitaminB12-HealthProfessional/']);
    await expectA11yGuidelines(tester);
  });

  testWidgets('Magie: chỉ mục "Dạng trong viên bổ sung" với câu citrat, oxid và ghi chú lượng; mở nguồn lỗi thì báo', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(412, 2400));
    await pumpScreen(tester, NutrientDetailScreen(viewModel: _vm('magnesium', const []), openUrl: (_) async => false));
    await _scrollTo(tester, find.text('Nguồn: NIH ODS, Magnesium'));
    expect(find.text('Dạng được làm nổi bật'), findsNothing);
    expect(find.textContaining('citrat'), findsOneWidget);
    expect(find.textContaining('oxid'), findsOneWidget);
    expect(find.text('Lượng app tính không đổi theo dạng.'), findsOneWidget);
    await tester.tap(find.text('Nguồn: NIH ODS, Magnesium'));
    await tester.pump();
    expect(find.text('Không mở được trang này.'), findsOneWidget);
  });

  testWidgets('Biotin: D-biotin chỉ có tên, không dòng Nguồn cho mục này; Kẽm: không có phần nào', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 2400));
    await pumpScreen(tester, NutrientDetailScreen(viewModel: _vm('biotin', const []), openUrl: (_) async => true));
    await _scrollTo(tester, find.text('D-biotin', findRichText: true));
    expect(find.text('Dạng hoạt động'), findsNothing);
    // Nguồn duy nhất là của câu so sánh dạng (biotin tự do hấp thu gần như hoàn toàn).
    expect(find.text('Nguồn: NIH ODS, Biotin'), findsOneWidget);

    await pumpScreen(tester, NutrientDetailScreen(viewModel: _vm('zinc', const []), openUrl: (_) async => true));
    expect(find.text('Dạng được làm nổi bật'), findsNothing);
    expect(find.text('Dạng trong viên bổ sung'), findsNothing);
  });

  testWidgets('Folate: hai câu (5-MTHF và axit folic cho người có thể mang thai) cùng một mục', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 2400));
    await pumpScreen(tester, NutrientDetailScreen(viewModel: _vm('folate', const []), openUrl: (_) async => true));
    final note = find.textContaining('5-MTHF trong viên bổ sung hấp thu bằng hoặc hơn axit folic');
    await _scrollTo(tester, note);
    expect(find.textContaining('400 µg axit folic'), findsOneWidget);
  });
}
