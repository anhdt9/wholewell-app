// Rà mật độ thông tin 09/12/2026 (docs/design/audit-density-2026-12-09.md), PR 1 ở màn Hôm nay: D1 lề trên danh sách 8,
// D3 vòng calo cạnh số ở 360 dp, D4 dòng vi chất (nay trong một thẻ, nền xen kẽ, đệm dọc 8),
// D6 lưu ý cuối trang hai dòng kèm nút "Nguồn số liệu". D2 (thanh trên) kiểm ở date_bar_title_test,
// front_screens_refresh_test. Đo bằng phông thật của app (số dòng, bề ngang).
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart' show OnboardingStep, memoryJournalRepository;
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/core/floating_tab_bar.dart';
import 'package:wholewell/ui/me/widgets/sources_screen.dart';
import 'package:wholewell/ui/today/widgets/nutrient_group_list.dart';
import 'package:wholewell/ui/today/widgets/today_screen.dart';

import '../../helpers/golden.dart';
import '../../helpers/pump_app.dart';

const _profile = Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65);
const _disclaimer = 'Chỉ để tham khảo, không thay chẩn đoán hay tư vấn của bác sĩ.';

Future<AppBootstrap> _state() async {
  final repo = memoryJournalRepository();
  await repo.saveProfile(_profile);
  await repo.saveHideCalories(false);
  await repo.saveOnboardingStep(OnboardingStep.done);
  final state = testApp(repo: repo);
  addTearDown(state.dispose);
  await state.start();
  await state.addItem(
    const IntakeItem(
      label: 'Cơm trưa',
      source: IntakeSource.food,
      meal: MealSlot.lunch,
      nutrients: {'energyKcal': 1000, 'protein': 50, 'fat': 30, 'carbohydrate': 132.5},
    ),
  );
  return state;
}

