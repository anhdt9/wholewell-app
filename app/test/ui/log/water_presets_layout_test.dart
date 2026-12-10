/// Ô chọn nhanh ở Ghi nước nằm một hàng cả trên máy hẹp (chủ dự án yêu cầu 05/12/2026; từ 07/12/2026 là bốn mức 50, 100,
/// 150, 200 theo đặc tả water-quick-add). Đo bằng font của app nên để riêng tệp: nạp font xong thì mọi test cùng tệp
/// cũng đổi theo.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/design_system/tokens.dart';

import '../../helpers/golden.dart';
import '../../helpers/pump_app.dart';

void main() {
  testWidgets('Ghi nước, rộng 320 dp: bốn ô chọn nhanh nằm một hàng', (tester) async {
    await loadAppFonts();
    usePhoneViewport(tester, size: const Size(320, 700));
    final state = testApp();
    addTearDown(state.dispose);
    await state.start();
    await pumpApp(tester, state, testWaterLogScreen(state));

    final chips = find.byType(PillChip);
    expect(chips, findsNWidgets(4));
    expect({for (var i = 0; i < 4; i++) tester.getTopLeft(chips.at(i)).dy}, hasLength(1), reason: 'một hàng');
  });
}
