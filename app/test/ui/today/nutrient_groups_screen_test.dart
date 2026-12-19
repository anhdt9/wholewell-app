// Hôm nay: vi chất theo nhóm gập mở, phần chất khác gập, thẻ Đường và muối (đặc tả nutrient-groups, chủ dự án duyệt
// 07/12/2026). Chữ thử của flutter_test rộng 1 em mỗi ký tự (rộng hơn chữ thật nhiều), nên cỡ chữ 100% thử ở 412 dp; cỡ
// 200% thử ở 360 dp (dòng số xuống hàng).
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart' show OnboardingStep, memoryJournalRepository;
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/nutrient/widgets/nutrient_detail_screen.dart';
import 'package:wholewell/ui/today/view_models/today_view_model.dart';
import 'package:wholewell/ui/common/ul_flag_views.dart';
import 'package:wholewell/ui/today/widgets/sugar_over_row.dart';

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

IntakeLine _supp(String id, double amount) =>
    IntakeLine(nutrientId: id, source: IntakeSource.supplement, amounts: {id: amount});

IntakeLine _free(String name, double mg) =>
    IntakeLine(freeName: name, source: IntakeSource.supplement, labelAmount: mg, labelUnit: 'mg', amounts: const {});

Future<void> _food(AppBootstrap state, String label, Map<String, double> nutrients) =>
    state.addItem(IntakeItem(label: label, source: IntakeSource.food, meal: MealSlot.lunch, nutrients: nutrients));

Finder _semantics(String pattern) => find.bySemanticsLabel(RegExp(pattern));

