// Đánh dấu đã đọc mọi cảnh báo trong bảng chuông (docs/specs/alerts-mark-all-read.md).
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/common/ul_flag_views.dart';

import 'helpers/a11y_exceptions.dart';
import 'helpers/pump_app.dart';

/// Nhật ký trong bộ nhớ mà lần ghi trạng thái giao diện có thể bị lỗi (giả lập ghi "đã đọc" lỗi).
class _FlakyUiStateJournal extends DriftJournalRepository {
  _FlakyUiStateJournal() : super(memoryJournalDatabase());

  bool failUiState = false;

  @override
  Future<void> setUiState(String key, String value) {
    if (failUiState) throw const JournalStorageException('giả lập');
    return super.setUiState(key, value);
  }
}

Future<AppBootstrap> _state(ReferencePack pack, {DriftJournalRepository? repo}) async {
  final state = testApp(pack: pack, repo: repo ?? memoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

Future<void> _dose(AppBootstrap state, String nutrient, double amount) => state.recordDose('Viên $nutrient', [
  IntakeLine(nutrientId: nutrient, source: IntakeSource.supplement, amounts: {nutrient: amount}),
]);

/// Canxi và sắt cùng lúc 07:15: hai lưu ý lịch (như alerts_improve_1_test).
Future<void> _twoNotices(AppBootstrap state) async {
  Future<int> product(String name, String nutrient, String form, double amount, double label) =>
      state.createProductWithIngredientsAndBox(
        name: name,
        countUnit: CountUnit.tablet,
        unitsPerServing: 1,
        ingredients: [
          IngredientDraft(
            nutrientId: nutrient,
            form: form,
            amountPerServing: amount,
            unit: 'mg',
            labelAmount: label,
            labelUnit: 'mg',
            isCompound: label != amount,
            origin: IngredientOrigin.manual,
            confirmed: true,
          ),
        ],
        initialBoxRemaining: 30,
      );
  final ca = await product('Canxi Carbonat 600', 'calcium', 'calcium_carbonate', 600, 1500);
  final fe = await product('Sắt 18', 'iron', 'unknown', 18, 18);
  await state.addSchedule(ca, 435, 1, validFrom: dayKey(state.day));
  await state.addSchedule(fe, 435, 1, validFrom: dayKey(state.day));
}

Finder get _bell => find.byIcon(AppIcons.reminder);
Finder get _badge => find.descendant(of: find.byType(AppBar), matching: find.byType(Badge));
Finder _inSheet(Finder f) => find.descendant(of: find.byType(BottomSheet), matching: f);
Finder get _markAll => _inSheet(find.text('Đánh dấu đã đọc'));

Future<void> _openBell(WidgetTester tester) async {
  await tester.tap(_bell);
  await tester.pumpAndSettle();
}

Future<void> _closeSheet(WidgetTester tester) async {
  await tester.tapAt(const Offset(20, 20));
  await tester.pumpAndSettle();
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  testWidgets('kẽm, sắt vượt và 2 lưu ý: bấm Đánh dấu đã đọc thì nút ẩn, bảng giữ đủ; đóng bảng thì chuông không huy '
      'hiệu, không thẻ; mở lại không có nút; chất mới vượt thì huy hiệu và thẻ hiện lại', (tester) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await _twoNotices(state);
    await _dose(state, 'zinc', 80);
    await _dose(state, 'iron', 60);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    expect((tester.widget<Badge>(_badge).label! as Text).data, '4');
    expect(find.byType(UlFlagRow), findsNWidgets(2), reason: 'khung cảnh báo có cả kẽm và sắt');
    // Khung cảnh báo cao hơn trước (đủ mọi chất vượt): thẻ Lưu ý lịch nằm dưới, cuộn tới.
    await tester.scrollUntilVisible(find.text('Lưu ý lịch'), 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.text('Lưu ý lịch'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Cảnh báo hôm nay ('),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel('Cảnh báo hôm nay: 2 chất vượt giới hạn, 2 lưu ý lịch, 4 mục chưa đọc'),
      findsOneWidget,
    );

    await _openBell(tester);
    expect(_markAll, findsOneWidget);
    expect(find.bySemanticsLabel('Đánh dấu đã đọc mọi cảnh báo và lưu ý hôm nay'), findsOneWidget);
    expect(
      find.descendant(of: _inSheet(find.bySubtype<TextButton>()), matching: find.byIcon(AppIcons.checkAll)),
      findsOneWidget,
      reason: 'nút chữ cạnh tiêu đề có biểu tượng',
    );
    final sheetHeight = tester.getSize(find.byType(BottomSheet)).height;
    final titleTop = tester.getTopLeft(_inSheet(find.text('Cảnh báo hôm nay'))).dy;
    await tester.tap(_markAll);
    await tester.pumpAndSettle();
    expect(_markAll.hitTestable(), findsNothing, reason: 'đọc hết thì ẩn nút');
    expect(tester.getSize(find.byType(BottomSheet)).height, sheetHeight, reason: 'bảng không co lại khi ẩn nút');
    expect(tester.getTopLeft(_inSheet(find.text('Cảnh báo hôm nay'))).dy, titleTop);
    expect(_inSheet(find.text('Cảnh báo hôm nay')), findsOneWidget);
    expect(_inSheet(find.text('Vượt giới hạn an toàn (2)')), findsOneWidget, reason: 'bảng giữ đủ nội dung');
    expect(_inSheet(find.text('Lưu ý lịch hôm nay (2)')), findsOneWidget);

    await _closeSheet(tester);
    expect(_bell, findsOneWidget, reason: 'còn chất vượt và lưu ý thì chuông còn');
    expect(tester.widget<Badge>(_badge).isLabelVisible, isFalse);
    expect(
      find.bySemanticsLabel('Cảnh báo hôm nay: 2 chất vượt giới hạn, 2 lưu ý lịch, đã đọc hết'),
      findsOneWidget,
      reason: 'đọc hết vẫn nói đúng số chất đang vượt',
    );
    expect(find.byType(UlFlagRow), findsNothing, reason: 'không còn thẻ vượt giới hạn');
    expect(find.text('Lưu ý lịch'), findsNothing, reason: 'không còn thẻ Lưu ý lịch');

    await _openBell(tester);
    expect(_markAll, findsNothing, reason: 'huy hiệu 0 thì không có nút');
    await _closeSheet(tester);

    // Selen mới vượt sau khi đánh dấu: huy hiệu 1, thẻ hiện selen.
    await _dose(state, 'selenium', 500);
    await tester.pumpAndSettle();
    expect((tester.widget<Badge>(_badge).label! as Text).data, '1');
    expect(find.byType(UlFlagRow), findsOneWidget);
    expect(find.text('Selen'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bảng ngắn hơn trần chiều cao: bấm thì bảng không co lại (không nháy)', (tester) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await _dose(state, 'zinc', 80);
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    await _openBell(tester);
    final sheet = find.byType(BottomSheet);
    final before = tester.getRect(sheet);
    expect(before.height, lessThan(tester.view.physicalSize.height / tester.view.devicePixelRatio * 0.85));
    await tester.tap(_markAll);
    await tester.pumpAndSettle();
    expect(_markAll.hitTestable(), findsNothing);
    expect(tester.getRect(sheet), before);
  });

  testWidgets('ghi đã đọc lỗi: không báo lỗi, nút và huy hiệu còn; bấm lại khi ghi được thì xong', (tester) async {
    final repo = _FlakyUiStateJournal();
    final state = await _state(pack, repo: repo);
    addTearDown(state.dispose);
    await _dose(state, 'zinc', 80);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    expect((tester.widget<Badge>(_badge).label! as Text).data, '1');

    await _openBell(tester);
    repo.failUiState = true;
    await tester.tap(_markAll);
    await tester.pumpAndSettle();
    expect(_markAll, findsOneWidget, reason: 'ghi lỗi: nút còn để bấm lại');
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isNull);

    repo.failUiState = false;
    await tester.tap(_markAll);
    await tester.pumpAndSettle();
    expect(_markAll.hitTestable(), findsNothing);
    await _closeSheet(tester);
    expect(tester.widget<Badge>(_badge).isLabelVisible, isFalse);
  });

  testWidgets('cỡ chữ 200%: nút xuống dòng dưới tiêu đề, không tràn; trợ năng qua', (tester) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await _twoNotices(state);
    await _dose(state, 'zinc', 80);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    await _openBell(tester);
    expect(_markAll, findsOneWidget);
    final title = tester.getRect(_inSheet(find.text('Cảnh báo hôm nay')));
    final button = tester.getRect(_markAll);
    expect(button.top, greaterThanOrEqualTo(title.bottom - 1), reason: 'nút nằm dưới tiêu đề');
    final handle = tester.ensureSemantics();
    await expectLater(tester, meetsGuideline(appTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    // Nút có nhãn đọc riêng vẫn bấm được bằng trình đọc màn hình (kiểm toán S24 22/12/2026, mục 8).
    await expectLater(tester, meetsGuideline(const ButtonTapGuideline()));
    handle.dispose();
    expect(tester.takeException(), isNull);
  });

  test('sang ngày mới: chất vượt thành chưa đọc, huy hiệu đếm lại', () async {
    final day1 = DateTime(2026, 12, 2, 12);
    var now = day1;
    await withClock(Clock(() => now), () async {
      final state = await _state(pack);
      addTearDown(state.dispose);
      await _dose(state, 'zinc', 80);
      final vm = testTodayViewModel(state);
      await pumpEventQueue();
      expect(vm.alertsBadgeCount, 1);
      await vm.markAllAlertsRead();
      await pumpEventQueue();
      expect(vm.alertsBadgeCount, 0);

      now = day1.add(const Duration(days: 1));
      await state.setDay(now);
      await _dose(state, 'zinc', 80);
      await pumpEventQueue();
      expect(vm.alertsBadgeCount, 1, reason: 'ngày mới: kẽm vượt lại thành chưa đọc');
    });
  });
}
