// Hộp thoại dùng chung: chỉ còn hộp hết hạn, xác nhận có ô tích.
// (Tách từ `audit_flutter_best_practices_2026_12_09_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/core/expired_box_dialog.dart';

import '../../helpers/pump_app.dart';

void main() {
  testWidgets('9.1: hộp "chỉ còn hộp hết hạn" dùng chung: cuộn được khi chữ lớn, trả lựa chọn', (tester) async {
    final picked = <ExpiredBoxChoice?>[];
    await pumpScreen(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) =>
              TextButton(onPressed: () async => picked.add(await askExpiredBox(context)), child: const Text('mở')),
        ),
      ),
    );
    await tester.tap(find.text('mở'));
    await tester.pumpAndSettle();
    expect(tester.widget<AlertDialog>(find.byType(AlertDialog)).scrollable, isTrue);
    await tester.tap(find.text('Trừ'));
    await tester.pumpAndSettle();
    expect(picked, [ExpiredBoxChoice.deduct]);
  });

  // Bản cập nhật sau PR #183: hộp ngắt Google Drive (có ô tích) và hộp cảnh báo đơn vị của Nhập theo nhãn dùng hộp
  // xác nhận chung thay vì tự dựng `AlertDialog`.
  testWidgets('9.1: hộp xác nhận chung nhận thân là widget: ô tích giữ trạng thái tới khi xác nhận, trả lựa chọn', (
    tester,
  ) async {
    final results = <(bool, bool)>[];
    await pumpScreen(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              var ticked = false;
              final ok = await showConfirmDialog(
                context,
                title: 'Tiêu đề',
                content: StatefulBuilder(
                  builder: (ctx, setDialogState) => CheckboxListTile(
                    value: ticked,
                    onChanged: (v) => setDialogState(() => ticked = v ?? false),
                    title: const Text('Ô tích'),
                  ),
                ),
                cancelLabel: 'Kiểm tra lại',
                confirmLabel: 'Vẫn lưu',
              );
              results.add((ok, ticked));
            },
            child: const Text('mở'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('mở'));
    await tester.pumpAndSettle();
    expect(tester.widget<AlertDialog>(find.byType(AlertDialog)).scrollable, isTrue);
    await tester.tap(find.text('Ô tích'));
    await tester.pump();
    expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isTrue);
    await tester.tap(find.text('Vẫn lưu'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);

    await tester.tap(find.text('mở'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kiểm tra lại'));
    await tester.pumpAndSettle();
    expect(results, [(true, true), (false, false)]);
  });
}
