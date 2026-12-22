// Đặc tả ui-fixes-batch-3, mục D: trình đọc màn hình đọc tiêu đề "Vi chất" trước, không đọc chú giải màu "Thực phẩm",
// "Bổ sung" (trước đây chữ chú giải gộp vào nút của cả mục nên được đọc trước tiêu đề).
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart' show OnboardingStep, memoryJournalRepository;
import 'package:wholewell/ui/today/widgets/nutrient_section.dart';

import '../../helpers/pump_app.dart';

void main() {
  testWidgets('mục Vi chất: "Vi chất" là nhãn đọc đầu tiên, không đọc chú giải màu; chú giải vẫn hiện', (tester) async {
    final semantics = tester.ensureSemantics();
    usePhoneViewport(tester, size: const Size(384, 4000));
    final repo = memoryJournalRepository();
    await repo.saveProfile(const Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65));
    await repo.saveOnboardingStep(OnboardingStep.done);
    final state = testApp(repo: repo);
    addTearDown(state.dispose);
    await state.start();
    await state.addItem(const IntakeItem(label: 'Món thử', source: IntakeSource.food, nutrients: {'iron': 5}));
    await pumpApp(tester, state, testTodayScreen(state));

    final section = find.byType(TodayNutrientSection);
    expect(find.descendant(of: section, matching: find.text('Thực phẩm')), findsOneWidget);
    expect(find.descendant(of: section, matching: find.text('Bổ sung')), findsOneWidget);

    // Nhãn của nút ngữ nghĩa bao cả mục và các nút con, theo thứ tự trình đọc màn hình đi qua.
    final labels = <String>[];
    void walk(SemanticsNode node) {
      if (node.label.isNotEmpty) labels.add(node.label);
      for (final child in node.debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder)) {
        walk(child);
      }
    }

    walk(tester.getSemantics(find.descendant(of: section, matching: find.text('Vi chất'))).parent!);
    expect(labels.first, 'Vi chất');
    expect(labels.where((l) => l.contains('Thực phẩm') || l == 'Bổ sung'), isEmpty);
    semantics.dispose();
  });
}
