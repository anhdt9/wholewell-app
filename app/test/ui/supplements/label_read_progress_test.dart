// Báo tiến độ khi đọc nhiều ảnh nhãn (docs/specs/label-read-progress.md, docs/design/label-read-progress.md): ViewModel
// đọc lần lượt và báo ảnh đang đọc; kết quả giống cách nối cũ; đóng màn giữa chừng thì không đọc tiếp; màn hiện
// "Đang đọc ảnh i/n..." và thanh xác định theo số ảnh đã xong, một ảnh thì chữ không có "1/1".
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/services/barcode_service.dart';
import 'package:wholewell/ui/supplements/view_models/scan_product_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/scan_product_screen.dart';

import '../../../testing/fakes/fake_dsld_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

const _three = ['/c/a.jpg', '/c/b.jpg', '/c/c.jpg'];

ScanProductViewModel _vm(FakeOcrService ocr) => ScanProductViewModel(
  supplements: FakeSupplementRepository(),
  dsld: FakeDsldRepository(),
  settings: FakeSettingsRepository(SettingsData.empty),
  ocr: ocr,
  barcode: FakeBarcodeService(),
  pack: testPack,
);

/// Dịch vụ đọc giả giữ từng ảnh tới khi test cho qua.
({FakeOcrService ocr, Map<String, Completer<void>> gates}) _gated(List<String> paths) {
  final gates = {for (final p in paths) p: Completer<void>()};
  final ocr = FakeOcrService(
    nextCaptureResult: OcrImagePickResult(paths: paths),
    resultsByPath: {
      for (final (i, p) in paths.indexed) p: OcrLabelResult(lines: ['Dòng ${i + 1}'], uncertainLines: {0}),
    },
  )..beforeRecognize = (p) => gates[p]!.future;
  return (ocr: ocr, gates: gates);
}

void main() {
  test('đọc lần lượt, báo ảnh đang đọc; xong thì về 0; kết quả nối như cũ', () async {
    final (:ocr, :gates) = _gated(_three);
    final vm = _vm(ocr);
    addTearDown(vm.dispose);
    await vm.addImage(fromCamera: true);
    final seen = <(int, int)>[];
    vm.addListener(() => seen.add((vm.readingImage, vm.readingTotal)));
    final done = vm.analyzeImages();
    await pumpEventQueue();
    expect((vm.readingImage, vm.readingTotal, vm.status), (1, 3, ScanStatus.reading));
    gates[_three[0]]!.complete();
    await pumpEventQueue();
    expect(vm.readingImage, 2);
    gates[_three[1]]!.complete();
    await pumpEventQueue();
    expect(vm.readingImage, 3);
    gates[_three[2]]!.complete();
    await done;
    expect((vm.readingImage, vm.readingTotal, vm.busy), (0, 0, false));
    expect(ocr.recognized, _three);
    expect([for (final s in seen) s.$1].where((i) => i > 0).toSet(), {1, 2, 3});
    final combined = OcrLabelResult.combine([for (final p in _three) ocr.resultsByPath[p]!]);
    expect(combined.uncertainLines, {0, 1, 2}, reason: 'chỉ số hàng không chắc dời theo ảnh, như cách nối cũ');
  });

  test('đóng màn giữa chừng: không đọc ảnh kế tiếp', () async {
    final (:ocr, :gates) = _gated(_three);
    final vm = _vm(ocr);
    await vm.addImage(fromCamera: true);
    final done = vm.analyzeImages();
    await pumpEventQueue();
    vm.dispose();
    gates[_three[0]]!.complete();
    expect(await done, isNull);
    expect(ocr.recognized, [_three[0]]);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('màn, chữ ${scale}x: "Đang đọc ảnh i/n..." và thanh theo số ảnh đã xong', (tester) async {
      tester.view.physicalSize = const Size(360, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final (:ocr, :gates) = _gated(_three);
      final vm = _vm(ocr);
      addTearDown(vm.dispose);
      // addImage chờ thật 50 ms (nhả camera): chạy ngoài thời gian giả của test giao diện.
      await tester.runAsync(() => vm.addImage(fromCamera: true));
      await pumpScreen(
        tester,
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: ScanProductScreen(viewModel: vm),
          ),
        ),
      );
      final read = find.text('Đọc 3 ảnh');
      await tester.ensureVisible(read);
      await tester.tap(read);
      await tester.pump();
      double? bar() => tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value;
      for (var i = 1; i <= 3; i++) {
        expect(find.text('Đang đọc ảnh $i/3...'), findsOneWidget);
        expect(bar(), closeTo((i - 1) / 3, 1e-9));
        final live = tester.getSemantics(find.text('Đang đọc ảnh $i/3...'));
        expect(live.flagsCollection.isLiveRegion, isTrue, reason: 'trình đọc màn hình đọc khi đổi ảnh');
        expect(tester.takeException(), isNull);
        gates[_three[i - 1]]!.complete();
        await tester.pump();
        await tester.pump();
      }
      // Không chờ "settle": màn xác nhận mở bằng hiệu ứng chuyển màn.
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('Đang đọc ảnh'), findsNothing);
    });
  }

  testWidgets('một ảnh: "Đang đọc chữ trên ảnh...", thanh chạy liên tục', (tester) async {
    final (:ocr, :gates) = _gated(const ['/c/a.jpg']);
    final vm = _vm(ocr);
    addTearDown(vm.dispose);
    await tester.runAsync(() => vm.addImage(fromCamera: true));
    await pumpScreen(tester, ScanProductScreen(viewModel: vm));
    final read = find.text('Đọc 1 ảnh');
    await tester.ensureVisible(read);
    await tester.tap(read);
    await tester.pump();
    expect(find.text('Đang đọc chữ trên ảnh...'), findsOneWidget);
    expect(find.textContaining('1/1'), findsNothing);
    expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, isNull);
    gates['/c/a.jpg']!.complete();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Đang đọc chữ trên ảnh...'), findsNothing);
  });
}
