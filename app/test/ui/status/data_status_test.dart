// Màn trạng thái CSDL (PR 6.9c): dựng với ViewModel dùng bản giả repository. Khôi phục từ màn lỗi qua CSDL thật nằm ở
// test/backup_privacy_test.dart.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/status/view_models/data_status_view_model.dart';
import 'package:wholewell/ui/status/widgets/data_status_screen.dart';

import '../../../testing/fakes/fake_backup_repository.dart';
import '../../../testing/fakes/fake_onboarding_repository.dart';
import '../../helpers/pump_app.dart';

DataStatusViewModel _vm(DataStatus status, FakeOnboardingRepository onboarding, {bool canRestore = true}) {
  final vm = DataStatusViewModel(
    status: status,
    onboarding: onboarding,
    backup: FakeBackupRepository()..canRestoreFromFile = canRestore,
  );
  addTearDown(vm.dispose);
  return vm;
}

void main() {
  testWidgets('chưa đọc được khóa: Thử lại mở lại dữ liệu; không có kho CSDL thì tắt Khôi phục', (tester) async {
    final onboarding = FakeOnboardingRepository();
    await pumpScreen(tester, DataStatusScreen(viewModel: _vm(DataStatus.keyStuck, onboarding, canRestore: false)));
    expect(find.text('Chưa đọc được khóa dữ liệu trên máy này.'), findsOneWidget);
    final restore = find.widgetWithText(FilledButton, 'Khôi phục dữ liệu');
    expect(tester.widget<FilledButton>(restore).onPressed, isNull);

    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(onboarding.calls, ['retry']);
  });

  testWidgets('không mở được: Bắt đầu lại phải gõ XÓA rồi mới xóa dữ liệu', (tester) async {
    final onboarding = FakeOnboardingRepository();
    await pumpScreen(tester, DataStatusScreen(viewModel: _vm(DataStatus.cannotOpen, onboarding)));
    expect(find.text('Không mở được dữ liệu đã lưu trên máy.'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Bắt đầu lại'));
    await tester.pumpAndSettle();
    final confirm = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(TextButton, 'Bắt đầu lại'),
    );
    expect(tester.widget<TextButton>(confirm).onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'XÓA');
    await tester.pump();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(onboarding.calls, ['wipe']);
  });

  testWidgets('cần cập nhật app: chỉ có lời nhắn, không nút', (tester) async {
    await pumpScreen(tester, DataStatusScreen(viewModel: _vm(DataStatus.needsUpdate, FakeOnboardingRepository())));
    expect(find.textContaining('Cần cập nhật WholeWell.'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });
}
