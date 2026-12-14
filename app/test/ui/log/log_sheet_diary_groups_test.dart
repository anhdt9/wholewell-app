// Bảng Ghi bốn ô; Nhật ký nhóm món theo bữa.
// (Tách từ `secondary_screens_refresh_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/common/log_sheet.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/diary/widgets/diary_screen.dart';

import '../../helpers/pump_app.dart';

Future<AppBootstrap> _makeReadyState(ReferencePack pack, {bool hideCalories = false}) async {
  final repo = memoryJournalRepository();
  final state = testApp(pack: pack, repo: repo);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  await state.setHideCalories(hideCalories);
  return state;
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  testWidgets('LogSheet 4 ô và DiaryScreen nhóm món ăn theo bữa', (tester) async {
    // Màn đủ cao để cả nhật ký nằm trên nút nổi: kiểm tương phản không lấy nhầm màu nút nổi đè lên chữ.
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final state = await _makeReadyState(pack);
    addTearDown(state.dispose);

    await state.addItem(
      const IntakeItem(
        label: 'Bánh mì',
        source: IntakeSource.food,
        meal: MealSlot.breakfast,
        nutrients: {'energyKcal': 250, 'protein_g': 8, 'fat_g': 6, 'carb_g': 40},
      ),
    );
    await state.addItem(
      const IntakeItem(
        label: 'Cơm gà',
        source: IntakeSource.food,
        meal: MealSlot.lunch,
        nutrients: {'energyKcal': 520, 'protein_g': 30, 'fat_g': 16, 'carb_g': 60},
      ),
    );

    await pumpApp(
      tester,
      state,
      Scaffold(
        body: DiaryScreen(viewModel: testDiaryViewModel(state)),
        floatingActionButton: Builder(
          builder: (ctx) => FloatingActionButton(
            tooltip: 'Ghi',
            onPressed: () => unawaited(showLogSheet(ctx, day: state.viewedDay.day)),
            child: const Icon(AppIcons.add),
          ),
        ),
      ),
    );

    expect(find.text('Bữa sáng'), findsOneWidget);
    expect(find.text('Bữa trưa'), findsOneWidget);
    expect(find.text('Bánh mì'), findsOneWidget);
    expect(find.text('Cơm gà'), findsOneWidget);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('Món ăn'), findsAtLeastNWidgets(1));
    expect(find.text('Bổ sung'), findsAtLeastNWidgets(1));
    expect(find.text('Nước'), findsAtLeastNWidgets(1));
    expect(find.text('Buổi tập'), findsAtLeastNWidgets(1));
  });
}
