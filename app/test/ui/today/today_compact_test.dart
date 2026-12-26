// Màn Hôm nay gọn hơn (docs/specs/today-compact.md). Phần 1: mục đường bổ sung hai dòng, chữ 200% của khung cảnh báo
// (mục một chất kiểm ở today_test, alerts_improve_1_test, alerts_mark_all_read_test). Phần 2 ở today_recent_test.
// Phần 3: thẻ Năng lượng thu bảng đạm, béo, carb khi cả ba trong khoảng. Phần 4: tắt thẻ Nước, Năng lượng (màn
// Hiển thị kiểm ở me_screen_test, repository ở repositories_test).
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart' show OnboardingStep, memoryJournalRepository;
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/today/widgets/macro_table.dart';
import 'package:wholewell/ui/common/ul_flag_views.dart';

import '../../helpers/pump_app.dart';

const _profile = Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65);

Future<AppBootstrap> _state() async {
  final repo = memoryJournalRepository();
  await repo.saveProfile(_profile);
  await repo.saveHideCalories(false);
  await repo.saveOnboardingStep(OnboardingStep.done);
  final state = testApp(repo: repo);
  addTearDown(state.dispose);
  await state.start();
  return state;
}

/// Một món bữa trưa có đủ đạm, béo, carb; năng lượng bằng tổng của ba nhóm nên phần trăm tròn.
Future<void> _meal(AppBootstrap state, {required double protein, required double fat, required double carb}) =>
    state.addItem(
      IntakeItem(
        label: 'Cơm trưa',
        source: IntakeSource.food,
        meal: MealSlot.lunch,
        nutrients: {
          'energyKcal': protein * 4 + fat * 9 + carb * 4,
          'protein': protein,
          'fat': fat,
          'carbohydrate': carb,
        },
      ),
    );

/// Đạm 20%, béo 27%, carb 53% của 1.000 kcal: cả ba trong khoảng khuyến nghị.
Future<void> _balanced(AppBootstrap state) => _meal(state, protein: 50, fat: 30, carb: 132.5);

IntakeLine _supp(String id, double amount) =>
    IntakeLine(nutrientId: id, source: IntakeSource.supplement, amounts: {id: amount});

