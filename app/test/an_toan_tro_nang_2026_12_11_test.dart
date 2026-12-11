// Rà soát tổng hợp trước MVP 11/12/2026: dòng vi chất ở Hôm nay đọc một lần với trình đọc màn hình (mục 4.2); mã khôi
// phục chặn chụp màn hình và chép có đánh dấu nhạy cảm (mục 5.3).
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart' show InMemoryJournalRepository, OnboardingStep;
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/services/screen_privacy_service.dart';
import 'package:wholewell/ui/backup/view_models/backup_view_model.dart';
import 'package:wholewell/ui/backup/widgets/backup_secret_dialog.dart';
import 'package:wholewell/ui/backup/widgets/create_backup_screen.dart';
import 'package:wholewell/ui/backup/widgets/create_drive_backup_screen.dart';

import '../testing/fakes/fake_backup_repository.dart';
import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/pump_app.dart';

const _pigeon = 'dev.flutter.pigeon.platform_bridge.ScreenPrivacyApi';
const _codec = StandardMessageCodec();

IntakeLine _supp(String id, double amount) =>
    IntakeLine(nutrientId: id, source: IntakeSource.supplement, amounts: {id: amount});

BackupViewModel _vm() {
  final vm = BackupViewModel(backup: FakeBackupRepository(), settings: FakeSettingsRepository());
  addTearDown(vm.dispose);
  return vm;
}

SecretScreenGuard _guard(FakeScreenPrivacyService s) =>
    SecretScreenGuard(setSecure: s.setSecure, copy: s.copySensitive);

void main() {
  testWidgets('dòng vi chất ở Hôm nay: tên và số đọc một lần, có chữ "Vượt" khi vượt giới hạn', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 3000));
    final repo = InMemoryJournalRepository();
    await repo.saveProfile(const Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65));
    await repo.saveHideCalories(false);
    await repo.saveOnboardingStep(OnboardingStep.done);
    final state = testApp(repo: repo);
    addTearDown(state.dispose);
    await state.start();
    await state.recordDose('Kẽm 50', [_supp('zinc', 50)]);
    await state.recordDose('Vitamin C', [_supp('vitC', 45)]);
    await pumpApp(tester, state, testTodayScreen(state));

    // Trước đây nhãn ghép chữ trên dòng và nhãn của thanh: "Vitamin C / 45/90 mg · 50% / Vitamin C, 45/90 mg · 50%".
    expect(find.bySemanticsLabel('Vitamin C, 45/90 mg · 50%'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'Vitamin C.*Vitamin C')), findsNothing);
    expect(find.bySemanticsLabel('Kẽm, 50/11 mg · 455%, Vượt'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'Kẽm.*Kẽm')), findsNothing);
  });

  for (final drive in [false, true]) {
    testWidgets('mã khôi phục (${drive ? 'Drive' : 'tệp'}): chặn chụp màn hình khi mở, bỏ chặn khi đóng; chép qua '
        'service nhạy cảm', (tester) async {
      final privacy = FakeScreenPrivacyService();
      final vm = _vm();
      if (drive) {
        await pumpScreen(tester, CreateDriveBackupScreen(viewModel: vm, guard: _guard(privacy)));
      } else {
        await pumpScreen(tester, CreateBackupScreen(viewModel: vm, guard: _guard(privacy)));
      }
      expect(privacy.secureCalls, [true]);

      await tester.tap(find.text('Sao chép'));
      await tester.pump();
      expect(privacy.copied, hasLength(1));
      expect(privacy.copied.single, hasLength(greaterThanOrEqualTo(24)));

      await tester.pumpWidget(const SizedBox());
      expect(privacy.secureCalls, [true, false]);
      expect(privacy.isSecure, isFalse);
    });
  }

  group('PlatformBridgeScreenPrivacyService', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final clipboard = <String>[];

    setUp(() {
      clipboard.clear();
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') clipboard.add((call.arguments as Map)['text'] as String);
        return null;
      });
    });

    tearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      for (final m in ['setSecureScreen', 'copySensitiveText']) {
        messenger.setMockMessageHandler('$_pigeon.$m', null);
      }
    });

    void mock(String method, List<Object?> Function(Object? arg) reply, List<Object?> seen) {
      messenger.setMockMessageHandler('$_pigeon.$method', (msg) async {
        final arg = (_codec.decodeMessage(msg)! as List<Object?>).single;
        seen.add(arg);
        return _codec.encodeMessage(reply(arg));
      });
    }

    test('bật, tắt chặn chụp màn hình và chép nhạy cảm qua nền tảng', () async {
      final secure = <Object?>[];
      final copied = <Object?>[];
      mock('setSecureScreen', (_) => [null], secure);
      mock('copySensitiveText', (_) => [null], copied);
      const s = PlatformBridgeScreenPrivacyService();
      await s.setSecure(true);
      await s.setSecure(false);
      await s.copySensitive('ABCD-EFGH');
      expect(secure, [true, false]);
      expect(copied, ['ABCD-EFGH']);
      expect(clipboard, isEmpty);
    });

    test('nền tảng báo lỗi: chép thường để người dùng vẫn chép được; bật chặn lỗi thì bỏ qua', () async {
      mock('copySensitiveText', (_) => ['no_clipboard', null, null], []);
      mock('setSecureScreen', (_) => ['no_activity', null, null], []);
      const s = PlatformBridgeScreenPrivacyService();
      await s.copySensitive('ABCD-EFGH');
      expect(clipboard, ['ABCD-EFGH']);
      await expectLater(s.setSecure(true), completes);
    });
  });
}
