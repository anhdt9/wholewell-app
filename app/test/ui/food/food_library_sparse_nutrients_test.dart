// Chất thư viện món hầu như không có số liệu.
// (Tách từ `later_batch_1_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/domain/models/food_data_coverage.dart';

import '../../helpers/pump_app.dart';

const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.active,
);

final _coverage = FoodDataCoverage.fromManifest(
  jsonDecode(File('assets/food_library_manifest.json').readAsStringSync()) as Map<String, dynamic>,
);

Future<AppBootstrap> _makeState({FoodDataCoverage coverage = FoodDataCoverage.none}) async {
  final state = testApp(foodDataCoverage: coverage);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(_profile);
  return state;
}

void main() {
  group('mục 4: chất thư viện món hầu như không có số liệu', () {
    test('manifest có danh sách đúng; manifest cũ không có trường thì rỗng', () {
      final manifest = jsonDecode(File('assets/food_library_manifest.json').readAsStringSync()) as Map<String, dynamic>;
      expect(manifest['nutrientsWithoutFoodData'], [
        'biotin',
        'chromium',
        'fluoride',
        'iodine',
        'molybdenum',
        'chloride',
        'boron',
        'nickel',
        'vanadium',
        'water',
      ]);
      expect(_coverage.lacksFoodData('fluoride'), isTrue);
      expect(_coverage.lacksFoodData('zinc'), isFalse);
      expect(FoodDataCoverage.fromManifest(const {'libraryVersion': 'x'}).lacksFoodData('fluoride'), isFalse);
    });

    Finder fluorideRow(String value) => find.bySemanticsLabel(RegExp(RegExp.escape('Florua · ước tính, $value')));

    testWidgets('Hôm nay: florua tổng 0 hiện "Chưa có số liệu từ món ăn", không có trong lọc dưới mức; có bổ sung thì '
        'hiện số', (tester) async {
      usePhoneViewport(tester, size: const Size(800, 6000));
      final state = await _makeState(coverage: _coverage);
      addTearDown(state.dispose);
      await pumpApp(tester, state, testTodayScreen(state));
      // Florua ở phần chất ngoài nhóm, gập mặc định (đặc tả nutrient-groups).
      await tester.tap(find.textContaining('Các chất khác'));
      await tester.pumpAndSettle();

      expect(fluorideRow('Chưa có số liệu từ món ăn'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Kẽm, 0/8 mg · 0%')), findsOneWidget);

      await tester.ensureVisible(find.text('Dưới mức khuyến nghị'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dưới mức khuyến nghị'));
      await tester.pumpAndSettle();
      expect(fluorideRow('Chưa có số liệu từ món ăn'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Kẽm, 0/8 mg')), findsOneWidget);
      await tester.ensureVisible(find.text('Tất cả'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tất cả'));
      await tester.pumpAndSettle();

      await state.recordDose('Viên florua', const [
        IntakeLine(nutrientId: 'fluoride', source: IntakeSource.supplement, amounts: {'fluoride': 1}),
      ]);
      await tester.pumpAndSettle();
      expect(fluorideRow('Chưa có số liệu từ món ăn'), findsNothing);
      expect(find.bySemanticsLabel(RegExp(RegExp.escape('Florua · ước tính, 1/3 mg · 33%'))), findsOneWidget);
    });

    testWidgets('Hôm nay: không có danh sách (manifest cũ) thì hiện như cũ', (tester) async {
      usePhoneViewport(tester, size: const Size(800, 6000));
      final state = await _makeState();
      addTearDown(state.dispose);
      await pumpApp(tester, state, testTodayScreen(state));
      await tester.tap(find.textContaining('Các chất khác'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa có số liệu từ món ăn'), findsNothing);
      expect(find.bySemanticsLabel(RegExp(RegExp.escape('Florua · ước tính, 0/3 mg · 0%'))), findsOneWidget);
    });

    testWidgets('Chi tiết chất: florua có ghi chú ở cả Hôm nay và 7 ngày; kẽm thì không', (tester) async {
      const note = 'Thư viện món ăn hầu như chưa có số liệu florua, nên lượng từ món ăn có thể chưa được tính.';
      usePhoneViewport(tester, size: const Size(400, 2000));
      final state = await _makeState(coverage: _coverage);
      addTearDown(state.dispose);
      await pumpApp(tester, state, testNutrientDetailScreen(state, 'fluoride'));
      expect(find.text(note), findsOneWidget);
      await tester.tap(find.text('7 ngày'));
      await tester.pumpAndSettle();
      expect(find.text(note), findsOneWidget);

      await pumpApp(tester, state, testNutrientDetailScreen(state, 'zinc'));
      expect(find.textContaining('Thư viện món ăn hầu như chưa có số liệu'), findsNothing);
    });
  });
}
