// Thêm sản phẩm (quét / chụp nhãn) và Xác nhận thành phần (PR 6.7c): ViewModel và màn, dùng bản giả repository và
// dịch vụ. Luồng thật (OCR giả lập, DSLD) nằm ở test/label_scan_inventory_test.dart, test/dsld_library_ui_test.dart.

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/dsld_repository.dart' show DsldProductSummary;
import 'package:wholewell/data/services/barcode_service.dart';
import 'package:design_system/design_system.dart' show NoticeCard;
import 'package:wholewell/ui/supplements/view_models/confirm_ingredients_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/scan_product_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/confirm_ingredients_screen.dart';
import 'package:wholewell/config/app_locale.dart';
import 'package:wholewell/ui/design_system/tokens.dart' show AppCard, AppDuotone, AppIcons, buildWholeWellTheme;
import 'package:wholewell/ui/supplements/widgets/product_info_screen.dart';
import 'package:wholewell/ui/supplements/widgets/scan_product_screen.dart';

import '../../../testing/fakes/fake_dsld_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

DsldProductDetail _dsld(int id) => DsldProductDetail(
  dsldId: id,
  barcode: '111',
  productName: 'Vitamin C $id',
  brandName: 'Hãng A',
  servingSize: '1 Tablet(s)',
  supplementForm: 'Tablet',
  suggestedUse: '',
  otherIngredients: '',
  facts: const [],
);

({ScanProductViewModel vm, FakeSupplementRepository supplements, FakeDsldRepository dsld, FakeOcrService ocr}) _scan({
  FakeBarcodeService? barcode,
}) {
  final supplements = FakeSupplementRepository();
  final dsld = FakeDsldRepository();
  final ocr = FakeOcrService();
  final vm = ScanProductViewModel(
    supplements: supplements,
    dsld: dsld,
    settings: FakeSettingsRepository(SettingsData.empty),
    ocr: ocr,
    barcode: barcode ?? FakeBarcodeService(),
    pack: testPack,
  );
  addTearDown(vm.dispose);
  return (vm: vm, supplements: supplements, dsld: dsld, ocr: ocr);
}

ConfirmIngredientsViewModel _confirm(List<EditableIngredient> lines, {bool fromDsld = false}) {
  final vm = ConfirmIngredientsViewModel(
    settings: FakeSettingsRepository(SettingsData.empty),
    pack: testPack,
    initialLines: lines,
    fromDsld: fromDsld,
  );
  addTearDown(vm.dispose);
  return vm;
}

