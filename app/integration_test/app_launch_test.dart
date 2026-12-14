// Chạy trên máy Android (máy ảo trong release.yml): mở app bằng `main()` thật (kho khóa, CSDL, thư viện món và DSLD
// đóng gói, nhắc giờ) và kiểm không có lỗi tới màn đầu tiên. Máy ảo mới thì màn đầu là Chào mừng.
//
// Chỉ chạy trên máy ảo mới hoặc máy ảo bản dev, không chạy trên máy có dữ liệu thật (xem encrypted_db_test.dart).
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wholewell/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('mở app tới màn đầu tiên không lỗi', (tester) async {
    await app.main();
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 30),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(app.WholeWellApp), findsOneWidget);
  });
}
