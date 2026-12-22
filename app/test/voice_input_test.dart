// Nhập bằng giọng nói ở Ghi món (docs/specs/voice-input.md, docs/design/voice-input.md): chỉ bản giả của service; phần
// Android (bộ nhận dạng trên máy) thử trên máy thật.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/data/services/speech_input_service.dart';
import 'package:wholewell/ui/food/view_models/add_food_view_model.dart';
import 'package:wholewell/ui/food/widgets/add_food_screen.dart';

import '../testing/fakes/fake_food_repository.dart';
import '../testing/fakes/fake_journal_day_repository.dart';
import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/pump_app.dart';

AddFoodViewModel _vm(SpeechInputService? speech) {
  final vm = AddFoodViewModel(
    food: FakeFoodRepository(),
    settings: FakeSettingsRepository(SettingsData.empty),
    viewedDay: InMemoryViewedDayRepository(initialDay: DateTime(2026, 12, 18, 12)),
    journalDay: FakeJournalDayRepository(),
    pack: testPack,
    speech: speech,
  );
  addTearDown(vm.dispose);
  return vm;
}

Finder get _mic => find.byTooltip('Nói tên món');

Future<void> _openMic(WidgetTester tester) async {
  await tester.tap(_mic);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('máy không có tiếng Việt trên máy (hay không có service): không có nút micro', (tester) async {
    await pumpScreen(tester, AddFoodScreen(viewModel: _vm(FakeSpeechInputService())));
    expect(_mic, findsNothing);
    await pumpScreen(tester, AddFoodScreen(viewModel: _vm(null)));
    expect(_mic, findsNothing);
  });

  testWidgets('nói "phở bò": bảng Đang nghe hiện chữ tạm; chữ cuối điền vào ô tìm và tìm như khi gõ', (tester) async {
    final speech = FakeSpeechInputService(available: true);
    final vm = _vm(speech);
    await pumpScreen(tester, AddFoodScreen(viewModel: vm));
    expect(_mic, findsOneWidget);
    await _openMic(tester);
    expect(find.text('Đang nghe'), findsOneWidget);
    expect(find.text('Nói tên món, ví dụ “phở bò”.'), findsOneWidget);
    speech.emit(const SpeechPartial('phở'));
    await tester.pumpAndSettle();
    expect(find.text('phở'), findsOneWidget);
    speech.emit(const SpeechFinal('phở bò'));
    await tester.pumpAndSettle();
    expect(find.text('Đang nghe'), findsNothing);
    // Chữ đã nghe điền vào ô tìm, kết quả hiện ngay trên màn.
    expect(
      find.widgetWithText(TextField, 'phở bò'),
      findsOneWidget,
      reason: 'điền vào ô tìm tại chỗ, không mở màn tìm',
    );
    expect(vm.query, 'phở bò');
    expect(tester.testTextInput.isVisible, isFalse, reason: 'không bật bàn phím');
  });

  testWidgets('không nghe rõ: báo, không điền chữ', (tester) async {
    final speech = FakeSpeechInputService(available: true);
    await pumpScreen(tester, AddFoodScreen(viewModel: _vm(speech)));
    await _openMic(tester);
    speech.emit(const SpeechFailed(SpeechErrorKind.noMatch));
    await tester.pumpAndSettle();
    expect(find.text('Không nghe rõ. Thử lại hoặc gõ tên món.'), findsOneWidget);
    expect(find.text('Đang nghe'), findsNothing);
  });

  testWidgets('lỗi của bộ nhận dạng: báo chưa nghe được', (tester) async {
    final speech = FakeSpeechInputService(available: true);
    await pumpScreen(tester, AddFoodScreen(viewModel: _vm(speech)));
    await _openMic(tester);
    speech.emit(const SpeechFailed(SpeechErrorKind.other));
    await tester.pumpAndSettle();
    expect(find.text('Chưa nghe được. Thử lại hoặc gõ tên món.'), findsOneWidget);
  });

  testWidgets('Xong: thôi nghe; Hủy: đóng bảng, hủy nghe, không báo gì', (tester) async {
    final speech = FakeSpeechInputService(available: true);
    await pumpScreen(tester, AddFoodScreen(viewModel: _vm(speech)));
    await _openMic(tester);
    await tester.tap(find.text('Xong'));
    await tester.pump();
    expect(speech.stopCalls, 1);
    speech.emit(const SpeechFinal(''));
    await tester.pumpAndSettle();
    expect(find.text('Không nghe rõ. Thử lại hoặc gõ tên món.'), findsOneWidget);

    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    await _openMic(tester);
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(speech.cancelCalls, 1);
    expect(speech.listening, isFalse);
    expect(find.text('Đang nghe'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('từ chối quyền micro: báo kèm "Mở cài đặt", không nghe, gõ vẫn dùng được', (tester) async {
    final speech = FakeSpeechInputService(available: true, permission: false);
    await pumpScreen(tester, AddFoodScreen(viewModel: _vm(speech)));
    await _openMic(tester);
    expect(speech.listenCalls, 0);
    expect(find.text('Chưa có quyền micro. Bạn vẫn gõ tên món được.'), findsOneWidget);
    expect(find.byType(SearchBar), findsOneWidget);

    // Đặc tả ui-fixes-batch-3, mục B: nút mở cài đặt của máy.
    await tester.tap(find.widgetWithText(SnackBarAction, 'Mở cài đặt'));
    await tester.pumpAndSettle();
    expect(speech.openSettingsCalls, 1);
  });

  test('phần Android chỉ dùng bộ nhận dạng trên máy (âm thanh không rời máy)', () {
    final kotlin = Directory('android/app/src/main/kotlin')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.kt') && !f.path.endsWith('Messages.g.kt'));
    for (final f in kotlin) {
      final src = f.readAsStringSync();
      expect(src.contains('createSpeechRecognizer('), isFalse, reason: '${f.path}: bộ nhận dạng mặc định');
      expect(src.contains('startActivityForResult'), isFalse, reason: '${f.path}: mở app nhận giọng nói khác');
    }
    final host = File('android/app/src/main/kotlin/vn/wholewell/app/SpeechHost.kt').readAsStringSync();
    expect(host.contains('createOnDeviceSpeechRecognizer('), isTrue);
  });
}
