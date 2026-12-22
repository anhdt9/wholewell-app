// Ảnh hàng trên nhãn (đặc tả label-reading-accuracy mục 3; thiết kế "Ảnh hàng trên nhãn"): dải ảnh cắt đúng vùng của
// hàng dưới mỗi dòng đọc từ ảnh, ở màn Xác nhận, bảng Sửa dòng và mục "Chưa nhận ra"; chạm thì mở ảnh nhãn phóng to vào
// hàng, có nút Đóng. Không có dải ảnh với dòng từ thư viện nhãn, dòng thêm tay, hay khi không biết vùng của hàng.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/domain/label_ocr/ocr_page.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';
import 'package:wholewell/ui/supplements/view_models/confirm_ingredients_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/confirm_ingredients_screen.dart';
import 'package:wholewell/ui/supplements/widgets/label_row_image.dart';

import '../../helpers/pump_app.dart';

LabelRowRegion _r(int image, double top, {double angle = 0, double height = 20}) =>
    LabelRowRegion(image, OcrBox(10, top, 210, top + height), angle);

void main() {
  group('vùng của hàng', () {
    test('lấy hàng cuối (hàng có lượng), gộp hàng sát cùng ảnh, cùng góc', () {
      final regions = [_r(0, 100), _r(0, 122), _r(1, 100), _r(0, 400), _r(0, 80, angle: 0.5), null];
      final r = LabelRowRegion.of([0, 1], regions)!;
      expect((r.image, r.box.top, r.box.bottom), (0, 100.0, 142.0));
      // Khác ảnh, khác góc, hay ở xa: không gộp.
      for (final other in [2, 3, 4]) {
        final o = LabelRowRegion.of([other, 1], regions)!;
        expect((o.box.top, o.box.bottom), (122.0, 142.0), reason: 'hàng $other');
      }
      // Không biết vùng của hàng có lượng: không có dải ảnh.
      expect(LabelRowRegion.of([0, 5], regions), isNull);
      expect(LabelRowRegion.of([0, 9], regions), isNull);
      expect(LabelRowRegion.of(const [], regions), isNull);
    });

    test('nối kết quả nhiều ảnh: dời chỉ số ảnh của vùng hàng, ảnh không đọc được tệp thì không có vùng', () {
      final a = OcrLabelResult(lines: const ['Vitamin C 90 mg'], regions: [_r(0, 10)], images: [Uint8List(1)]);
      final noFile = OcrLabelResult(lines: const ['Zinc 8 mg'], regions: [_r(0, 10)]);
      final b = OcrLabelResult(
        lines: const ['Biotin 30 mcg', 'Iron 18 mg'],
        regions: [_r(0, 10), _r(0, 40)],
        images: [Uint8List(2)],
      );
      final all = OcrLabelResult.combine([a, noFile, const OcrLabelResult(errorMessage: 'x'), b]);
      expect(all.lines, ['Vitamin C 90 mg', 'Zinc 8 mg', 'Biotin 30 mcg', 'Iron 18 mg']);
      expect([for (final r in all.regions) r?.image], [0, null, 1, 1]);
      expect(all.images.map((i) => i.length), [1, 2]);
      expect(all.errorMessage, isNull);
    });

    test('bộ đọc ghi các hàng của từng dòng, hàng có lượng đứng cuối', () {
      final pkg = SupplementLabelParser.parsePackage(const [
        'Supplement Facts',
        'Vitamin C 500 mg',
        '(as ascorbic acid)',
        'Zinc (as zinc gluconate)',
        '15 mg',
        'Coenzyme Q10',
        '100 mg',
      ]);
      expect(
        [for (final l in pkg.ingredients) (l.nutrientId, l.rawRows.join(','))],
        [('vitC', '2,1'), ('zinc', '3,4')],
      );
      expect([for (final u in pkg.unrecognized) u.rawRows.join(',')], ['5,6']);
    });
  });

  group('màn', () {
    late Uint8List png;

    setUpAll(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 400, 300), Paint()..color = const Color(0xFF808080));
      final image = await recorder.endRecording().toImage(400, 300);
      png = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      image.dispose();
    });

    Future<ConfirmIngredientsViewModel> open(WidgetTester tester) async {
      usePhoneViewport(tester, size: const Size(400, 1600));
      final state = testApp();
      addTearDown(state.dispose);
      await state.start();
      final vm = ConfirmIngredientsViewModel(
        settings: state.settingsRepository,
        pack: state.pack,
        initialLines: [
          EditableIngredient(
            nutrientId: 'vitC',
            labelAmount: 90,
            labelUnit: LabelUnit.mg,
            origin: IngredientOrigin.ocr,
            labelRegion: _r(0, 40),
            labelRowText: 'Vitamin C 90 mg',
          ),
          // Dòng thêm tay: không có dải ảnh.
          EditableIngredient(nutrientId: 'zinc', labelAmount: 8, labelUnit: LabelUnit.mg),
        ],
        rawOcrLines: const ['Vitamin C 90 mg', 'Coenzyme Q10', '100 mg'],
        unrecognized: const [
          UnrecognizedRow(
            text: 'Coenzyme Q10 100 mg',
            name: 'Coenzyme Q10',
            amount: 100,
            unit: LabelUnit.mg,
            rawIndex: 2,
            nameRawIndex: 1,
          ),
        ],
        rowRegions: [_r(0, 40), _r(0, 70), _r(0, 92)],
        labelImages: [png],
      );
      addTearDown(vm.dispose);
      await pumpApp(tester, state, ConfirmIngredientsScreen(viewModel: vm, onConfirmed: (_, _) async {}));
      await _decode(tester);
      return vm;
    }

    testWidgets('dải ảnh dưới dòng đọc từ ảnh và hàng "Chưa nhận ra"; không có dưới dòng thêm tay', (tester) async {
      await open(tester);
      expect(find.byType(LabelRowStrip), findsNWidgets(2));
      expect(find.bySemanticsLabel('Ảnh hàng trên nhãn: Vitamin C 90 mg. Chạm để phóng to.'), findsOneWidget);
      expect(find.bySemanticsLabel('Ảnh hàng trên nhãn: Coenzyme Q10 100 mg. Chạm để phóng to.'), findsOneWidget);
      // Cao khoảng 32, giữ tỷ lệ (hàng 200 × 20 kèm lề).
      final strip = tester.getSize(_image(find.byType(LabelRowStrip).first));
      expect(strip.height, closeTo(LabelRowStrip.height, 0.5));
      expect(strip.width, greaterThan(strip.height * 5));
      // Hai hàng (tên và lượng) gộp làm một dải: rộng hơn tỷ lệ, cùng chiều cao.
      final two = tester.getSize(_image(find.byType(LabelRowStrip).last));
      expect(two.height, closeTo(LabelRowStrip.height, 0.5));
      expect(two.width, lessThan(strip.width));
    });

    testWidgets('chạm dải ảnh: hộp thoại "Ảnh nhãn", nút Đóng', (tester) async {
      await open(tester);
      await tester.tap(find.bySemanticsLabel('Ảnh hàng trên nhãn: Vitamin C 90 mg. Chạm để phóng to.'));
      await tester.pumpAndSettle();
      expect(find.text('Ảnh nhãn'), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await tester.tap(find.text('Đóng'));
      await tester.pumpAndSettle();
      expect(find.text('Ảnh nhãn'), findsNothing);
    });

    testWidgets('trợ năng: chạm Semantics vào dải ảnh cũng mở hộp thoại (kiểm toán S24 22/12/2026, mục 8)', (
      tester,
    ) async {
      await open(tester);
      final handle = tester.ensureSemantics();
      await tester.pump();
      tester.semantics.tap(find.semantics.byLabel('Ảnh hàng trên nhãn: Vitamin C 90 mg. Chạm để phóng to.'));
      await tester.pumpAndSettle();
      expect(find.text('Ảnh nhãn'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('bảng Sửa dòng có dải ảnh của hàng; xác nhận thì dòng giữ vùng của hàng', (tester) async {
      final vm = await open(tester);
      await tester.tap(find.byTooltip('Sửa').first);
      await tester.pumpAndSettle();
      await _decode(tester);
      expect(find.text('Sửa dòng'), findsOneWidget);
      expect(find.bySemanticsLabel('Ảnh hàng trên nhãn: Vitamin C 90 mg. Chạm để phóng to.'), findsOneWidget);
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();
      expect(vm.lines.first.labelRegion, isNotNull);
      expect(vm.lines.first.labelRowText, 'Vitamin C 90 mg');
    });

    testWidgets('không có ảnh nhãn (thư viện nhãn, sửa sản phẩm đã lưu): không có dải ảnh', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 1600));
      final state = testApp();
      addTearDown(state.dispose);
      await state.start();
      final vm = ConfirmIngredientsViewModel(
        settings: state.settingsRepository,
        pack: state.pack,
        initialLines: [
          EditableIngredient(nutrientId: 'vitC', labelAmount: 90, labelUnit: LabelUnit.mg, labelRegion: _r(0, 40)),
        ],
        fromDsld: true,
      );
      addTearDown(vm.dispose);
      await pumpApp(tester, state, ConfirmIngredientsScreen(viewModel: vm, onConfirmed: (_, _) async {}));
      expect(find.byType(LabelRowStrip), findsNothing);
    });
  });
}

/// Phần ảnh của dải ảnh (dải ảnh căn đầu dòng trong cả bề ngang).
Finder _image(Finder strip) => find.descendant(of: strip, matching: find.byType(CustomPaint)).first;

/// Giải mã ảnh chạy ngoài đồng hồ giả của test.
Future<void> _decode(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pumpAndSettle();
}
