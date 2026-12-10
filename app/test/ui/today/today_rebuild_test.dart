// Màn Hôm nay chỉ dựng lại phần đổi (đặc tả today-screen-refactor): đếm số lần dựng lại từng thẻ qua
// `debugOnRebuildDirtyWidget` (chỉ có ở bản debug, đủ cho test).
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/design_system/tokens.dart';

import '../../helpers/pump_app.dart';

// `ListView` của Hôm nay dựng lại nghĩa là cả màn dựng lại.
const _watched = ['ListView', 'TodayNutrientSection', 'EnergyAndMacroCard', 'NutrientGroupList', 'WaterCard'];

Future<AppBootstrap> _pump(WidgetTester tester, ReferencePack pack) async {
  final state = testApp(pack: pack, repo: InMemoryJournalRepository());
  addTearDown(state.dispose);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  final now = clock.now();
  await state.addItem(
    IntakeItem(
      label: 'Cơm',
      source: IntakeSource.food,
      meal: MealSlot.lunch,
      at: now,
      nutrients: const {'energyKcal': 300, 'calcium': 100},
    ),
  );
  await state.addWater(now, 200);
  await tester.binding.setSurfaceSize(const Size(412, 3000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await pumpWholeWellApp(tester, state);
  await tester.pumpAndSettle();
  return state;
}

/// Đếm số lần dựng lại các thẻ trong [_watched] khi chạy [action].
Future<Map<String, int>> _rebuilds(WidgetTester tester, Future<void> Function() action) async {
  final counts = {for (final n in _watched) n: 0};
  debugOnRebuildDirtyWidget = (e, _) {
    final n = e.widget.runtimeType.toString();
    if (counts.containsKey(n)) counts[n] = counts[n]! + 1;
  };
  try {
    await action();
    await tester.pumpAndSettle();
  } finally {
    debugOnRebuildDirtyWidget = null;
  }
  return counts;
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  testWidgets('ghi thêm nước: chỉ thẻ Nước dựng lại', (tester) async {
    await _pump(tester, pack);
    final counts = await _rebuilds(tester, () => tester.tap(find.widgetWithText(FilledButton, '+50 ml')));
    expect(counts, {
      'ListView': 0,
      'TodayNutrientSection': 0,
      'EnergyAndMacroCard': 0,
      'NutrientGroupList': 0,
      'WaterCard': 1,
    });
  });

  testWidgets('đổi bộ lọc vi chất: chỉ danh sách vi chất dựng lại, không dựng lại cả màn', (tester) async {
    await _pump(tester, pack);
    final counts = await _rebuilds(tester, () => tester.tap(find.widgetWithText(PillChip, 'Có bổ sung')));
    expect(counts['ListView'], 0);
    expect(counts['EnergyAndMacroCard'], 0);
    expect(counts['WaterCard'], 0);
    expect(counts['TodayNutrientSection'], greaterThan(0));
  });

  testWidgets('cài đặt đổi mà báo cáo không tính lại: thẻ Năng lượng và danh sách vi chất không dựng lại', (
    tester,
  ) async {
    final state = await _pump(tester, pack);
    final counts = await _rebuilds(tester, () => state.settingsRepository.setHiddenDoseSlot('2000-01-01|480'));
    expect(counts['ListView'], greaterThan(0), reason: 'màn có nghe cài đặt');
    expect(counts['EnergyAndMacroCard'], 0);
    expect(counts['NutrientGroupList'], 0);
  });

  testWidgets('ghi món: báo cáo tính lại, thẻ Năng lượng và danh sách vi chất dựng lại với số mới', (tester) async {
    final state = await _pump(tester, pack);
    final counts = await _rebuilds(
      tester,
      () => state.addItem(
        IntakeItem(
          label: 'Sữa',
          source: IntakeSource.food,
          meal: MealSlot.snack,
          at: clock.now(),
          nutrients: const {'energyKcal': 100, 'calcium': 300},
        ),
      ),
    );
    expect(counts['EnergyAndMacroCard'], greaterThan(0));
    expect(counts['NutrientGroupList'], greaterThan(0));
  });

  testWidgets('cuộn xa rồi quay lại: bộ lọc vi chất vẫn giữ', (tester) async {
    await _pump(tester, pack);
    await tester.binding.setSurfaceSize(const Size(412, 700));
    await tester.pumpAndSettle();
    final chip = find.widgetWithText(PillChip, 'Có bổ sung');
    await tester.scrollUntilVisible(chip, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -6000));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 6000));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(chip, 200, scrollable: find.byType(Scrollable).first);
    expect(tester.widget<PillChip>(chip).selected, isTrue);
  });
}