Future<void> _tapVisible(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Finder get _summary => find.text('Trong khoảng khuyến nghị');

/// Trạng thái mỗi dòng của bảng đạm, béo, carb chỉ còn biểu tượng (chủ dự án 10/12/2026): ✓ trong khoảng, ↑ cao hơn, ↓
/// thấp hơn.
Finder _status(IconData icon) => find.descendant(of: find.byType(MacroTable), matching: find.byIcon(icon));
const _statusWords = ['Trong khoảng', 'Cao hơn', 'Thấp hơn', 'Đủ'];
const _summaryLabel = 'Đạm 20%, béo 27%, carb 53%, cả ba trong khoảng khuyến nghị';

void main() {
  group('phần 3: thẻ Năng lượng', () {
    testWidgets('cả ba trong khoảng: chú thích và dòng tóm tắt thay bảng; chạm mở bảng, chạm lần nữa thu lại; ghi thêm '
        'nước không thu bảng; chất xơ có ở cả hai trạng thái', (tester) async {
      usePhoneViewport(tester, size: const Size(412, 4000));
      final semantics = tester.ensureSemantics();
      final state = await _state();
      await _balanced(state);
      await pumpApp(tester, state, testTodayScreen(state));

      expect(_summary, findsOneWidget);
      for (final legend in ['Đạm 20%', 'Béo 27%', 'Carb 53%']) {
        expect(find.text(legend), findsOneWidget, reason: legend);
      }
      expect(find.text('Khuyến nghị'), findsNothing, reason: 'thu gọn: không có cột khoảng');
      expect(_status(AppIcons.checkCircle), findsNothing, reason: 'thu gọn: chỉ còn dòng chất xơ, chưa đủ');
      expect(find.text('Chất xơ'), findsOneWidget, reason: 'dòng chất xơ luôn có');
      expect(find.text('Chất xơ tính theo gam, so với mức ước tính.'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel(_summaryLabel)),
        isSemantics(isButton: true, hasExpandedState: true, isExpanded: false, hasTapAction: true),
      );
      expect(tester.getSize(find.bySemanticsLabel(_summaryLabel)).height, greaterThanOrEqualTo(AppSize.row));

      await _tapVisible(tester, _summary);
      expect(find.text('Khuyến nghị'), findsOneWidget, reason: 'mở: bảng đầy đủ');
      expect(_status(AppIcons.checkCircle), findsNWidgets(3));
      for (final word in _statusWords) {
        expect(find.text(word), findsNothing, reason: 'chỉ có biểu tượng, không ghi "$word"');
      }
      expect(find.text('Đạm 20%'), findsNothing, reason: 'mở: hàng chú thích ẩn, bảng đã có ô màu');
      expect(_summary, findsOneWidget, reason: 'dòng tóm tắt giữ chỗ để thu lại');
      expect(find.text('Chất xơ'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel(_summaryLabel)),
        isSemantics(hasExpandedState: true, isExpanded: true),
      );

      // Ghi thêm nước: báo cáo tính lại, bảng vẫn mở (trạng thái ở ViewModel).
      await state.addWater(clock.now(), 200);
      await tester.pumpAndSettle();
      expect(find.text('Khuyến nghị'), findsOneWidget);

      await _tapVisible(tester, _summary);
      expect(find.text('Khuyến nghị'), findsNothing, reason: 'chạm lần nữa: thu lại');
      expect(find.text('Đạm 20%'), findsOneWidget);

      // Dòng chất xơ khi thu gọn vẫn chạm được (mở Chi tiết chất; điều hướng kiểm ở test chất xơ).
      final fiberTap = find.ancestor(of: find.text('Chất xơ'), matching: find.byType(TableRowInkWell));
      expect(tester.widget<TableRowInkWell>(fiberTap.first).onTap, isNotNull);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });

    testWidgets('có nhóm ngoài khoảng: bảng đầy đủ như trước, không có dòng tóm tắt', (tester) async {
      usePhoneViewport(tester, size: const Size(412, 4000));
      final state = await _state();
      // Đạm 8%, béo 55%, carb 37% của 490 kcal.
      await _meal(state, protein: 10, fat: 30, carb: 45);
      await pumpApp(tester, state, testTodayScreen(state));

      expect(_summary, findsNothing);
      expect(find.text('Khuyến nghị'), findsOneWidget);
      expect(_status(AppIcons.arrowUp), findsOneWidget, reason: 'béo cao hơn');
      expect(_status(AppIcons.arrowDown), findsWidgets, reason: 'đạm thấp hơn');
      for (final word in _statusWords) {
        expect(find.text(word), findsNothing, reason: 'chỉ có biểu tượng, không ghi "$word"');
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'chưa ghi bữa nào, kể cả khi đã ghi viên bổ sung: chỉ có câu "Chưa ghi bữa ăn nào", không so 0% với mức '
      'khuyến nghị; ghi món thì bảng hiện',
      (tester) async {
        usePhoneViewport(tester, size: const Size(412, 4000));
        final state = await _state();
        await pumpApp(tester, state, testTodayScreen(state));
        void expectNoFood(String text, String reason) {
          expect(find.text(text), findsOneWidget, reason: reason);
          expect(find.byType(MacroShareBar), findsNothing, reason: reason);
          expect(find.byType(MacroTable), findsNothing, reason: reason);
        }

        expectNoFood('Chưa ghi bữa ăn nào hôm nay.', 'ngày chưa ghi gì');

        await state.recordDose('Kẽm', [_supp('zinc', 15)]);
        await tester.pumpAndSettle();
        expect(find.text('15/11 mg · 136%'), findsOneWidget, reason: 'lần uống đã vào ngày');
        expectNoFood('Chưa ghi bữa ăn nào hôm nay.', 'chỉ có viên kẽm');

        await _balanced(state);
        await tester.pumpAndSettle();
        expect(find.textContaining('Chưa ghi bữa ăn nào'), findsNothing);
        expect(find.byType(MacroShareBar), findsOneWidget);
        expect(find.text('Đạm 20%'), findsOneWidget);

        await state.setDay(clock.now().subtract(const Duration(days: 1)));
        await state.recordDose('Kẽm', [_supp('zinc', 15)]);
        await tester.pumpAndSettle();
        expect(find.text('15/11 mg · 136%'), findsOneWidget);
        expectNoFood('Chưa ghi bữa ăn nào.', 'ngày trước chỉ có viên kẽm');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('chỉ mới uống bột chất xơ: dòng chất xơ vẫn hiện dưới câu chưa ghi bữa nào, chữ thường và chữ 200%', (
      tester,
    ) async {
      for (final (width, scale) in [(412.0, 1.0), (360.0, 2.0)]) {
        usePhoneViewport(tester, size: Size(width, 8000));
        final state = await _state();
        await state.recordDose('Bột chất xơ', [_supp('fiber', 5)]);
        await pumpApp(tester, state, testTodayScreen(state), textScale: scale);

        final reason = 'chữ ${scale}x';
        expect(find.text('Chưa ghi bữa ăn nào hôm nay.'), findsOneWidget, reason: reason);
        expect(find.byType(MacroShareBar), findsNothing, reason: reason);
        expect(find.text('Đạm'), findsNothing, reason: reason);
        expect(find.text('Khuyến nghị'), findsNothing, reason: 'không có cột khoảng của đạm, béo, carb');
        final row = find.bySemanticsLabel(RegExp('^Chất xơ 5 g, mức ước tính từ 38 g, Thấp hơn'));
        expect(row, findsOneWidget, reason: reason);
        expect(tester.getSize(row).height, greaterThanOrEqualTo(AppSize.row), reason: reason);
        expect(tester.takeException(), isNull, reason: reason);
        await expectA11yGuidelines(tester);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('phần 1: khung cảnh báo', () {
    testWidgets('mục đường bổ sung: tên và lượng cùng hàng, dòng bữa vượt; không chạm được', (tester) async {
      usePhoneViewport(tester, size: const Size(412, 4000));
      final state = await _state();
      await state.addItem(
        const IntakeItem(
          label: 'Trà sữa',
          source: IntakeSource.food,
          meal: MealSlot.lunch,
          nutrients: {'energyKcal': 300, 'protein': 5, 'fat': 8, 'carbohydrate': 50, 'addedSugar': 18},
        ),
      );
      await pumpApp(tester, state, testTodayScreen(state));

      final box = cardOf(find.text('Cảnh báo hôm nay (1)'));
      Finder inBox(Finder f) => find.descendant(of: box, matching: f);
      expect(inBox(find.text('Đường bổ sung')), findsOneWidget);
      expect(inBox(find.text('18 g hôm nay')), findsOneWidget);
      expect(
        tester.getCenter(inBox(find.text('18 g hôm nay'))).dy,
        moreOrLessEquals(tester.getCenter(inBox(find.text('Đường bổ sung'))).dy, epsilon: 1),
        reason: 'tên và lượng cùng một hàng',
      );
      expect(inBox(find.text('Vượt 10 g mỗi bữa: bữa trưa 18 g')), findsOneWidget);
      expect(inBox(find.byIcon(AppIcons.chevronRight)), findsNothing, reason: 'mục đường không mở được');
      expect(find.byType(UlFlagRow), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('mục đường bổ sung: món mới biết một phần đường vẫn được cộng, kèm dòng số thật có thể cao hơn', (
      tester,
    ) async {
      usePhoneViewport(tester, size: const Size(412, 4000));
      final state = await _state();
      for (final label in ['Canh chua cá', 'Canh chua cá thêm']) {
        await state.addItem(
          IntakeItem(
            label: label,
            source: IntakeSource.food,
            meal: MealSlot.lunch,
            addedSugarKnown: false,
            nutrients: const {'energyKcal': 200, 'protein': 15, 'fat': 5, 'carbohydrate': 20, 'addedSugar': 6},
          ),
        );
      }
      await pumpApp(tester, state, testTodayScreen(state));
      expect(find.text('Vượt 10 g mỗi bữa: bữa trưa 12 g'), findsOneWidget);
      expect(find.text('Có 2 món chưa rõ hết đường bổ sung, số thật có thể cao hơn.'), findsOneWidget);
    });

    testWidgets('chữ 200% ở 360 dp: mục một chất, mục có phạm vi, mục đường, thẻ Năng lượng hai trạng thái không tràn; '
        'trợ năng đạt', (tester) async {
      usePhoneViewport(tester, size: const Size(360, 8000));
      final state = await _state();
      await state.recordDose('Kẽm', [_supp('zinc', 80)]);
      await state.recordDose('Magie', [_supp('magnesium', 500)]);
      await state.addItem(
        const IntakeItem(
          label: 'Trà sữa',
          source: IntakeSource.food,
          meal: MealSlot.lunch,
          nutrients: {'energyKcal': 1000, 'protein': 50, 'fat': 30, 'carbohydrate': 132.5, 'addedSugar': 18},
        ),
      );
      await pumpApp(tester, state, testTodayScreen(state), textScale: 2);

      expect(find.textContaining('Cảnh báo hôm nay (3)'), findsOneWidget);
      expect(find.byType(UlFlagRow), findsNWidgets(2));
      for (final row in tester.widgetList<UlFlagRow>(find.byType(UlFlagRow))) {
        final f = find.byWidget(row);
        expect(tester.getSize(f).height, greaterThanOrEqualTo(48), reason: row.flag.nutrientId);
      }
      expect(find.textContaining('chỉ tính từ thuốc, thực phẩm bổ sung'), findsOneWidget);
      expect(_summary, findsOneWidget);
      expect(tester.takeException(), isNull);

      await _tapVisible(tester, _summary);
      // Chữ lớn: bảng mỗi nhóm hai dòng, khoảng ghi trong dòng (không có cột "Khuyến nghị").
      expect(_status(AppIcons.checkCircle), findsNWidgets(3));
      expect(tester.takeException(), isNull);
      await expectA11yGuidelines(tester);
    });
  });

  group('phần 4: tắt thẻ ở Tôi → Hiển thị', () {
    testWidgets('tắt Nước uống và Năng lượng: hai thẻ mất ở hôm nay và ngày khác; khung cảnh báo (mục đường) vẫn '
        'hiện; mục vi chất còn; bật lại thì hiện lại', (tester) async {
      usePhoneViewport(tester, size: const Size(412, 4000));
      final state = await _state();
      await state.addItem(
        const IntakeItem(
          label: 'Trà sữa',
          source: IntakeSource.food,
          meal: MealSlot.lunch,
          nutrients: {'energyKcal': 1000, 'protein': 50, 'fat': 30, 'carbohydrate': 132.5, 'addedSugar': 18},
        ),
      );
      await pumpApp(tester, state, testTodayScreen(state));
      expect(find.text('Nước uống'), findsOneWidget);
      expect(find.text('Năng lượng đến từ'), findsOneWidget);

      await state.settingsRepository.setShowWaterCard(false);
      await state.settingsRepository.setShowEnergyCard(false);
      await tester.pumpAndSettle();
      expect(find.text('Nước uống'), findsNothing, reason: 'không có thẻ Nước');
      expect(find.text('Năng lượng đến từ'), findsNothing, reason: 'không có thẻ Năng lượng');
      expect(find.text('Mục tiêu calo'), findsNothing);
      expect(find.text('Cảnh báo hôm nay (1)'), findsOneWidget, reason: 'cảnh báo không tắt được');
      expect(find.text('Đường bổ sung'), findsOneWidget);
      expect(find.text('Vi chất'), findsOneWidget);

      await state.setDay(clock.now().subtract(const Duration(days: 1)));
      await tester.pumpAndSettle();
      expect(find.text('Nước uống'), findsNothing, reason: 'ngày khác cũng ẩn');
      expect(find.text('Năng lượng đến từ'), findsNothing);
      await state.setDay(clock.now());
      await tester.pumpAndSettle();

      await state.settingsRepository.setShowWaterCard(true);
      await state.settingsRepository.setShowEnergyCard(true);
      await tester.pumpAndSettle();
      expect(find.text('Nước uống'), findsOneWidget);
      expect(find.text('Năng lượng đến từ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
