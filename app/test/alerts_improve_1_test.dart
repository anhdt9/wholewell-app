// Cải thiện cảnh báo vượt giới hạn và lưu ý lịch, đợt 1 (docs/specs/alerts-improve-1.md): A nguồn của lượng vượt,
// B báo trước khi lưu lần uống, C tên sản phẩm trong lưu ý lịch, D dòng lưu ý lịch mở bảng chuông.
import 'dart:async';
import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/supplement_dose_repository.dart';
import 'package:wholewell/domain/ul_source_split.dart';
import 'package:wholewell/domain/use_cases/schedule_safety_use_case.dart';
import 'package:wholewell/routing/app_router.dart';
import 'package:wholewell/ui/common/common_widgets.dart';

import 'helpers/pump_app.dart';

const _caNotice = 'Canxi hấp thu tốt nhất khi mỗi lần không quá 500 mg.';
const _supplementAdvice = 'Xem lại liều bổ sung; hỏi bác sĩ hoặc dược sĩ nếu đang dùng theo đơn.';
const _foodAdvice =
    'Lượng này đến từ món ăn trong ngày. Giới hạn an toàn là mức nạp trung bình mỗi ngày, không phải mức cho một bữa.';

Future<AppBootstrap> _state(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: InMemoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

Future<void> _food(AppBootstrap state, String nutrient, double amount) =>
    state.addItem(IntakeItem(label: 'Món $nutrient', source: IntakeSource.food, nutrients: {nutrient: amount}));

Future<void> _dose(AppBootstrap state, String nutrient, double amount) => state.recordDose('Viên $nutrient', [
  IntakeLine(nutrientId: nutrient, source: IntakeSource.supplement, amounts: {nutrient: amount}),
]);

/// [labelAmount]: lượng hợp chất trên nhãn (vd. 1500 mg canxi carbonat = 600 mg canxi); null thì bằng [amount].
IngredientDraft _ing(String nutrient, String form, double amount, {double? labelAmount}) => IngredientDraft(
  nutrientId: nutrient,
  form: form,
  amountPerServing: amount,
  unit: 'mg',
  labelAmount: labelAmount ?? amount,
  labelUnit: 'mg',
  isCompound: labelAmount != null,
  origin: IngredientOrigin.manual,
  confirmed: true,
);

Future<int> _product(AppBootstrap state, String name, IngredientDraft ing) => state.createProductWithIngredientsAndBox(
  name: name,
  countUnit: CountUnit.tablet,
  unitsPerServing: 1,
  ingredients: [ing],
  initialBoxRemaining: 30,
);

IntakeLine _zincLine(double mg) =>
    IntakeLine(nutrientId: 'zinc', source: IntakeSource.supplement, amounts: {'zinc': mg});

Finder get _bell => find.byIcon(LucideIcons.bell);
Finder _inSheet(Finder f) => find.descendant(of: find.byType(BottomSheet), matching: f);

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());
  const profile = Profile(
    ageYears: 30,
    sex: Sex.female,
    heightCm: 160,
    weightKg: 55,
    activityLevel: ActivityLevel.active,
  );

  group('A. nguồn của lượng vượt (hàm)', () {
    UlFlag flagOf(List<IntakeItem> items, String id) =>
        checkUlDay(pack, profile, items).firstWhere((f) => f.nutrientId == id);

    test('phốt pho: 600 mg bổ sung + 4196 mg món ăn; tổng bằng lượng của cờ', () {
      final items = [
        const IntakeItem(label: 'Cơm', source: IntakeSource.food, nutrients: {'phosphorus': 4196}),
        const IntakeItem(label: 'Viên', source: IntakeSource.supplement, nutrients: {'phosphorus': 600}),
      ];
      final f = flagOf(items, 'phosphorus');
      final s = ulSourceSplitOf(pack, items, f)!;
      expect(s.supplement, 600);
      expect(s.other, 4196);
      expect(s.otherKind, UlOtherKind.food);
      expect(s.supplement + s.other, f.amount);
    });

    test('chỉ từ món ăn: phần bổ sung bằng 0', () {
      final items = [
        const IntakeItem(label: 'Cơm', source: IntakeSource.food, nutrients: {'phosphorus': 4500}),
      ];
      final s = ulSourceSplitOf(pack, items, flagOf(items, 'phosphorus'))!;
      expect(s.hasSupplement, isFalse);
      expect(s.other, 4500);
    });

    test('magie (chỉ tính bổ sung): không tách', () {
      final items = [
        const IntakeItem(label: 'Viên', source: IntakeSource.supplement, nutrients: {'magnesium': 500}),
      ];
      expect(ulSourceSplitOf(pack, items, flagOf(items, 'magnesium')), isNull);
    });

    test('niacin (chỉ tính dạng tổng hợp): phần khác là thực phẩm tăng cường, món ăn thường không tính', () {
      final items = [
        const IntakeItem(label: 'Thịt', source: IntakeSource.food, nutrients: {'niacin': 50}),
        const IntakeItem(label: 'Ngũ cốc', source: IntakeSource.fortified, nutrients: {'niacin': 10}),
        const IntakeItem(label: 'Viên', source: IntakeSource.supplement, nutrients: {'niacin': 30}),
      ];
      final f = flagOf(items, 'niacin');
      final s = ulSourceSplitOf(pack, items, f)!;
      expect(s.otherKind, UlOtherKind.fortified);
      expect(s.other, 10);
      expect(s.supplement, 30);
      expect(s.supplement + s.other, f.amount);
    });
  });

  group('A. thẻ vượt giới hạn và bảng chuông', () {
    testWidgets('có phần bổ sung: dòng nguồn và câu khuyên cũ', (tester) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _food(state, 'phosphorus', 4196);
      await _dose(state, 'phosphorus', 600);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      expect(find.text('Từ bổ sung 600 mg · từ món ăn 4196 mg'), findsOneWidget);
      expect(find.text(_supplementAdvice), findsOneWidget);
      expect(find.text(_foodAdvice), findsNothing);

      await tester.tap(_bell);
      await tester.pumpAndSettle();
      expect(_inSheet(find.text('Từ bổ sung 600 mg · từ món ăn 4196 mg')), findsOneWidget);
      expect(_inSheet(find.text(_supplementAdvice)), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('chỉ từ món ăn: "Tất cả từ món ăn", câu món ăn, không có câu về liều bổ sung', (tester) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _food(state, 'phosphorus', 4500);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      expect(find.text('Tất cả từ món ăn'), findsOneWidget);
      expect(find.text(_foodAdvice), findsOneWidget);
      expect(find.text(_supplementAdvice), findsNothing);

      await tester.tap(_bell);
      await tester.pumpAndSettle();
      expect(_inSheet(find.text('Tất cả từ món ăn')), findsOneWidget);
      expect(_inSheet(find.text(_foodAdvice)), findsOneWidget);
      expect(_inSheet(find.text(_supplementAdvice)), findsNothing, reason: 'không chất nào có phần bổ sung');
      expect(tester.takeException(), isNull);
    });

    testWidgets('magie: không có dòng nguồn; bảng có câu khuyên chung', (tester) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _dose(state, 'magnesium', 500);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      expect(find.textContaining('Từ bổ sung'), findsNothing);
      expect(find.textContaining('Tất cả từ'), findsNothing);
      await tester.tap(_bell);
      await tester.pumpAndSettle();
      expect(_inSheet(find.textContaining('Tất cả từ')), findsNothing);
      expect(_inSheet(find.text(_supplementAdvice)), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('B. báo trước khi lưu lần uống', () {
    test(
      'repository: đã uống kẽm 30 mg; thêm 50 mg thì vượt 80/40; 25 mg vẫn vượt; 5 mg không; sửa không tính hai lần',
      () async {
        final state = await _state(pack);
        addTearDown(state.dispose);
        await _dose(state, 'zinc', 30);
        final repo = state.supplementDoseRepository;
        final at = clock.now();

        Future<List<UlFlag>> preview(double mg, {int? replacing}) async {
          final r = await repo.previewUl(at: at, lines: [_zincLine(mg)], replacingDoseId: replacing);
          return (r as Ok<List<UlFlag>>).value;
        }

        final over = await preview(50);
        expect(over, hasLength(1));
        expect(over.single.nutrientId, 'zinc');
        expect(over.single.amount, 80);
        expect(over.single.ul, 40);
        expect(over.single.percentOver.round(), 100);
        expect((await preview(25)).single.amount, 55);
        expect(await preview(5), isEmpty);

        final doseId = (await state.dayData()).doses.single.id;
        expect(await preview(30, replacing: doseId), isEmpty, reason: 'bỏ lần đang sửa: 30 mg, không phải 60 mg');
        expect((await state.dayData()).doses, hasLength(1), reason: 'xem trước không ghi gì');
      },
    );

    test('chỉ trả cờ của chất có trong lần uống', () {
      final day = [
        const IntakeItem(label: 'Viên', source: IntakeSource.supplement, nutrients: {'iron': 60}),
      ];
      final flags = ulPreviewFlags(pack, profile, day, at: DateTime(2026, 12), lines: [_zincLine(50)]);
      expect([for (final f in flags) f.nutrientId], ['zinc'], reason: 'sắt đã vượt nhưng lần này không có sắt');
    });

    testWidgets('màn Ghi bổ sung: khung hổ phách sau 300 ms; đổi số khẩu phần thì cập nhật; vẫn lưu được', (
      tester,
    ) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _dose(state, 'zinc', 30);
      final zinc50 = await _product(state, 'Kẽm 50', _ing('zinc', 'unknown', 50));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      unawaited(GoRouter.of(tester.element(find.byType(NavigationBar))).push(AppRoutes.logSupplementFor(zinc50)));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Sau lần này sẽ vượt giới hạn an toàn:'), findsOneWidget);
      expect(find.text('Kẽm 80 / 40 mg (vượt 100%)', findRichText: true), findsOneWidget);

      await tester.enterText(find.byType(TextField), '0,5');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Kẽm 55 / 40 mg (vượt 38%)', findRichText: true), findsOneWidget);

      await tester.enterText(find.byType(TextField), '0,1');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Sau lần này sẽ vượt giới hạn an toàn:'), findsNothing, reason: '35 mg không vượt');

      await tester.enterText(find.byType(TextField), '1');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Sau lần này sẽ vượt giới hạn an toàn:'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Lưu'));
      await tester.pumpAndSettle();
      expect((await state.dayData()).doses, hasLength(2), reason: 'Lưu không bị chặn');
      expect(tester.takeException(), isNull);
    });
  });

  group('C và D. lưu ý lịch', () {
    test('gộp: lần liên quan ghi sản phẩm và giờ, không lặp, theo giờ', () {
      const n = [
        ScheduleNotice(
          ruleId: 'r',
          severity: 'notice',
          timeOfDay: 1140,
          productIds: [2],
          uncertain: false,
          messageVi: 'm',
        ),
        ScheduleNotice(
          ruleId: 'r',
          severity: 'notice',
          timeOfDay: 435,
          productIds: [2, 1],
          uncertain: false,
          messageVi: 'm',
        ),
        ScheduleNotice(
          ruleId: 'r',
          severity: 'notice',
          timeOfDay: 435,
          productIds: [1, 2],
          uncertain: false,
          messageVi: 'm',
        ),
      ];
      final g = ScheduleSafetyUseCase.group(n).single;
      expect(g.timesOfDay, [435, 1140]);
      expect([for (final o in g.occurrences) '${o.productIds.join('+')}@${o.timeOfDay}'], ['1+2@435', '2@1140']);
    });

    testWidgets(
      'canxi và sắt 07:15: một dòng ở Hôm nay; chạm mở bảng ở phần lưu ý có tên sản phẩm; Đã hiểu thì dòng xám',
      (tester) async {
        final state = await _state(pack);
        addTearDown(state.dispose);
        final ca = await _product(
          state,
          'Canxi Carbonat 600',
          _ing('calcium', 'calcium_carbonate', 600, labelAmount: 1500),
        );
        final fe = await _product(state, 'Sắt 18', _ing('iron', 'unknown', 18));
        await state.addSchedule(ca, 435, 1, validFrom: dayKey(state.day));
        await state.addSchedule(fe, 435, 1, validFrom: dayKey(state.day));
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();

        final row = find.text('2 lưu ý lịch hôm nay');
        expect(row, findsOneWidget);
        expect(find.text(_caNotice), findsNothing, reason: 'Hôm nay chỉ còn một dòng');
        final ww = tester.element(row).wwColors;
        Color? iconColor() => tester
            .widget<Icon>(
              find.descendant(
                of: find.ancestor(of: row, matching: find.byType(Row)),
                matching: find.byIcon(LucideIcons.info),
              ),
            )
            .color;
        expect(iconColor(), ww.onWarningContainer);

        await tester.tap(row);
        await tester.pumpAndSettle();
        expect(_inSheet(find.text('Lưu ý lịch hôm nay (2)')), findsOneWidget);
        expect(_inSheet(find.text('Canxi Carbonat 600 + Sắt 18 lúc 07:15')), findsWidgets);
        final badge = find.descendant(of: find.byType(AppBar), matching: find.byType(Badge));
        expect((tester.widget<Badge>(badge).label! as Text).data, '2');

        await tester.tap(_inSheet(find.text('Đã hiểu')));
        await tester.pumpAndSettle();
        expect(_inSheet(find.text('Đã hiểu')), findsNothing, reason: 'hết lưu ý chưa hiểu');
        expect(_inSheet(find.text('Lưu ý lịch hôm nay (2)')), findsOneWidget, reason: 'bảng vẫn hiện lưu ý');
        expect(_bell, findsNothing, reason: 'chuông bỏ đếm');

        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();
        expect(row, findsOneWidget);
        expect(iconColor(), Theme.of(tester.element(row)).colorScheme.onSurfaceVariant);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('một sản phẩm: "{tên} lúc {giờ}" thay "Lịch lúc …"', (tester) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      final ca = await _product(
        state,
        'Canxi Carbonat 600',
        _ing('calcium', 'calcium_carbonate', 600, labelAmount: 1500),
      );
      await state.addSchedule(ca, 420, 1, validFrom: dayKey(state.day));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 lưu ý lịch hôm nay'));
      await tester.pumpAndSettle();
      expect(_inSheet(find.text('Canxi Carbonat 600 lúc 07:00')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
