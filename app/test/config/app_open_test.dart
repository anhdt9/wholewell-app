// Lúc mở app.
// (Tách từ `audit_ux_2026_12_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/status/view_models/data_status_view_model.dart';
import 'package:wholewell/ui/status/widgets/data_status_screen.dart';

import '../../testing/fakes/fake_backup_repository.dart';
import '../../testing/fakes/fake_onboarding_repository.dart';
import '../helpers/pump_app.dart';

void main() {
  group('C. Lúc mở app', () {
    testWidgets('màn đang tải: 300 ms đầu không có vòng xoay', (tester) async {
      final vm = DataStatusViewModel(
        status: DataStatus.loading,
        onboarding: FakeOnboardingRepository(),
        backup: FakeBackupRepository(),
      );
      addTearDown(vm.dispose);
      await pumpScreen(tester, DataStatusScreen(viewModel: vm), settle: false);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    test('màn chờ Android dùng màu nền của app ở cả chế độ sáng và tối', () {
      const res = 'android/app/src/main/res';
      String color(String dir) =>
          RegExp(r'<color name="ww_background">#FF([0-9A-F]{6})</color>')
              .firstMatch(File('$res/$dir/colors.xml').readAsStringSync())!
              .group(1)!;
      expect(color('values'), 'F7F9F8');
      expect(color('values-night'), '111413');
      for (final f in ['drawable/launch_background.xml', 'drawable-v21/launch_background.xml']) {
        expect(File('$res/$f').readAsStringSync(), contains('@color/ww_background'), reason: f);
      }
      for (final dir in ['values', 'values-night', 'values-v31', 'values-night-v31']) {
        final styles = File('$res/$dir/styles.xml').readAsStringSync();
        expect(styles, contains('<item name="android:windowBackground">@color/ww_background</item>'), reason: dir);
      }
      for (final dir in ['values-v31', 'values-night-v31']) {
        expect(
          File('$res/$dir/styles.xml').readAsStringSync(),
          contains('<item name="android:windowSplashScreenBackground">@color/ww_background</item>'),
          reason: dir,
        );
      }
    });
  });
}