/// Màn Hôm nay rộng [width], cao đủ để dựng mọi thẻ.
Future<AppBootstrap> _pumpToday(WidgetTester tester, {double width = 360, double textScale = 1}) async {
  usePhoneViewport(tester, size: Size(width, 4000));
  final state = await _state();
  await pumpApp(tester, state, testTodayScreen(state), textScale: textScale);
  return state;
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets(
    'D1: danh sách Hôm nay đệm trên 8 như tab Bổ sung; cuộn hết thì dòng cuối nằm trên nút nổi, không hở thừa',
    (tester) async {
      await _pumpToday(tester);
      final list = tester.widget<ListView>(
        find.descendant(of: find.byType(TodayScreen), matching: find.byType(ListView)).first,
      );
      final padding = list.padding! as EdgeInsets;
      expect(padding.top, 8);

      usePhoneViewport(tester, size: const Size(360, 800));
      // Trong màn chính: nút tròn cùng hàng với thanh tab, MediaQuery đã tính cả hàng (floating-nav).
      final state = await _state();
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      final page = find.descendant(of: find.byType(TodayScreen), matching: find.byType(ListView)).first;
      for (var i = 0; i < 12; i++) {
        await tester.drag(page, const Offset(0, -900));
        await tester.pumpAndSettle();
      }
      // Cuộn lên một chút cho thanh tab hiện lại, rồi về đúng cuối trang.
      await tester.drag(page, const Offset(0, 30));
      await tester.pumpAndSettle();
      final position = Scrollable.of(tester.element(find.text('Nguồn số liệu ›'))).position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      final last = tester.getRect(find.text('Nguồn số liệu ›')).bottom;
      final action = tester.getRect(find.byType(FloatingTabAction)).top;
      expect(last, lessThanOrEqualTo(action));
      expect(action - last, lessThan(64), reason: 'không chừa hai lần');
    },
  );

  testWidgets('tiêu đề "Vi chất", "Đã ghi hôm nay" cách thẻ phía trên 16 như ở các màn khác', (tester) async {
    usePhoneViewport(tester, size: const Size(360, 4000));
    final state = await _state();
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    final water = tester.getRect(cardOf(find.text('Nước uống')));
    final energy = tester.getRect(cardOf(find.text('Năng lượng')));
    // Hàng "Vi chất" cao bằng nút chọn (36), chữ tiêu đề ở giữa hàng.
    expect(tester.getRect(find.byType(PillSegmented<bool>)).top - water.bottom, 16);
    expect(tester.getRect(find.text('Đã ghi hôm nay')).top - energy.bottom, 16);
  });

  group('D3: vòng calo', () {
    Rect gauge(WidgetTester tester) => tester.getRect(find.byType(EnergyArcGauge));
    Rect goal(WidgetTester tester) => tester.getRect(find.text('Mục tiêu calo'));

    testWidgets('360 dp, chữ 100%: vòng 112 dp đặt cạnh số', (tester) async {
      await _pumpToday(tester);
      expect(tester.widget<EnergyArcGauge>(find.byType(EnergyArcGauge)).size, 112);
      expect(goal(tester).left, greaterThan(gauge(tester).right), reason: 'số bên phải vòng');
      expect(goal(tester).top, lessThan(gauge(tester).bottom), reason: 'cùng hàng với vòng');
      expect(tester.takeException(), isNull);
    });

    testWidgets('412 dp: vòng 128 dp cạnh số', (tester) async {
      await _pumpToday(tester, width: 412);
      expect(tester.widget<EnergyArcGauge>(find.byType(EnergyArcGauge)).size, 128);
      expect(goal(tester).left, greaterThan(gauge(tester).right));
    });

    testWidgets('360 dp, chữ 130%: vòng trên, số dưới, không tràn', (tester) async {
      await _pumpToday(tester, textScale: 1.3);
      expect(goal(tester).top, greaterThan(gauge(tester).bottom));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('thẻ Nước ở 360 dp: hai nút ghi nhanh cùng hàng với lượng và không rớt hàng khi lượng thêm chữ số', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(360, 4000));
    final state = await _state();
    await pumpApp(tester, state, testTodayScreen(state));
    final card = cardOf(find.text('Nước uống'));
    final quick = find.widgetWithText(FilledButton, '+50 ml');
    final other = find.widgetWithText(OutlinedButton, 'Khác…');
    final height = tester.getSize(card).height;
    expect(height, lessThanOrEqualTo(104), reason: 'ba hàng sát nhau trong đệm 12');
    // 100 ml -> 950 ml -> qua mốc 1.000 ml (1.250 ml), nút luôn cùng hàng với lượng và không nhảy xuống hàng dưới.
    for (final (added, total) in [(100.0, '100 ml'), (850.0, '950 ml'), (300.0, '1.250 ml')]) {
      await state.addWater(clock.now(), added);
      await tester.pumpAndSettle();
      final amount = tester.getRect(find.text(total));
      final quickRect = tester.getRect(quick);
      expect(amount.right, lessThan(quickRect.left), reason: total);
      expect(quickRect.center.dy, moreOrLessEquals(amount.center.dy, epsilon: 1), reason: total);
      expect(tester.getRect(other).center.dy, moreOrLessEquals(amount.center.dy, epsilon: 1), reason: total);
      expect(tester.getSize(card).height, height, reason: total);
    }
  });

  testWidgets('thẻ Nước ở 412 dp: hai nút cách khối lượng đúng 30 dp và vừa 1 hàng kể cả ở cỡ chữ 115%', (
    tester,
  ) async {
    for (final scale in [1.0, 1.15]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      usePhoneViewport(tester, size: const Size(412, 4000));
      final state = await _state();
      await state.addWater(clock.now(), 100);
      await pumpApp(tester, state, testTodayScreen(state));
      final card = cardOf(find.text('Nước uống'));
      final amount = tester.getRect(find.text('100 ml'));
      final quick = tester.getRect(find.widgetWithText(FilledButton, '+50 ml'));
      final other = tester.getRect(find.widgetWithText(OutlinedButton, 'Khác…'));
      final chevron = tester.getRect(find.descendant(of: card, matching: find.byIcon(AppIcons.chevronRight)));
      expect(quick.center.dy, moreOrLessEquals(amount.center.dy, epsilon: 1), reason: 'scale=$scale');
      expect(other.center.dy, moreOrLessEquals(amount.center.dy, epsilon: 1), reason: 'scale=$scale');
      expect(quick.left - amount.right, lessThanOrEqualTo(30.5), reason: 'scale=$scale');
      expect(quick.left - amount.right, greaterThanOrEqualTo(scale == 1.0 ? 29.5 : 20), reason: 'scale=$scale');
      expect(other.right, lessThan(chevron.left), reason: 'scale=$scale');
    }
  });

  testWidgets(
    'D4: mọi dòng trong một thẻ, chữ cách mép thẻ 12; hai khối liền nhau khác nền, chữ và thanh cách mép nền 8',
    (tester) async {
      await _pumpToday(tester);
      final list = find.byType(NutrientGroupList);
      final card = tester.getRect(find.descendant(of: list, matching: find.byType(GroupCard)));
      expect(card.left, 16);
      final rows = find.byType(NutrientRow);
      Rect nameOf(int i) => tester.getRect(find.descendant(of: rows.at(i), matching: find.byType(Text)).first);
      expect(nameOf(0).left, card.left + 12);
      expect(nameOf(1).left, card.left + 12);
      expect(tester.getTopLeft(find.text('Vitamin tổng hợp')).dx, card.left + 12, reason: 'dòng nhóm thẳng cột');
      // Thanh 8 dp nằm giữa khung 14 (chừa 3 mỗi phía cho vạch mốc).
      final bar = tester.getRect(find.descendant(of: rows.at(0), matching: find.byType(TwoSegmentProgressBar)));
      expect(
        tester.widgetList<TwoSegmentProgressBar>(
          find.descendant(of: list, matching: find.byType(TwoSegmentProgressBar)),
        ),
        everyElement(isA<TwoSegmentProgressBar>().having((b) => b.outlined, 'viền trên nền màu', isTrue)),
      );
      Finder blockOf(Finder row) => find.ancestor(of: row, matching: find.byType(ColoredBox)).first;
      final (a, b) = (blockOf(rows.at(0)), blockOf(rows.at(1)));
      expect(tester.getRect(b).top, tester.getRect(a).bottom, reason: 'hai khối liền nhau');
      expect(tester.widget<ColoredBox>(a).color, isNot(tester.widget<ColoredBox>(b).color));
      expect(tester.getRect(a).bottom - bar.bottom, 8);
      expect(nameOf(1).top - tester.getRect(b).top, moreOrLessEquals(8, epsilon: 1));
    },
  );

  group('D6: lưu ý cuối trang', () {
    testWidgets('chữ 100%, 360 dp và 412 dp: câu lưu ý hai dòng, nút "Nguồn số liệu ›" cùng hàng', (tester) async {
      for (final width in [360.0, 412.0]) {
        await _pumpToday(tester, width: width);
        final note = tester.getRect(find.text(_disclaimer));
        final button = tester.getRect(find.widgetWithText(TextButton, 'Nguồn số liệu ›'));
        // bodySmall cao 16 dp mỗi dòng; trước đây bốn dòng có cả tên nguồn.
        expect(note.height, lessThanOrEqualTo(2 * 16 + 0.5), reason: '$width dp');
        expect(button.left, greaterThanOrEqualTo(note.right), reason: '$width dp');
        expect(button.center.dy, moreOrLessEquals(note.center.dy, epsilon: 1), reason: '$width dp');
      }
      expect(find.textContaining('NASEM'), findsNothing, reason: 'tên nguồn đầy đủ ở màn Nguồn số liệu');
      // Trình đọc màn hình đọc "Nguồn số liệu", không đọc dấu ›.
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Nguồn số liệu'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('360 dp, chữ 200%: nút xuống dưới câu lưu ý, không tràn', (tester) async {
      await _pumpToday(tester, textScale: 2);
      final note = tester.getRect(find.text(_disclaimer));
      final button = tester.getRect(find.widgetWithText(TextButton, 'Nguồn số liệu ›'));
      expect(button.top, greaterThanOrEqualTo(note.bottom));
      expect(button.right, lessThanOrEqualTo(360));
      expect(tester.takeException(), isNull);
    });

    testWidgets('chạm "Nguồn số liệu" mở màn Nguồn số liệu', (tester) async {
      usePhoneViewport(tester);
      final state = await _state();
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      final button = find.widgetWithText(TextButton, 'Nguồn số liệu ›');
      await tester.scrollUntilVisible(button, 300, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(SourcesScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
