// Cảnh báo vượt giới hạn: nguồn của lượng vượt, thẻ, bảng chuông, báo trước khi lưu, lưu ý lịch.
// (Đổi tên từ `alerts_improve_1_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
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
import 'package:wholewell/domain/acknowledged_notices.dart';
import 'package:wholewell/domain/ul_seen.dart';
import 'package:wholewell/domain/ul_source_split.dart';
import 'package:wholewell/domain/use_cases/schedule_safety_use_case.dart';
import 'package:wholewell/routing/app_router.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/nutrient/widgets/nutrient_detail_screen.dart';
import 'package:wholewell/ui/common/ul_flag_views.dart';
import 'package:wholewell/ui/core/floating_tab_bar.dart';

import '../../helpers/pump_app.dart';

const _supplementAdvice = 'Xem lại liều bổ sung; hỏi bác sĩ hoặc dược sĩ nếu đang dùng theo đơn.';
const _foodAdvice =
    'Lượng này đến từ món ăn trong ngày. Giới hạn an toàn là mức nạp trung bình mỗi ngày, không phải mức cho một bữa.';

Future<AppBootstrap> _state(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: memoryJournalRepository());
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

Finder get _bell => find.byIcon(AppIcons.reminder);
Finder get _badge => find.descendant(of: find.byType(AppBar), matching: find.byType(Badge));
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
    // Khung cảnh báo trên Hôm nay bỏ dòng nguồn từ 09/12/2026 (đặc tả today-compact, quyết định 1); bảng chuông giữ.
    testWidgets('có phần bổ sung: dòng nguồn chỉ ở bảng chuông; câu khuyên cũ ở cả hai', (tester) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _food(state, 'phosphorus', 4196);
      await _dose(state, 'phosphorus', 600);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      expect(find.text('Từ bổ sung 600\u00a0mg · từ món ăn 4196\u00a0mg'), findsNothing);
      expect(find.text(_supplementAdvice), findsOneWidget);
      expect(find.text(_foodAdvice), findsNothing);

      await tester.tap(_bell);
      await tester.pumpAndSettle();
      expect(_inSheet(find.text('Từ bổ sung 600\u00a0mg · từ món ăn 4196\u00a0mg')), findsOneWidget);
      expect(_inSheet(find.text(_supplementAdvice)), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('chỉ từ món ăn: "Tất cả từ món ăn" chỉ ở bảng chuông; câu món ăn, không có câu về liều bổ sung', (
      tester,
    ) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _food(state, 'phosphorus', 4500);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      expect(find.text('Tất cả từ món ăn'), findsNothing);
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

      unawaited(GoRouter.of(tester.element(find.byType(FloatingTabBar))).push(AppRoutes.logSupplementFor(zinc50)));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Sau lần này sẽ vượt giới hạn an toàn:'), findsOneWidget);
      // Cùng cách bày với các chỗ khác (đặc tả ul-card-unify, mục E): tên, lượng, rồi giới hạn và phần vượt.
      expect(find.text('Kẽm'), findsOneWidget);
      expect(find.text('80\u00a0mg'), findsOneWidget);
      expect(find.text('Giới hạn 40\u00a0mg/ngày · vượt 40\u00a0mg (100%)', findRichText: true), findsOneWidget);

      await tester.enterText(find.byType(TextField), '0,5');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('55\u00a0mg'), findsOneWidget);
      expect(find.text('Giới hạn 40\u00a0mg/ngày · vượt 15\u00a0mg (38%)', findRichText: true), findsOneWidget);

      await tester.enterText(find.byType(TextField), '0,1');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Sau lần này sẽ vượt giới hạn an toàn:'), findsNothing, reason: '35 mg không vượt');

      await tester.enterText(find.byType(TextField), '1');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Sau lần này sẽ vượt giới hạn an toàn:'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Lưu'));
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

    testWidgets('màn Sản phẩm và Sửa lịch: mỗi quy tắc một thẻ, ghi sản phẩm và giờ liên quan', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 2400));
      final state = await _state(pack);
      addTearDown(state.dispose);
      await state.saveDayTimesSettings(const DayTimesSettings(dayTimesConfirmed: true));
      final ca = await _product(
        state,
        'Canxi Carbonat 600',
        _ing('calcium', 'calcium_carbonate', 600, labelAmount: 1500),
      );
      final fe = await _product(state, 'Sắt 18', _ing('iron', 'unknown', 18));
      for (final at in const [435, 1140]) {
        await state.addSchedule(ca, at, 1, validFrom: dayKey(state.day));
        await state.addSchedule(fe, at, 1, validFrom: dayKey(state.day));
      }
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      await tester.tap(tabItem('Bổ sung'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Canxi Carbonat 600'));
      await tester.pumpAndSettle();

      const interaction = 'Canxi có thể làm giảm hấp thu sắt (chưa chắc chắn); có thể xếp hai loại vào giờ khác nhau.';
      const detail = 'Canxi Carbonat 600 + Sắt 18 lúc 07:15; Canxi Carbonat 600 + Sắt 18 lúc 19:00';
      expect(find.text(interaction), findsOneWidget);
      expect(find.text(detail), findsOneWidget);

      await tester.tap(find.text('Mỗi ngày 1 viên lúc 07:15'));
      await tester.pumpAndSettle();
      expect(find.text('Sửa lịch'), findsOneWidget);
      expect(find.text(interaction), findsOneWidget);
      expect(find.text(detail), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'canxi và sắt 07:15: thẻ ghi tên sản phẩm; Đã hiểu thì chỉ còn trong chuông, đổi lịch cũng không hiện lại',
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

        // Thẻ như trước: xem trước 1 mục, Xem thêm; dòng phụ ghi tên sản phẩm (mục C).
        expect(find.text('Lưu ý lịch'), findsOneWidget);
        await tester.tap(find.text('Xem thêm 1 lưu ý'));
        await tester.pumpAndSettle();
        expect(find.text('Canxi Carbonat 600 + Sắt 18 lúc 07:15'), findsOneWidget);
        expect(find.text('Canxi Carbonat 600 lúc 07:15'), findsOneWidget);
        expect((tester.widget<Badge>(_badge).label! as Text).data, '2');

        await tester.tap(find.text('Đã hiểu'));
        await tester.pumpAndSettle();
        expect(find.text('Lưu ý lịch'), findsNothing, reason: 'Đã hiểu thì ẩn hẳn thẻ');
        expect(_bell, findsOneWidget, reason: 'chuông còn khi đã hiểu');
        expect(tester.widget<Badge>(_badge).isLabelVisible, isFalse);

        // Bảng chuông vẫn đủ lưu ý, không có nút Đã hiểu.
        await tester.tap(_bell);
        await tester.pumpAndSettle();
        expect(_inSheet(find.text('Lưu ý lịch hôm nay (2)')), findsOneWidget);
        expect(_inSheet(find.text('Canxi Carbonat 600 + Sắt 18 lúc 07:15')), findsOneWidget);
        expect(_inSheet(find.text('Đã hiểu')), findsNothing);
        await tester.tapAt(tester.getTopLeft(find.byType(Scaffold).first) + const Offset(20, 20));
        await tester.pumpAndSettle();

        // Thêm giờ uống, thêm sản phẩm khác cùng loại lưu ý: không lên Hôm nay nữa, chuông vẫn liệt kê đủ.
        await state.addSchedule(ca, 1140, 1, validFrom: dayKey(state.day));
        final ca2 = await _product(state, 'Canxi Citrat 700', _ing('calcium', 'calcium_citrate', 700));
        await state.addSchedule(ca2, 1200, 1, validFrom: dayKey(state.day));
        await tester.pumpAndSettle();
        expect(find.text('Lưu ý lịch'), findsNothing);
        expect(tester.widget<Badge>(_badge).isLabelVisible, isFalse);
        await tester.tap(_bell);
        await tester.pumpAndSettle();
        expect(_inSheet(find.textContaining('Canxi Citrat 700 lúc 20:00')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('đã hiểu canxi, sau đó có loại lưu ý mới (sắt): thẻ chỉ hiện loại mới', (tester) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      final ca = await _product(state, 'Canxi 600', _ing('calcium', 'calcium_citrate', 600));
      await state.addSchedule(ca, 435, 1, validFrom: dayKey(state.day));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đã hiểu'));
      await tester.pumpAndSettle();
      expect(find.text('Lưu ý lịch'), findsNothing);

      final fe = await _product(state, 'Sắt 18', _ing('iron', 'unknown', 18));
      await state.addSchedule(fe, 435, 1, validFrom: dayKey(state.day));
      await tester.pumpAndSettle();
      expect(find.text('Canxi 600 + Sắt 18 lúc 07:15'), findsOneWidget);
      expect(find.textContaining('mỗi lần không quá 500 mg'), findsNothing);
      expect((tester.widget<Badge>(_badge).label! as Text).data, '1');
    });

    test('giá trị lưu của bản cũ (kèm giờ, sản phẩm) vẫn tính là đã hiểu', () {
      expect(acknowledgedNoticeRules('ca_iron_co_timing@435@1,2|ca_single_dose_500@435@1'), {
        'ca_iron_co_timing',
        'ca_single_dose_500',
      });
      expect(acknowledgedNoticeRules(null), isEmpty);
      expect(acknowledgedNoticeRules(''), isEmpty);
      expect(acknowledgeNoticeRules('b@1@2', ['a', 'b']), 'a|b');
    });
  });

  group('D. chất vượt đã đọc', () {
    // Chạm cả mục trong khung cảnh báo (đặc tả today-compact, phần 1; trước đây là nút "Xem chi tiết").
    Finder seeDetail() => find.byType(UlFlagRow);

    test('đã đọc chỉ tính trong ngày đã ghi', () {
      final raw = encodeSeenUl('2026-12-01', ['zinc', 'iron', 'zinc']);
      expect(raw, '2026-12-01|iron,zinc');
      expect(seenUlIdsFor(raw, '2026-12-01'), {'iron', 'zinc'});
      expect(seenUlIdsFor(raw, '2026-12-02'), isEmpty, reason: 'ngày mới: chưa đọc chất nào');
      expect(seenUlIdsFor(null, '2026-12-01'), isEmpty);
    });

    testWidgets('Xem chi tiết rồi quay lại: không thẻ, chuông không huy hiệu; chất mới vượt thì thẻ hiện chất đó; '
        'mở bảng không tính đã đọc; chạm chất trong bảng thì tính', (tester) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _dose(state, 'zinc', 80);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      expect(seeDetail(), findsOneWidget);
      expect((tester.widget<Badge>(_badge).label! as Text).data, '1');

      await tester.tap(seeDetail());
      await tester.pumpAndSettle();
      expect(find.byType(NutrientDetailScreen), findsOneWidget);
      await pageBack(tester);
      await tester.pumpAndSettle();
      expect(seeDetail(), findsNothing, reason: 'kẽm đã đọc');
      expect(_bell, findsOneWidget);
      expect(tester.widget<Badge>(_badge).isLabelVisible, isFalse);

      await _dose(state, 'iron', 60);
      await tester.pumpAndSettle();
      expect(seeDetail(), findsOneWidget, reason: 'sắt mới vượt, chưa đọc');
      expect(find.text('Sắt'), findsWidgets);
      expect((tester.widget<Badge>(_badge).label! as Text).data, '1');

      // Chỉ mở bảng rồi đóng: không đổi.
      await tester.tap(_bell);
      await tester.pumpAndSettle();
      expect(_inSheet(find.text('Vượt giới hạn an toàn (2)')), findsOneWidget, reason: 'bảng vẫn đủ chất đã đọc');
      await tester.tapAt(tester.getTopLeft(find.byType(Scaffold).first) + const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(seeDetail(), findsOneWidget);
      expect((tester.widget<Badge>(_badge).label! as Text).data, '1');

      // Chạm sắt trong bảng.
      await tester.tap(_bell);
      await tester.pumpAndSettle();
      await tester.tap(_inSheet(find.text('Sắt')));
      await tester.pumpAndSettle();
      await pageBack(tester);
      await tester.pumpAndSettle();
      expect(seeDetail(), findsNothing);
      expect(tester.widget<Badge>(_badge).isLabelVisible, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('mở Chi tiết chất từ chỗ khác cũng tính đã đọc', (tester) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _dose(state, 'zinc', 80);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      expect(seeDetail(), findsOneWidget);

      unawaited(GoRouter.of(tester.element(find.byType(FloatingTabBar))).push(AppRoutes.nutrient('zinc')));
      await tester.pumpAndSettle();
      await pageBack(tester);
      await tester.pumpAndSettle();
      expect(seeDetail(), findsNothing);
      expect(tester.widget<Badge>(_badge).isLabelVisible, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ghi bổ sung làm kẽm mới vượt (bảng phản hồi hiện): về Hôm nay không thẻ, không huy hiệu', (
      tester,
    ) async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      final res = await state.supplementDoseRepository.recordDose(
        name: 'Kẽm',
        servings: 1,
        at: clock.now(),
        lines: [_zincLine(80)],
        summaryLabel: 'Kẽm',
      );
      final fb = ((res as Ok<DoseLogOutcome>).value as DoseLogged).feedback;
      expect([for (final f in fb.newUlFlags) f.nutrientId], contains('zinc'));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      expect(seeDetail(), findsNothing);
      expect(_bell, findsOneWidget);
      expect(tester.widget<Badge>(_badge).isLabelVisible, isFalse);
      expect(tester.takeException(), isNull);
    });
  });
}
