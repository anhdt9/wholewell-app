// Chào mừng và thanh tiến độ các bước.
// (Tách từ `secondary_screens_refresh_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/onboarding/widgets/onboarding_flow.dart';

import '../../helpers/pump_app.dart';

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  testWidgets('OnboardingFlow Chào mừng có huy hiệu và bước 1/3 có thanh tiến độ 3 đoạn', (tester) async {
    final repo = memoryJournalRepository();
    final state = testApp(pack: pack, repo: repo);
    await state.start();
    addTearDown(state.dispose);

    await pumpApp(tester, state, OnboardingFlow(viewModel: testOnboardingViewModel(state)));

    expect(find.byType(CustomPaint), findsWidgets);
    // Ba cam kết trong một thẻ nhóm, mỗi cam kết một dòng có ô biểu tượng.
    expect(find.descendant(of: find.byType(GroupCard), matching: find.byType(ListRow)), findsNWidgets(3));

    await tester.tap(find.text('Bắt đầu'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Bước 1 trên 3'), findsOneWidget);
  });
}