void main() {
  test('tra mã vạch: sản phẩm đã lưu trước, rồi các phiên bản DSLD; không có thì giữ mã', () async {
    final s = _scan();
    s.supplements.byBarcode['999'] = const Product(4, 'Kẽm 15', CountUnit.tablet, 1);
    s.dsld.versions['111'] = [_dsld(1), _dsld(2)];

    expect(await s.vm.lookupBarcode(' 999 '), isA<SavedProductFound>());
    final matches = (await s.vm.lookupBarcode('111'))! as DsldMatchesFound;
    expect(matches.matches.map((m) => m.dsldId), [1, 2]);
    expect(s.vm.barcode, isNull);

    expect(await s.vm.lookupBarcode('222'), isA<BarcodeNotFound>());
    expect(s.vm.barcode, '222');
    expect(s.vm.status, ScanStatus.notInLibrary);
    expect(await s.vm.lookupBarcode('  '), isNull);
  });

  test('thư viện nhãn đang chuẩn bị (lần đầu sau khi xóa dữ liệu): chờ xong rồi tra, không báo nhầm chưa có', () async {
    final s = _scan();
    s.dsld
      ..available = false
      ..preparing = true;
    s.dsld.versions['016500557647'] = [_dsld(1)];

    var done = false;
    final pending = s.vm.lookupBarcode('016500557647').whenComplete(() => done = true);
    await Future<void>.delayed(Duration.zero);
    expect((done, s.vm.busy, s.vm.status), (false, true, null), reason: 'chưa kết luận khi thư viện chưa mở xong');

    s.dsld.finishPreparing();
    expect(await pending, isA<DsldMatchesFound>());
    expect((s.vm.barcode, s.vm.busy), (null, false));
  });

  test('thư viện nhãn chuẩn bị xong mà hỏng: mới báo chưa có và giữ mã', () async {
    final s = _scan();
    s.dsld
      ..available = false
      ..preparing = true;
    final pending = s.vm.lookupBarcode('222');
    await Future<void>.delayed(Duration.zero);
    s.dsld.finishPreparing(failed: true);
    expect(await pending, isA<BarcodeNotFound>());
    expect((s.vm.barcode, s.vm.status), ('222', ScanStatus.notInLibrary));
  });

  test('mã từ camera: bỏ mã vừa mở, bỏ khi đã giữ mã; ảnh chọn có mã vạch thì tra mã đó', () async {
    final s = _scan(barcode: FakeBarcodeService(nextBarcodeFromImage: '333'));
    expect(s.vm.takeLiveCode(' 444 ', routeIsCurrent: true), '444');
    expect(s.vm.takeLiveCode('444', routeIsCurrent: true), isNull);
    expect(s.vm.takeLiveCode('555', routeIsCurrent: false), isNull);

    expect(await s.vm.addImage(fromCamera: false), isA<BarcodeNotFound>());
    expect(s.vm.barcode, '333');
    expect(s.vm.imagePaths, ['/fake/gallery.jpg']);
    expect(s.vm.takeLiveCode('666', routeIsCurrent: true), isNull, reason: 'đã giữ mã');

    expect(await s.vm.addImage(fromCamera: true), isNull);
    expect(s.vm.status, ScanStatus.imagesAdded);
    expect((s.vm.addedCount, s.vm.imagePaths.length), (1, 2));
    s.vm.removeImage(0);
    expect(s.vm.imagePaths, ['/fake/camera.jpg']);
  });

  test(
    'rà soát P1-3: ảnh chọn có mã của sản phẩm đã lưu: camera tạm dừng tới khi màn gọi bật lại; báo đổi không thừa',
    () async {
      final s = _scan(barcode: FakeBarcodeService(nextBarcodeFromImage: '999'));
      s.supplements.byBarcode['999'] = const Product(4, 'Kẽm 15', CountUnit.tablet, 1);
      final paused = <bool>[];
      void onChange() => paused.add(s.vm.scannerPaused);
      s.vm.addListener(onChange);
      addTearDown(() => s.vm.removeListener(onChange));

      expect(await s.vm.addImage(fromCamera: false), isA<SavedProductFound>());
      expect(s.vm.scannerPaused, isTrue, reason: 'sắp mở màn sản phẩm: chưa bật lại camera');
      expect(paused, everyElement(isTrue), reason: 'không bật camera giữa chừng rồi tắt lại');
      expect(s.vm.busy, isFalse);
      s.vm.resumeScanner();
      expect(s.vm.scannerPaused, isFalse);

      // Mã không có trong thư viện: ở lại màn, camera bật lại ngay.
      final s2 = _scan(barcode: FakeBarcodeService(nextBarcodeFromImage: '222'));
      expect(await s2.vm.addImage(fromCamera: false), isA<BarcodeNotFound>());
      expect(s2.vm.scannerPaused, isFalse);
    },
  );

  test('chụp ảnh: chưa có quyền máy ảnh; đọc chữ: bộ đọc báo lỗi, đọc được thì tách thành phần', () async {
    final s = _scan();
    s.ocr.nextCaptureResult = const OcrImagePickResult(permissionDenied: true);
    await s.vm.addImage(fromCamera: true);
    expect(s.vm.status, ScanStatus.cameraDenied);
    expect(s.vm.cameraDenied, isTrue);

    await s.vm.addImage(fromCamera: false);
    s.ocr.nextOcrResult = const OcrLabelResult(errorMessage: 'Ảnh mờ');
    expect(await s.vm.analyzeImages(), isNull);
    expect((s.vm.status, s.vm.ocrError), (ScanStatus.ocrError, 'Ảnh mờ'));

    s.ocr.nextOcrResult = const OcrLabelResult(lines: ['Supplement Facts', 'Vitamin C 500 mg']);
    final pkg = await s.vm.analyzeImages();
    expect(pkg!.ingredients.single.nutrientId, 'vitC');
    expect(s.vm.status, isNull, reason: 'Quay lại từ màn Xác nhận không còn thấy câu "Đang đọc…"');
  });

  test('đọc nhãn: hàng OCR không chắc lượng thuộc hàng nào thì dòng là "cần kiểm", sửa xong thì hết', () async {
    final s = _scan();
    await s.vm.addImage(fromCamera: false);
    s.ocr.nextOcrResult = const OcrLabelResult(
      lines: ['Supplement Facts', 'Vitamin D3 (as cholecalciferol) 44 mg', 'Zinc 8 42 mcg 70%', 'Vitamin C 90 mg'],
      uncertainLines: {1},
    );
    final pkg = await s.vm.analyzeImages();
    final lines = [for (final p in pkg!.ingredients) EditableIngredient.fromParsed(p)];
    final vm = _confirm(lines);
    expect(
      [for (final l in vm.lines) (l.nutrientId, vm.reviewReason(l))],
      [('vitD', IngredientReviewReason.rowUnclear), ('zinc', IngredientReviewReason.rowUnclear), ('vitC', null)],
      reason: 'hàng 1 do bước dựng bảng báo; hàng kẽm có thêm số đứng riêng "8" trước lượng',
    );
    vm.saveLine(1, EditableIngredient(nutrientId: 'zinc', labelAmount: 8, labelUnit: LabelUnit.mg, confirmed: true));
    expect(vm.reviewReason(vm.lines[1]), isNull);
  });

  test('Xác nhận thành phần: dòng cần kiểm, chọn tất cả bỏ qua dòng cần kiểm, sửa dòng, chuyển thành thành phần', () {
    final vm = _confirm([
      EditableIngredient(nutrientId: 'vitC', labelAmount: 500, labelUnit: LabelUnit.mg),
      EditableIngredient(nutrientId: 'vitD', labelAmount: 25),
      EditableIngredient(nutrientId: 'zinc', labelUnit: LabelUnit.mg),
    ]);
    expect(
      [for (final l in vm.lines) vm.reviewReason(l)],
      [null, IngredientReviewReason.noUnit, IngredientReviewReason.noAmount],
    );
    expect(vm.reviewCount, 2);

    vm.setAllConfirmed(true);
    expect(vm.confirmedCount, 1);
    expect(vm.allConfirmed, isFalse);

    vm
      ..saveLine(1, EditableIngredient(nutrientId: 'vitD', labelAmount: 25, labelUnit: LabelUnit.ug, confirmed: true))
      ..removeLine(2);
    expect(vm.allConfirmed, isTrue);
    expect(vm.drafts().map((d) => d.nutrientId), ['vitC', 'vitD']);
    expect(vm.allowedUnitsFor('vitD', isFree: false), contains(LabelUnit.iu));
    expect(vm.allowedUnitsFor(null, isFree: true), [LabelUnit.mg, LabelUnit.ug, LabelUnit.iu, LabelUnit.g]);
  });

  testWidgets('màn Xác nhận thành phần từ DSLD: Xác nhận tất cả rồi gửi thành phần', (tester) async {
    final vm = _confirm([
      EditableIngredient(nutrientId: 'vitC', labelAmount: 500, labelUnit: LabelUnit.mg),
    ], fromDsld: true);
    List<IngredientDraft>? sent;
    await pumpScreen(tester, ConfirmIngredientsScreen(viewModel: vm, onConfirmed: (_, drafts) async => sent = drafts));
    expect(find.text('Điền sẵn từ thư viện nhãn Mỹ (NIH DSLD). Kiểm tra lại trước khi lưu.'), findsOneWidget);
    expect(find.text('Đã xác nhận 0/1 dòng'), findsOneWidget);

    await tester.tap(find.text('Xác nhận tất cả (1)'));
    await tester.pumpAndSettle();
    expect(sent?.single.nutrientId, 'vitC');
  });

  testWidgets('DSLD có dòng số khá lớn: ẩn Xác nhận tất cả tới khi dòng đó được xác nhận riêng', (tester) async {
    final vm = _confirm([
      EditableIngredient(nutrientId: 'vitD', labelAmount: 10, labelUnit: LabelUnit.ug),
      EditableIngredient(nutrientId: 'vitC', labelAmount: 3000, labelUnit: LabelUnit.mg),
    ], fromDsld: true);
    List<IngredientDraft>? sent;
    await pumpScreen(tester, ConfirmIngredientsScreen(viewModel: vm, onConfirmed: (_, drafts) async => sent = drafts));
    expect(find.text('Số này khá lớn so với mức thông thường, hãy kiểm lại đơn vị mg/µg trên nhãn.'), findsOneWidget);
    expect(find.textContaining('Xác nhận tất cả'), findsNothing);

    await tester.tap(find.byType(Checkbox).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xác nhận tất cả (2)'));
    await tester.pumpAndSettle();
    expect(sent?.map((d) => d.nutrientId), ['vitD', 'vitC']);
  });

  testWidgets('màn Thêm sản phẩm: mã không có trong thư viện thì giữ mã và báo; thư viện đang mở lần đầu', (
    tester,
  ) async {
    final s = _scan(barcode: FakeBarcodeService(nextBarcode: '222'));
    s.dsld
      ..available = false
      ..preparing = true;
    await pumpScreen(tester, ScanProductScreen(viewModel: s.vm), settle: false);
    await tester.pump();
    expect(find.text('Đang chuẩn bị thư viện nhãn (lần đầu)...'), findsOneWidget);
    expect(find.byType(SearchBar), findsNothing);

    s.dsld
      ..available = true
      ..preparing = false
      ..notifyListeners();
    await tester.pumpAndSettle();
    expect(find.text('Đang chuẩn bị thư viện nhãn (lần đầu)...'), findsNothing);
    expect(find.byType(SearchBar), findsOneWidget);

    await tester.tap(find.text('Quét mã vạch'));
    await tester.pumpAndSettle();
    expect(find.text('Mã 222 chưa có trong thư viện nhãn.'), findsOneWidget);
    expect(find.text('Hãy chụp bảng thành phần hoặc nhập tay.'), findsOneWidget);
  });

  testWidgets('khung quét mã vạch: từ chối quyền máy ảnh thì báo tiếng Việt và mở được cài đặt', (tester) async {
    final barcode = FakeBarcodeService(liveError: LivePreviewError.permissionDenied);
    final s = _scan(barcode: barcode);
    await pumpScreen(tester, ScanProductScreen(viewModel: s.vm, livePreview: barcode.buildLivePreview));
    expect(find.text('Chưa có quyền máy ảnh.'), findsOneWidget);
    expect(find.textContaining('permission'), findsNothing);

    await tester.tap(find.text('Mở cài đặt'));
    await tester.pump();
    expect(s.ocr.openSettingsCalls, 1);
  });

  testWidgets('đã từ chối quyền máy ảnh: màn khác che rồi đóng không dựng lại khung (không hỏi quyền lần nữa)', (
    tester,
  ) async {
    final barcode = FakeBarcodeService(liveError: LivePreviewError.permissionDenied);
    final s = _scan(barcode: barcode);
    var builds = 0;
    Widget counted({
      required ValueChanged<String?> onCode,
      required Widget Function(BuildContext context, LivePreviewError error) onError,
      Widget Function(BuildContext context, LiveScannerTorch torch)? overlay,
    }) {
      builds++;
      return barcode.buildLivePreview(onCode: onCode, onError: onError, overlay: overlay);
    }

    await pumpScreen(tester, ScanProductScreen(viewModel: s.vm, livePreview: counted));
    expect(builds, 1);
    expect(find.text('Chưa có quyền máy ảnh.'), findsOneWidget);

    // Như khi chọn ảnh từ thư viện: màn khác che, khung quét bỏ đi; đóng màn đó thì quay lại.
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('che'))));
    await tester.pumpAndSettle();
    nav.pop();
    await tester.pumpAndSettle();
    expect(builds, 1, reason: 'khung mới lại xin quyền, hộp hỏi của hệ điều hành hiện lại');
    expect(find.text('Chưa có quyền máy ảnh.'), findsOneWidget);
  });

  testWidgets('khung quét mã vạch: máy ảnh không chạy thì gợi ý chọn ảnh hoặc nhập tay', (tester) async {
    final barcode = FakeBarcodeService(liveError: LivePreviewError.unsupported);
    final s = _scan(barcode: barcode);
    await pumpScreen(tester, ScanProductScreen(viewModel: s.vm, livePreview: barcode.buildLivePreview));
    expect(find.textContaining('Không mở được máy ảnh để quét mã vạch.'), findsOneWidget);
    expect(find.text('Mở cài đặt'), findsNothing);
  });

  testWidgets('khung quét nằm trong một thẻ: camera tràn bề rộng thẻ, khung ngắm rộng theo khung camera', (
    tester,
  ) async {
    usePhoneViewport(tester);
    final torch = FakeTorch();
    final barcode = FakeBarcodeService(torch: torch);
    await pumpScreen(
      tester,
      ScanProductScreen(
        viewModel: _scan(barcode: barcode).vm,
        livePreview: barcode.buildLivePreview,
      ),
    );
    final hint = find.text('Đưa mã vạch vào khung để tìm sản phẩm đã lưu hoặc trong thư viện nhãn.');
    final card = find.ancestor(of: hint, matching: find.byType(AppCard));
    expect(card, findsOneWidget);
    // Camera giả: nền đen phủ cả khung camera.
    final camera = find.descendant(
      of: card,
      matching: find.byWidgetPredicate((w) => w is ColoredBox && w.color == const Color(0xFF000000)),
    );
    final preview = tester.getRect(camera);
    expect(preview.width, tester.getRect(card).width);
    expect(preview.bottom, lessThanOrEqualTo(tester.getRect(hint).top));

    final frame = liveScanFrame(preview.size);
    expect(frame, Rect.fromLTRB(16, 56, preview.width - 16, preview.height - 56));
    final torchButton = tester.getRect(find.byType(IconButton).first).shift(-preview.topLeft);
    expect(torchButton.bottom, lessThanOrEqualTo(frame.top), reason: 'nút đèn không đè khung ngắm');
  });

  testWidgets('đặc tả audit-ux-2026-12 E: nút đèn pin 48 dp đọc theo trạng thái; máy không có đèn thì không có nút', (
    tester,
  ) async {
    final torch = FakeTorch();
    final barcode = FakeBarcodeService(torch: torch);
    final s = _scan(barcode: barcode);
    await pumpScreen(tester, ScanProductScreen(viewModel: s.vm, livePreview: barcode.buildLivePreview));
    final semantics = tester.ensureSemantics();
    final on = find.bySemanticsLabel('Bật đèn pin');
    expect(on, findsOneWidget);
    expect(tester.getSize(find.byType(IconButton).first).height, greaterThanOrEqualTo(48));
    await tester.tap(on);
    await tester.pump();
    expect(torch.on, isTrue);
    expect(find.bySemanticsLabel('Tắt đèn pin'), findsOneWidget);
    semantics.dispose();

    final none = FakeBarcodeService(torch: FakeTorch(available: false));
    final s2 = _scan(barcode: none);
    await pumpScreen(tester, ScanProductScreen(viewModel: s2.vm, livePreview: none.buildLivePreview));
    expect(find.byType(IconButton), findsNothing);
  });

  test('A. Quét mã khác: bỏ mã không có; vẫn bỏ qua đúng mã cũ, nhận mã khác ngay (ui-batch-3)', () async {
    final s = _scan();
    expect(s.vm.takeLiveCode('222', routeIsCurrent: true), '222');
    expect(await s.vm.lookupBarcode('222'), isA<BarcodeNotFound>());
    expect(s.vm.barcode, '222');
    expect(s.vm.takeLiveCode('333', routeIsCurrent: true), isNull, reason: 'đang giữ mã thì bỏ qua mọi mã');

    s.vm.rescan();
    expect(s.vm.barcode, isNull);
    expect(s.vm.status, isNull);
    expect(s.vm.takeLiveCode('222', routeIsCurrent: true), isNull, reason: 'máy còn hướng vào mã cũ');
    expect(s.vm.takeLiveCode('333', routeIsCurrent: true), '333');
  });

  testWidgets('A. màn: mã không có thì có nút Quét mã khác; bấm thì mất dòng mã và câu báo', (tester) async {
    final s = _scan(barcode: FakeBarcodeService(nextBarcode: '222'));
    await pumpScreen(tester, ScanProductScreen(viewModel: s.vm));
    expect(find.text('Quét mã khác'), findsNothing);
    await tester.tap(find.text('Quét mã vạch'));
    await tester.pumpAndSettle();
    expect(find.text('Mã 222 chưa có trong thư viện nhãn.'), findsOneWidget);
    expect(find.text('Quét mã khác'), findsOneWidget);

    s.vm.rescan();
    await tester.pumpAndSettle();
    expect(find.text('Mã 222 chưa có trong thư viện nhãn.'), findsNothing);
    expect(find.text('Hãy chụp bảng thành phần hoặc nhập tay.'), findsNothing);
    expect(find.text('Quét mã khác'), findsNothing);
  });

  testWidgets('thẻ kết quả màu lỗi: "Mở cài đặt", "Quét mã khác" là nút viền; thẻ thông tin giữ nút chữ', (
    tester,
  ) async {
    usePhoneViewport(tester);
    final s = _scan(barcode: FakeBarcodeService(nextBarcode: '222'));
    await pumpScreen(tester, ScanProductScreen(viewModel: s.vm));
    await tester.tap(find.text('Quét mã vạch'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextButton, 'Quét mã khác'), findsOneWidget, reason: 'thẻ thông tin');

    // Mã không có rồi chụp ảnh nhưng chưa cho quyền máy ảnh: thẻ đỏ, nút chữ sẽ trông như chữ thường.
    s.ocr.nextCaptureResult = const OcrImagePickResult(permissionDenied: true);
    final capture = find.text('Chụp ảnh nhãn (tên, thành phần)');
    await tester.ensureVisible(capture);
    await tester.pumpAndSettle();
    await tester.tap(capture);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(OutlinedButton, 'Mở cài đặt'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Quét mã khác'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('Chọn tất cả không tự tích dòng có số khá lớn; người dùng tích riêng dòng đó (mục 3.3)', () {
    final vm = _confirm([
      EditableIngredient(nutrientId: 'copper', labelAmount: 1, labelUnit: LabelUnit.mg),
      EditableIngredient(nutrientId: 'zinc', labelAmount: 500, labelUnit: LabelUnit.mg),
    ]);
    expect([for (final l in vm.lines) vm.largeAmountWarning(l)], [false, true]);
    vm.setAllConfirmed(true);
    expect([for (final l in vm.lines) l.confirmed], [true, false]);
    vm.setConfirmed(1, true);
    expect(vm.allConfirmed, isTrue);
  });

  // Rà soát luồng màn hình 17/12/2026, mục 2.2.
  test('từ chối quyền xem ảnh: câu riêng, không tính là từ chối máy ảnh; quay lại từ cài đặt thì hết', () async {
    final s = _scan();
    s.ocr.nextGalleryResult = const OcrImagePickResult(permissionDenied: true);
    await s.vm.addImage(fromCamera: false);
    expect((s.vm.status, s.vm.cameraDenied, s.vm.permissionDenied), (ScanStatus.photosDenied, false, true));
    s.vm.clearPermissionDenied();
    expect((s.vm.status, s.vm.permissionDenied), (null, false));
  });

  testWidgets('bỏ hết ảnh thì hết câu "Đã thêm ảnh"; còn ảnh mà Quay lại thì hỏi trước', (tester) async {
    final s = _scan();
    await pumpScreen(tester, const Scaffold(body: Text('Màn trước')));
    Navigator.of(tester.element(find.text('Màn trước')))
        .push(MaterialPageRoute<void>(builder: (_) => ScanProductScreen(viewModel: s.vm)))
        .ignore();
    await tester.pumpAndSettle();
    s.vm.addImage(fromCamera: true).ignore();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('Đã thêm 1 ảnh'), findsOneWidget);
    await pageBack(tester);
    await tester.pumpAndSettle();
    expect(find.text('Bỏ thay đổi?'), findsOneWidget);
    await tester.tap(find.text('Ở lại'));
    await tester.pumpAndSettle();

    s.vm.removeImage(0);
    await tester.pumpAndSettle();
    expect(find.textContaining('Đã thêm'), findsNothing);
    await pageBack(tester);
    await tester.pumpAndSettle();
    expect(find.text('Màn trước'), findsOneWidget);
  });

  testWidgets('Thông tin sản phẩm đóng thì về lại Xác nhận thành phần, các dòng đã xác nhận còn nguyên', (
    tester,
  ) async {
    final s = _scan();
    await pumpScreen(tester, ScanProductScreen(viewModel: s.vm));
    final manual = find.text('Nhập tay từng dòng');
    await tester.ensureVisible(manual);
    await tester.tap(manual);
    await tester.pumpAndSettle();
    final confirm = tester.widget<ConfirmIngredientsScreen>(find.byType(ConfirmIngredientsScreen));
    confirm.viewModel.saveLine(
      null,
      EditableIngredient(nutrientId: 'zinc', labelAmount: 15, labelUnit: LabelUnit.mg, confirmed: true),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Tiếp tục'));
    await tester.pumpAndSettle();
    expect(find.byType(ProductInfoScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmIngredientsScreen), findsOneWidget);
    expect(find.textContaining('15 mg'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Tiếp tục')).onPressed, isNotNull);
  });

  testWidgets('ô tìm thư viện nhãn: gõ, chọn sản phẩm thì mở Xác nhận thành phần', (tester) async {
    final s = _scan();
    s.dsld
      ..searchResults = const [
        DsldProductSummary(
          dsldId: 1,
          barcode: '111',
          productName: 'Vitamin C 1',
          brandName: 'Hãng A',
          servingSize: '1 Tablet(s)',
          supplementForm: 'Tablet',
        ),
      ]
      ..details[1] = _dsld(1);
    await pumpScreen(tester, ScanProductScreen(viewModel: s.vm));
    await searchFor(tester, 'vitamin');
    await tester.tap(find.text('Vitamin C 1'));
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmIngredientsScreen), findsOneWidget);

    // Quay lại: màn Thêm sản phẩm, màn tìm đã đóng và ô tìm trống.
    await pageBack(tester);
    await tester.pumpAndSettle();
    expect(find.text('Cách khác'), findsOneWidget);
    expect(find.text('vitamin'), findsNothing);
  });

  testWidgets('ô tìm thư viện nhãn không thấy: "Chụp ảnh nhãn" đóng màn tìm và mở chụp luôn', (tester) async {
    final s = _scan();
    await pumpScreen(tester, ScanProductScreen(viewModel: s.vm));
    await searchFor(tester, 'không có');
    await tester.tap(find.text('Chụp ảnh nhãn'));
    await tester.pumpAndSettle();
    expect(find.text('Cách khác'), findsOneWidget, reason: 'màn tìm đã đóng');
    expect(s.vm.imagePaths, ['/fake/camera.jpg']);
  });

  testWidgets('các cách khác: biểu tượng thẳng một lề trái (chụp ảnh, chọn ảnh, nhập tay)', (tester) async {
    final s = _scan();
    await pumpScreen(tester, ScanProductScreen(viewModel: s.vm));
    final icons = [AppDuotone.camera.secondary, AppDuotone.photo.secondary, AppDuotone.manualEntry.secondary];
    final xs = {for (final ic in icons) tester.getTopLeft(find.byIcon(ic)).dx};
    expect(xs, hasLength(1), reason: 'icon các dòng cùng lề trái');
  });

  group('bố cục màn Thêm sản phẩm (scan-screen-layout)', () {
    testWidgets('mã không có: một thẻ kết quả; các cách khác là dòng trải ngang có mũi tên', (tester) async {
      final s = _scan(barcode: FakeBarcodeService(nextBarcode: '222'));
      await pumpScreen(tester, ScanProductScreen(viewModel: s.vm));
      await tester.tap(find.text('Quét mã vạch'));
      await tester.pumpAndSettle();

      final code = find.text('Mã 222 chưa có trong thư viện nhãn.');
      final resultCard = find.ancestor(of: code, matching: find.byType(NoticeCard));
      expect(resultCard, findsOneWidget);
      for (final t in ['Hãy chụp bảng thành phần hoặc nhập tay.', 'Quét mã khác']) {
        expect(
          find.descendant(of: resultCard, matching: find.text(t)),
          findsOneWidget,
          reason: t,
        );
      }

      expect(find.text('Cách khác'), findsOneWidget);
      for (final r in ['Chụp ảnh nhãn (tên, thành phần)', 'Chọn ảnh từ thư viện', 'Nhập tay từng dòng']) {
        expect(
          find.ancestor(of: find.text(r), matching: find.byType(AppCard)),
          findsNothing,
          reason: r,
        );
        expect(
          find.descendant(
            of: find.ancestor(of: find.text(r), matching: find.byType(ListTile)),
            matching: find.byIcon(AppIcons.chevronRight),
          ),
          findsOneWidget,
          reason: r,
        );
        expect(tester.getTopLeft(find.text(r)).dy, greaterThan(tester.getTopLeft(find.text('Cách khác')).dy));
      }
    });

    testWidgets('có ảnh: nút Đọc ảnh ở trên Cách khác là nút chính duy nhất; dòng ảnh đổi chữ', (tester) async {
      final s = _scan();
      await pumpScreen(tester, ScanProductScreen(viewModel: s.vm));
      await tester.ensureVisible(find.text('Chọn ảnh từ thư viện'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chọn ảnh từ thư viện'));
      await tester.pumpAndSettle();
      final read = find.text('Đọc 1 ảnh');
      expect(read, findsOneWidget);
      expect(tester.getTopLeft(read).dy, lessThan(tester.getTopLeft(find.text('Cách khác')).dy));
      expect(find.text('Chụp thêm ảnh khác'), findsOneWidget);
    });

    testWidgets('rộng 360 dp, cỡ chữ 200%: không tràn', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final s = _scan(barcode: FakeBarcodeService(nextBarcode: '222'));
      await tester.pumpWidget(
        MaterialApp(
          locale: appLocale,
          supportedLocales: appSupportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          theme: buildWholeWellTheme(Brightness.light),
          builder: (ctx, child) => MediaQuery(
            data: MediaQuery.of(ctx).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: ScanProductScreen(viewModel: s.vm),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Quét mã vạch'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
