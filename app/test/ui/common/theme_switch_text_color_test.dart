// Chữ đổi màu khi chuyển Sáng, Tối.
// (Tách từ `audit_flutter_best_practices_2026_12_08_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/design_system/tokens.dart';

import '../../helpers/pump_app.dart';

const _profile = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active);

Future<AppBootstrap> _readyState({FakeNotificationService? notifications}) async {
  final state = testApp(notifications: notifications);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(_profile);
  return state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('mục 4.1: chữ "không có vi chất" của bộ lọc đổi màu khi chuyển Sáng sang Tối', (tester) async {
    final state = await _readyState();
    addTearDown(state.dispose);
    final home = testTodayScreen(state);
    await tester.pumpWidget(wrapApp(state, home));
    await tester.pumpAndSettle();
    final chip = find.widgetWithText(PillChip, 'Vượt giới hạn an toàn');
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    final empty = find.text('Không có vi chất nào thuộc mục lọc này.');
    expect(tester.widget<Text>(empty).style?.color, buildWholeWellTheme(Brightness.light).colorScheme.onSurfaceVariant);

    await tester.pumpWidget(wrapApp(state, home, brightness: Brightness.dark));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(empty).style?.color, buildWholeWellTheme(Brightness.dark).colorScheme.onSurfaceVariant);
  });
}
