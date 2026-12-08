// Ảnh nhãn không giữ lại (rà soát Flutter 08/12/2026, mục 2): xóa khi bỏ ảnh, khi đóng luồng thêm sản phẩm, lúc mở app;
// ảnh chụp bị mất khi Android đóng app có lại khi mở Thêm sản phẩm.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/journal_db.dart' show InMemoryJournalRepository;
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/services/barcode_service.dart';
import 'package:wholewell/ui/supplements/view_models/scan_product_view_model.dart';

import '../../../testing/fakes/fake_dsld_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

ScanProductViewModel _vm(FakeOcrService ocr) => ScanProductViewModel(
  supplements: FakeSupplementRepository(),
  dsld: FakeDsldRepository(),
  settings: FakeSettingsRepository(SettingsData.empty),
  ocr: ocr,
  labelAi: FakeLabelAiService(),
  barcode: FakeBarcodeService(),
  pack: testPack,
);

void main() {
  test('chụp hai ảnh, bỏ một ảnh: tệp đó bị xóa; đóng luồng (lưu xong hoặc hủy): xóa nốt ảnh còn lại', () async {
    final ocr = FakeOcrService(nextCaptureResult: const OcrImagePickResult(paths: ['/c/a.jpg', '/c/b.jpg']));
    final vm = _vm(ocr);
    await vm.addImage(fromCamera: true);
    expect(vm.imagePaths, ['/c/a.jpg', '/c/b.jpg']);
    vm.removeImage(0);
    await Future<void>.delayed(Duration.zero);
    expect(ocr.deleted, ['/c/a.jpg']);
    vm.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(ocr.deleted, ['/c/a.jpg', '/c/b.jpg']);
  });

  test('chụp rồi hủy luồng ngay: không còn ảnh', () async {
    final ocr = FakeOcrService();
    final vm = _vm(ocr);
    await vm.addImage(fromCamera: true);
    vm.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(ocr.deleted, ['/fake/camera.jpg']);
  });

  test('ảnh chụp bị mất khi Android đóng app có lại khi mở Thêm sản phẩm', () async {
    final ocr = FakeOcrService()..lostImages = ['/c/lost.jpg'];
    final vm = _vm(ocr);
    await Future<void>.delayed(Duration.zero);
    expect(vm.imagePaths, ['/c/lost.jpg']);
    expect(vm.status, ScanStatus.imagesAdded);
    vm.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(ocr.deleted, ['/c/lost.jpg']);
  });

  test('mở app: dọn ảnh tạm còn sót', () async {
    final ocr = FakeOcrService();
    final state = testApp(pack: testPack, repo: InMemoryJournalRepository(), ocr: ocr);
    addTearDown(state.dispose);
    await state.start();
    await Future<void>.delayed(Duration.zero);
    expect(ocr.purgeCalls, 1);
  });

  group('MlKitOcrService: chỉ xóa trong thư mục tạm của app', () {
    late Directory cache;
    setUp(() => cache = Directory.systemTemp.createTempSync('ww_ocr_'));
    tearDown(() => cache.deleteSync(recursive: true));

    test('xóa ảnh trong thư mục ảnh nhãn, không đụng tệp nơi khác; dọn cả thư mục', () async {
      final service = MlKitOcrService(cacheDir: () async => cache);
      final dir = Directory('${cache.path}/${MlKitOcrService.labelImageDirName}')..createSync();
      final inside = File('${dir.path}/a.jpg')..writeAsStringSync('x');
      final inside2 = File('${dir.path}/b.jpg')..writeAsStringSync('x');
      final outside = File('${cache.path}/other.jpg')..writeAsStringSync('x');
      await service.deleteImages([inside.path, outside.path, '${dir.path}/missing.jpg']);
      expect(inside.existsSync(), isFalse);
      expect(outside.existsSync(), isTrue, reason: 'ngoài thư mục ảnh nhãn');
      expect(inside2.existsSync(), isTrue);
      await service.purgeTempImages();
      expect(dir.existsSync(), isFalse);
      expect(outside.existsSync(), isTrue);
      await service.purgeTempImages(); // không có thư mục: không lỗi
    });
  });
}
