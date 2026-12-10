// Gộp tab Hôm nay và Nhật ký, PR 1 (docs/specs/today-diary-merge.md): mục "Đã ghi hôm nay" và màn Nhật ký ngày.
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/diary/widgets/diary_day_screen.dart';
import 'package:wholewell/ui/diary/widgets/diary_recent_section.dart';
import 'package:wholewell/ui/log/widgets/water_log_screen.dart';
import 'package:wholewell/ui/core/floating_tab_bar.dart';

import 'helpers/pump_app.dart';

final _now = clock.now();
final _today = DateTime(_now.year, _now.month, _now.day);
DateTime _at(int h, [int m = 0]) => _today.add(Duration(hours: h, minutes: m));

Future<AppBootstrap> _state(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: InMemoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

Future<void> _food(AppBootstrap state, String name, DateTime at) => state.addItem(
  IntakeItem(
    label: name,
    source: IntakeSource.food,
    meal: MealSlot.lunch,
    at: at,
    nutrients: const {'energyKcal': 200, 'protein': 5, 'fat': 5, 'carbohydrate': 30},
  ),
);

/// Cuộn Hôm nay tới mục "Đã ghi …".
Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
}

Finder _section(String header) => find.ancestor(of: find.text(header), matching: find.byType(Column)).first;

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  testWidgets('PR 2: thanh dưới còn 3 tab Hôm nay, Bổ sung, Tôi; không còn tab Nhật ký', (tester) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    final bar = find.byType(FloatingTabBar);
    expect(tester.widget<FloatingTabBar>(bar).items, hasLength(3));
    for (final label in ['Hôm nay', 'Bổ sung', 'Tôi']) {
      expect(find.descendant(of: bar, matching: find.text(label)), findsOneWidget);
    }
    expect(find.descendant(of: bar, matching: find.text('Nhật ký')), findsNothing);
    // Bổ sung có nút nổi thêm sản phẩm, Tôi không có nút nổi.
    await tester.tap(find.descendant(of: bar, matching: find.text('Bổ sung')));
    await tester.pumpAndSettle();
    expect(find.text('Thêm sản phẩm'), findsOneWidget);
    await tester.tap(find.descendant(of: bar, matching: find.text('Tôi')));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ngày chưa ghi gì: không có mục Đã ghi', (tester) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(find.text('Đã ghi hôm nay'), findsNothing);
    expect(find.text('Mở Nhật ký ngày'), findsNothing);
  });

  testWidgets('3 lần ghi mới nhất, mới nhất trên; dưới thẻ Năng lượng; "Xem tất cả (8)" mở Nhật ký ngày', (
    tester,
  ) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    for (var i = 0; i < 6; i++) {
      await _food(state, 'Món $i', _at(1 + i));
    }
    await state.addWater(_at(7, 30), 200);
    await _food(state, 'Món mới nhất', _at(8));
    await tester.binding.setSurfaceSize(const Size(412, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.text('Xem tất cả (8)'));

    expect(find.text('Đã ghi hôm nay'), findsOneWidget);
    // 3 thay vì 6 từ đặc tả today-compact, phần 2.
    final names = ['Món mới nhất', '200 ml', 'Món 5'];
    // Chỉ tìm trong mục này: thẻ Nước phía trên cũng ghi "200 ml".
    Finder inRecent(String text) => find.descendant(of: find.byType(DiaryRecentSection), matching: find.text(text));
    for (final n in names) {
      expect(inRecent(n), findsOneWidget, reason: n);
    }
    expect(inRecent('Món 4'), findsNothing, reason: 'chỉ 3 lần mới nhất');
    for (var i = 1; i < names.length; i++) {
      expect(
        tester.getTopLeft(inRecent(names[i])).dy,
        greaterThan(tester.getTopLeft(inRecent(names[i - 1])).dy),
        reason: 'mới nhất ở trên',
      );
    }
    expect(inRecent('Nước uống'), findsOneWidget, reason: 'dòng phụ cho biết là nước');
    expect(
      tester.getTopLeft(find.text('Đã ghi hôm nay')).dy,
      greaterThan(tester.getTopLeft(find.text('Năng lượng đến từ', skipOffstage: false).first).dy),
      reason: 'dưới thẻ Năng lượng',
    );

    await tester.tap(find.text('Xem tất cả (8)'));
    await tester.pumpAndSettle();
    expect(find.byType(DiaryDayScreen), findsOneWidget);
    expect(find.text('Nhật ký, hôm nay ${_today.day}/${_today.month}'), findsOneWidget);
    expect(find.text('Món 1'), findsOneWidget, reason: 'Nhật ký ngày có đủ');
    expect(find.widgetWithText(PillChip, 'Món ăn'), findsOneWidget);

    await pageBack(tester);
    await tester.pumpAndSettle();
    expect(find.byType(DiaryDayScreen), findsNothing);
    expect(find.text('Xem tất cả (8)'), findsOneWidget, reason: 'quay lại đúng vị trí cuộn');
    expect(tester.takeException(), isNull);
  });

  testWidgets('ít lần ghi: "Mở Nhật ký ngày"; chạm dòng nước mở màn sửa; vuốt xóa có Hoàn tác', (tester) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await _food(state, 'Cơm gà', _at(1));
    await state.addWater(_at(2), 300);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.text('Mở Nhật ký ngày'));
    expect(find.descendant(of: _section('Đã ghi hôm nay'), matching: find.text('Cơm gà')), findsOneWidget);

    await tester.tap(find.text('300 ml'));
    await tester.pumpAndSettle();
    expect(find.byType(WaterLogScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(WaterLogScreen), findsNothing);

    await tester.drag(find.text('Cơm gà'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Cơm gà'), findsNothing);
    expect(find.textContaining('Đã xóa'), findsOneWidget);
    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.text('Cơm gà'));
    expect(find.text('Cơm gà'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('đổi ngày ở Nhật ký ngày thì Hôm nay cũng đổi; tiêu đề mục ghi ngày', (tester) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    final yesterday = _today.subtract(const Duration(days: 1));
    await _food(state, 'Món hôm nay', _at(1));
    await _food(state, 'Món hôm qua', yesterday.add(const Duration(hours: 12)));
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.text('Mở Nhật ký ngày'));
    await tester.tap(find.text('Mở Nhật ký ngày'));
    await tester.pumpAndSettle();

    // Thanh trên chỉ có quay lại và ngày (chủ dự án chọn 08/12/2026): không ‹ › hay ».
    expect(find.byTooltip('Ngày trước'), findsNothing);
    expect(find.byTooltip('Ngày sau'), findsNothing);
    expect(find.byTooltip('Về hôm nay'), findsNothing);
    // Chạm ngày mở lịch, gõ ngày hôm qua.
    await tester.tap(find.text('Nhật ký, hôm nay ${_today.day}/${_today.month}'));
    await tester.pumpAndSettle();
    expect(find.text('Chọn ngày'), findsOneWidget);
    await tester.tap(find.byTooltip('Gõ ngày'));
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    await tester.enterText(field, MaterialLocalizations.of(tester.element(field)).formatCompactDate(yesterday));
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Về hôm nay'), findsNothing);
    expect(find.text('Nhật ký, hôm qua ${yesterday.day}/${yesterday.month}'), findsOneWidget);
    expect(find.text('Món hôm qua'), findsOneWidget);
    expect(find.descendant(of: find.byType(FloatingActionButton), matching: find.text('Sửa')), findsOneWidget);

    await pageBack(tester);
    await tester.pumpAndSettle();
    expect(state.isViewingToday, isFalse);
    await _scrollTo(tester, find.text('Đã ghi ngày ${yesterday.day}/${yesterday.month}'));
    expect(find.text('Món hôm qua'), findsOneWidget);
    expect(find.text('Món hôm nay'), findsNothing);
  });

  testWidgets('chữ 200% ở 360 dp: mục Đã ghi và Nhật ký ngày không tràn', (tester) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    for (var i = 0; i < 8; i++) {
      await _food(state, 'Bún chả Hà Nội phần lớn $i', _at(1 + i));
    }
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpWholeWellApp(tester, state, textScale: 2);
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.text('Xem tất cả (8)'));
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Xem tất cả (8)'));
    await tester.pumpAndSettle();
    expect(find.byType(DiaryDayScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
