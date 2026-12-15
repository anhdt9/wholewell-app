// Xóa có Hoàn tác.
// (Tách từ `audit_decisions_2026_12_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';

import '../../helpers/pump_app.dart';

const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.active,
);

Future<AppBootstrap> _readyState(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: memoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(_profile);
  return state;
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  group('T2. Xóa có Hoàn tác', () {
    Future<AppBootstrap> diaryState(WidgetTester tester) async {
      final state = await _readyState(pack);
      addTearDown(state.dispose);
      await state.addItem(const IntakeItem(label: 'Phở bò', source: IntakeSource.food, nutrients: {'energyKcal': 450}));
      await state.addWater(clock.now(), 250);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      await openDiaryDay(tester);
      await tester.pumpAndSettle();
      return state;
    }

    testWidgets('vuốt món ở Nhật ký: xóa ngay, không hỏi; Hoàn tác trả lại; thông báo tự đóng sau 3 giây', (
      tester,
    ) async {
      final state = await diaryState(tester);
      await tester.drag(find.text('Phở bò'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(find.text('Phở bò'), findsNothing);
      expect(find.text('Đã xóa Phở bò'), findsOneWidget);
      expect(await state.todayFoods(), isEmpty, reason: 'xóa ngay trong CSDL');
      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect(find.text('Phở bò'), findsOneWidget);
      expect(await state.todayFoods(), hasLength(1));

      await tester.drag(find.text('Phở bò'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Đã xóa Phở bò'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing, reason: 'có nút vẫn tự đóng sau 3 giây');
      expect(await state.todayFoods(), isEmpty);
      expect(find.text('Phở bò'), findsNothing);
    });

    testWidgets('nước cũng vuốt xóa được; xóa toàn bộ dữ liệu thì đóng thông báo, không còn Hoàn tác', (tester) async {
      final state = await diaryState(tester);
      await tester.drag(find.text('250 ml'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(find.text('Đã xóa 250 ml nước'), findsOneWidget);
      expect(await state.todayWaters(), isEmpty);

      await state.clear();
      await tester.pumpAndSettle();
      expect(find.text('Đã xóa 250 ml nước'), findsNothing);
      expect(find.text('Hoàn tác'), findsNothing);
    });

    testWidgets('mỗi dòng có thao tác trợ năng "Xóa" thay cho vuốt', (tester) async {
      final semantics = tester.ensureSemantics();
      final state = await diaryState(tester);
      final node = tester.getSemantics(find.text('Phở bò'));
      final actions = <String>[];
      SemanticsNode? n = node;
      while (n != null && actions.isEmpty) {
        final data = n.getSemanticsData();
        for (final id in data.customSemanticsActionIds ?? const <int>[]) {
          actions.add(CustomSemanticsAction.getAction(id)!.label!);
        }
        n = n.parent;
      }
      expect(actions, contains('Xóa'));
      semantics.dispose();
      expect(await state.todayFoods(), hasLength(1));
    });

    testWidgets('Sửa món: bấm Xóa không hỏi, đóng màn, Nhật ký hiện "Đã xóa …" với Hoàn tác', (tester) async {
      final state = await diaryState(tester);
      await tester.tap(find.text('Phở bò'));
      await tester.pumpAndSettle();
      final delete = find.text('Xóa khỏi nhật ký');
      await tester.scrollUntilVisible(delete, 200, scrollable: find.byType(Scrollable).last);
      await tester.tap(delete);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Đã xóa Phở bò'), findsOneWidget);
      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect(await state.todayFoods(), hasLength(1));
      expect(find.text('Phở bò'), findsOneWidget);
    });
  });
}