Future<void> _tapVisible(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('nhóm Magie hai sản phẩm và món ăn: chạm mở ra từng nguồn, nhãn trợ năng đóng/mở; một nguồn thì mở '
      'Chi tiết chất như trước', (tester) async {
    usePhoneViewport(tester, size: const Size(360, 3000));
    final state = await _state();
    await state.recordDose('Magie Glycinat', [_supp('magnesium', 200)]);
    await state.recordDose('Magie Citrat', [_supp('magnesium', 150)]);
    await _food(state, 'Cơm gạo lứt', {'magnesium': 80});
    await state.recordDose('Kẽm 15', [_supp('zinc', 15)]);
    await pumpApp(tester, state, testTodayScreen(state));

    expect(_semantics('Magie, 430/420 mg · 102%, đang đóng'), findsOneWidget);
    expect(find.text('Từ thực phẩm'), findsNothing);
    await _tapVisible(tester, find.text('Magie'));
    expect(_semantics('Magie, .*, đang mở'), findsOneWidget);
    expect(find.text('Từ thực phẩm'), findsOneWidget);
    expect(find.text('80 mg'), findsOneWidget);
    expect(find.text('Magie Glycinat'), findsOneWidget);
    expect(find.text('200 mg'), findsOneWidget);
    expect(find.text('Magie Citrat'), findsOneWidget);
    expect(find.text('150 mg'), findsOneWidget);
    expect(find.text('Xem chi tiết'), findsOneWidget);
    // Nguồn nhiều trước, món ăn đầu tiên.
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Từ thực phẩm'), lessThan(top('Magie Glycinat')));
    expect(top('Magie Glycinat'), lessThan(top('Magie Citrat')));
    await expectA11yGuidelines(tester);

    await _tapVisible(tester, find.text('Magie'));
    expect(find.text('Từ thực phẩm'), findsNothing);

    // Kẽm chỉ một nguồn: không mũi tên mở, đuôi là mũi tên sang phải như dòng chất cũ.
    final zincRow = find.ancestor(of: find.text('Kẽm'), matching: find.byType(InkWell)).first;
    expect(find.descendant(of: zincRow, matching: find.byIcon(AppIcons.chevronRight)), findsOneWidget);
    expect(find.descendant(of: zincRow, matching: find.byIcon(AppIcons.chevronDown)), findsNothing);
  });

  testWidgets('Xem chi tiết ở cuối nhóm đang mở thì sang Chi tiết chất', (tester) async {
    final state = await _state();
    await state.recordDose('Magie Glycinat', [_supp('magnesium', 200)]);
    await _food(state, 'Cơm gạo lứt', {'magnesium': 80});
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    await tester.dragUntilVisible(find.text('Magie'), find.byType(ListView).first, const Offset(0, -300));
    await _tapVisible(tester, find.text('Magie'));
    await _tapVisible(tester, find.text('Xem chi tiết'));
    expect(find.byType(NutrientDetailScreen), findsOneWidget);
    expect(find.text('Tổng mọi nguồn: 280 mg'), findsOneWidget);
  });

  testWidgets(
    'Vitamin tổng hợp: tóm tắt Đủ, dưới mức, Vượt, mở ra nhóm B trước; Omega-3 có dòng EPA + DHA không thanh',
    (tester) async {
      usePhoneViewport(tester, size: const Size(412, 3000));
      final state = await _state();
      await state.recordDose('Multi', [
        _supp('thiamin', 2),
        const IntakeLine(
          nutrientId: 'vitA',
          source: IntakeSource.supplement,
          form: NutrientForm.retinol,
          amounts: {'vitA': 3500, 'retinol': 3500},
        ),
      ]);
      await state.recordDose('Dầu cá', [_free('Eicosapentaenoic Acid', 643), _free('Docosahexaenoic Acid', 257)]);
      await pumpApp(tester, state, testTodayScreen(state));

      final vm = testTodayViewModel(state);
      final multi = vm.nutrientGroupsView(NutrientListFilter.all).groups.whereType<MultiNutrientGroupView>().first;
      final summary = 'Đủ ${multi.adequate}/${multi.total} · ${multi.under} dưới mức · Vượt 1';
      expect(multi.adequate, 1);
      expect(find.text(summary), findsOneWidget);
      expect(
        tester.widget<Text>(find.text(summary)).style?.color,
        Theme.of(tester.element(find.text(summary))).colorScheme.error,
      );
      expect(_semantics('Vitamin tổng hợp, ${RegExp.escape(summary)}, đang đóng'), findsOneWidget);
      expect(find.text('Vitamin B1 (thiamin)'), findsNothing);
      expect(find.ancestor(of: find.text('Vitamin tổng hợp'), matching: find.byType(Ink)), findsNothing);

      await _tapVisible(tester, find.text('Vitamin tổng hợp'));
      final ds = tester.element(find.text('Vitamin tổng hợp')).dsColors;
      final openDecoration =
          tester.widget<Ink>(find.ancestor(of: find.text('Vitamin tổng hợp'), matching: find.byType(Ink))).decoration!
              as BoxDecoration;
      expect(openDecoration.color, ds.selected, reason: 'nhóm đang mở được highlight giống Các chất khác');
      expect(tester.widget<Text>(find.text('Vitamin tổng hợp')).style?.color, ds.brand.text);
      expect(tester.widget<Icon>(find.byIcon(AppIcons.chevronUp)).color, ds.brand.text);
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('Vitamin B1 (thiamin)'), lessThan(top('Vitamin A')));
      expect(top('Choline · ước tính'), lessThan(top('Vitamin A')));
      expect(find.text('Vitamin C'), findsOneWidget, reason: 'nhóm Vitamin C riêng, dòng nhóm luôn hiện');
      expect(find.textContaining('Vitamin D'), findsOneWidget, reason: 'không lặp vitamin D trong nhóm tổng hợp');

      expect(find.text('Đủ 0/1 · 1 dưới mức · EPA + DHA 900 mg'), findsOneWidget);
      await _tapVisible(tester, find.text('Omega-3'));
      expect(find.text('EPA + DHA'), findsOneWidget);
      expect(find.text('900 mg · chưa có mức tham chiếu'), findsOneWidget);
      final epaRow = find.ancestor(of: find.text('EPA + DHA'), matching: find.byType(Padding)).first;
      expect(find.descendant(of: epaRow, matching: find.byType(TwoSegmentProgressBar)), findsNothing);
      expect(find.text('Axit alpha-linolenic (omega-3) · ước tính'), findsOneWidget);
      await expectA11yGuidelines(tester);
    },
  );

  testWidgets('chất khác gập mặc định trong dòng "Các chất khác (n)" như Thành phần mỗi khẩu phần; khi lọc thì chất '
      'khớp hiện luôn, không có dòng gập', (tester) async {
    usePhoneViewport(tester, size: const Size(360, 3000));
    final state = await _state();
    await state.recordDose('Sắt', [_supp('iron', 18)]);
    await pumpApp(tester, state, testTodayScreen(state));

    final others = testTodayViewModel(state).nutrientGroupsView(NutrientListFilter.all).others.length;
    expect(find.text('Sắt'), findsNothing);
    // Cùng kiểu dòng gập mở với "Thành phần mỗi khẩu phần", trong thẻ danh sách vi chất.
    final tile = find.widgetWithText(ExpandRow, 'Các chất khác ($others)');
    expect(tile, findsOneWidget);
    expect(find.ancestor(of: tile, matching: find.byType(GroupCard)), findsOneWidget);
    await _tapVisible(tester, find.text('Các chất khác ($others)'));
    final ds = tester.element(find.text('Các chất khác ($others)')).dsColors;
    expect(tester.widget<Text>(find.text('Các chất khác ($others)')).style?.color, ds.brand.text);
    expect(tester.widget<Icon>(find.byIcon(AppIcons.chevronUp)).color, ds.brand.text);
    expect(find.text('Sắt'), findsOneWidget);
    expect(find.text('Thu gọn'), findsNothing);
    await _tapVisible(tester, find.text('Các chất khác ($others)'));
    expect(find.text('Sắt'), findsNothing);

    await _tapVisible(tester, find.widgetWithText(PillChip, 'Có bổ sung'));
    expect(find.text('Sắt'), findsOneWidget);
    expect(find.textContaining('Các chất khác'), findsNothing);
    expect(find.text('Magie'), findsNothing, reason: 'nhóm không có chất khớp thì ẩn');
  });

  testWidgets(
    'cảnh báo đường, muối tách riêng, ở trên cùng, chỉ khi chất đó vượt; natri ở Các chất khác, không thiếu',
    (tester) async {
      usePhoneViewport(tester, size: const Size(412, 3000));
      final state = await _state();
      await pumpApp(tester, state, testTodayScreen(state));
      // Chủ dự án chọn 08/12/2026: không vượt thì không có thẻ.
      expect(find.text('Muối (natri)'), findsNothing);
      expect(find.text('Đường bổ sung'), findsNothing);

      await _food(state, 'Phở', {'energyKcal': 450, 'sodium': 1000});
      await tester.pumpAndSettle();
      expect(find.text('Muối (natri)'), findsNothing);
      expect(find.textContaining('Dưới mức khuyến nghị 1.500'), findsNothing);
      await _tapVisible(tester, find.textContaining('Các chất khác'));
      expect(_semantics(r'Natri · ước tính, 1000/1500 mg'), findsOneWidget, reason: 'xem số ở Các chất khác');
      await _tapVisible(tester, find.widgetWithText(PillChip, 'Dưới mức khuyến nghị'));
      expect(_semantics(r'Natri · ước tính, '), findsNothing, reason: 'natri dưới mức không tính là thiếu');
      await _tapVisible(tester, find.widgetWithText(PillChip, 'Tất cả'));

      // Natri vượt: một mục trong khung "Cảnh báo hôm nay" (cùng đường vượt giới hạn của engine).
      await _food(state, 'Mì gói', {'energyKcal': 350, 'sodium': 1500});
      await _food(state, 'Bánh theo nhãn', {'energyKcal': 200});
      await tester.pumpAndSettle();
      expect(find.text('Cảnh báo hôm nay (1)'), findsOneWidget);
      final banner = find.byType(UlFlagRow).first;
      expect(find.descendant(of: banner, matching: find.text('Natri')), findsOneWidget);

      // Kẽm vượt sau, đường quá 10 g một bữa: thêm vào khung, chất vừa vượt trước; khung ở trên cùng.
      await state.recordDose('Kẽm', [_supp('zinc', 80)]);
      await _food(state, 'Trà sữa', {'energyKcal': 300, 'addedSugar': 18});
      await tester.pumpAndSettle();
      expect(find.text('Cảnh báo hôm nay (3)'), findsOneWidget);
      final box = cardOf(find.text('Cảnh báo hôm nay (3)'));
      double top(Finder f) => tester.getTopLeft(f).dy;
      expect(top(find.text('Kẽm').first), lessThan(top(find.text('Natri').first)), reason: 'chất vừa vượt trước');
      final sugar = find.ancestor(of: find.text('Đường bổ sung'), matching: find.byType(SugarOverRow));
      expect(find.descendant(of: box, matching: sugar), findsOneWidget);
      expect(top(box), lessThan(top(find.text('Nước uống'))), reason: 'cảnh báo ở trên cùng');

      // ✕ đóng cả khung; chuông vẫn có đủ (xem lại).
      await _tapVisible(tester, find.byTooltip('Ẩn, xem lại ở chuông'));
      expect(find.textContaining('Cảnh báo hôm nay ('), findsNothing);
      expect(find.text('Đã ẩn. Xem lại ở chuông cảnh báo.'), findsOneWidget);
      final vm = testTodayViewModel(state);
      expect(vm.hasTodayWarnings, isFalse);
      expect(vm.sugarOverLimit, isTrue, reason: 'chuông vẫn có mục đường');

      await _tapVisible(tester, find.widgetWithText(PillChip, 'Vượt giới hạn an toàn'));
      expect(_semantics(r'Natri · ước tính, 2500/1500 mg · 167%'), findsOneWidget);
    },
  );

  testWidgets('chữ 200% ở 360 dp: nhóm mở, chất khác mở, thẻ Đường và muối không tràn; đạt chuẩn trợ năng', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(360, 6000));
    final state = await _state();
    await state.recordDose('Bluebonnet Chelated Magnesium Glycinate rất dài', [_supp('magnesium', 200)]);
    await state.recordDose('Magie Citrat', [_supp('magnesium', 150), _supp('vitB6', 2)]);
    await state.recordDose('Dầu cá', [_free('EPA', 643), _free('DHA', 257)]);
    await _food(state, 'Mì gói', {'energyKcal': 350, 'sodium': 2600, 'magnesium': 30});
    await pumpApp(tester, state, testTodayScreen(state), textScale: 2);

    for (final name in ['Magie', 'Vitamin tổng hợp', 'Omega-3']) {
      await _tapVisible(tester, find.text(name));
    }
    await _tapVisible(tester, find.textContaining('Các chất khác'));
    expect(tester.takeException(), isNull);
    expect(find.text('EPA + DHA'), findsOneWidget);
    await expectA11yGuidelines(tester);
  });
}
