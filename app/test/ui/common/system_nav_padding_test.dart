// Danh sách chừa thanh điều hướng của hệ thống.
// (Tách từ `audit_flutter_best_practices_2026_12_08_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/core/system_bar_padding.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/privacy_policy_screen.dart';

import '../../helpers/pump_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('mục 4.3: danh sách có đệm riêng chừa thanh điều hướng của hệ thống', () {
    testWidgets('đệm đáy cộng phần thanh điều hướng; không có thanh thì giữ nguyên', (tester) async {
      const pad = EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg);
      Future<EdgeInsets> resolve(EdgeInsets systemPadding) async {
        late EdgeInsets out;
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(padding: systemPadding),
            child: Builder(
              builder: (context) {
                out = pad.withSystemBottom(context);
                return const SizedBox();
              },
            ),
          ),
        );
        return out;
      }

      expect(
        await resolve(const EdgeInsets.only(bottom: 48)),
        const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg + 48),
      );
      expect(await resolve(EdgeInsets.zero), pad);
    });

    testWidgets('Chính sách quyền riêng tư: mục cuối nằm trên thanh 3 nút (48 dp)', (tester) async {
      tester.view.padding = const FakeViewPadding(bottom: 144);
      tester.view.viewPadding = const FakeViewPadding(bottom: 144);
      addTearDown(tester.view.reset);
      await pumpScreen(tester, const PrivacyPolicyScreen());
      final list = tester.widget<ListView>(find.byType(ListView));
      final bar = 144 / tester.view.devicePixelRatio;
      expect(list.padding, EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.lg + bar));
    });
  });
}
