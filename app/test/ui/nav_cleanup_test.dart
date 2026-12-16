// Dọn nợ điều hướng (rà soát Flutter 08/12/2026, mục 3.5, 4.3, 9.3): màn mở bằng route, chính sách hiện chữ đậm và
// gạch đầu dòng, câu báo thêm ảnh khớp tên nút.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/l10n/app_localizations_vi.dart';
import 'package:wholewell/ui/privacy_policy_screen.dart';

import '../helpers/pump_app.dart';

void main() {
  group('policyInline', () {
    List<(String, bool)> spans(String line) => [
      for (final s in policyInline(line).children!.cast<TextSpan>()) (s.text!, s.style?.fontWeight != null),
    ];

    test('`**…**` in đậm, phần còn lại chữ thường', () {
      expect(spans('**Nhật ký:** món ăn, **không** gửi đi.'), [
        ('Nhật ký:', true),
        (' món ăn, ', false),
        ('không', true),
        (' gửi đi.', false),
      ]);
    });

    test('bỏ dấu `, liên kết thành "chữ (địa chỉ)"', () {
      expect(spans('loại (`drive`). Nguồn: [ML Kit terms](https://developers.google.com/ml-kit/terms).'), [
        ('loại (drive). Nguồn: ML Kit terms (https://developers.google.com/ml-kit/terms).', false),
      ]);
    });
  });

  testWidgets('màn chính sách: dòng "- " có dấu chấm đầu dòng, không còn dấu ** thô', (tester) async {
    await pumpScreen(tester, const PrivacyPolicyScreen());
    // Danh sách dựng lười: cuộn tới dòng "- " đầu tiên.
    for (var i = 0; i < 20 && find.text('•').evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await tester.pump();
    }
    expect(find.text('•'), findsWidgets);
    expect(find.textContaining('**', findRichText: true), findsNothing);
    expect(find.textContaining('- **', findRichText: true), findsNothing);
  });

  test('câu báo thêm ảnh gọi đúng tên nút "Đọc {n} ảnh"', () {
    final l10n = AppLocalizationsVi();
    expect(l10n.scanImagesAdded(1, 3), contains(l10n.scanAnalyze(3)));
  });
}
