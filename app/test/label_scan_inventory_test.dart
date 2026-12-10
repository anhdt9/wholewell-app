import 'dart:io';

import 'package:design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/services/barcode_service.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/labels.dart';

import 'helpers/pump_app.dart';

import 'package:wholewell/domain/supplement_label_parser.dart';
import 'package:wholewell/ui/core/floating_tab_bar.dart';

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  group('SupplementLabelParser', () {
    test('phân tích đúng các dòng tiếng Anh/tiếng Việt, hợp chất và chất ngoài gói', () {
      final parsed = SupplementLabelParser.parseLines(const [
        'Supplement Facts',
        'Vitamin D3 (cholecalciferol) 1000 IU',
        'Calcium (as calcium carbonate) 1250 mg',
        'Iron (ferrous fumarate) 100 mg',
        'Coenzyme Q10 30 mg',
      ]);
      expect(parsed, hasLength(4));
      expect(parsed[0].nutrientId, 'vitD');
      expect(parsed[0].amount, 1000);
      expect(parsed[0].unit, LabelUnit.iu);

      // 21 CFR 101.36(b)(2)(ii): "(as calcium carbonate)" thì 1250 là lượng canxi nguyên tố (Bổ sung 1, B1.8);
      // giữ dạng để quy tắc "uống canxi carbonat cùng bữa ăn" vẫn chạy.
      expect(parsed[1].nutrientId, 'calcium');
      expect(parsed[1].form, 'calcium_carbonate');
      expect(parsed[1].compoundKind, CompoundKind.elemental);
      expect(parsed[1].amount, 1250);

      // Có tên chất và tên hợp chất nhưng không rõ cách ghi: chưa rõ dạng (tính giới hạn thận trọng nhất).
      expect(parsed[2].nutrientId, 'iron');
      expect(parsed[2].form, NutrientForm.unknown);
      expect(parsed[2].compoundKind, CompoundKind.unknown);
      expect(parsed[2].amount, 100);

      expect(parsed[3].nutrientId, isNull);
      expect(parsed[3].freeName, 'Coenzyme Q10');
      expect(parsed[3].amount, 30);
    });

    test('parsePackage ghép dòng 2 cột, hỗ trợ 1,250 và gợi ý tên/số viên từ ảnh mặt trước', () {
      final pkg = SupplementLabelParser.parsePackage(const [
        'Nature Made D3 + Calcium',
        '60 Tablets',
        'Supplement Facts',
        'Vitamin D3',
        '1000 IU',
        'Calcium (as calcium carbonate) 1,250 mg',
      ]);
      expect(pkg.suggestedProductName, 'Nature Made D3 + Calcium');
      expect(pkg.suggestedBoxRemaining, 60);
      expect(pkg.suggestedCountUnit, CountUnit.tablet);
      expect(pkg.ingredients, hasLength(2));
      expect(pkg.ingredients[0].nutrientId, 'vitD');
      expect(pkg.ingredients[0].amount, 1000);
      expect(pkg.ingredients[1].nutrientId, 'calcium');
      expect(pkg.ingredients[1].amount, 1250);
      expect(pkg.ingredients[1].compoundKind, CompoundKind.elemental);
    });

    test('parsePackage xử lý đúng text OCR thật từ nhãn SCanPrev Zinc Bis Glycinate 25', () {
      final pkg = SupplementLabelParser.parsePackage(const [
        'SCanPrev',
        'Zinc',
        'Bis Glycinate e 25',
        '25mg of Pure Elementa inc perCopulo',
        'P PROESSENIA',
        '7B19240 VEGETARE CAPSUES VO',
        'MATURAL HEALIH PRODUCTS',
      ]);
      expect(pkg.suggestedProductName, 'SCanPrev');
      expect(pkg.ingredients, hasLength(1));
      expect(pkg.ingredients.single.nutrientId, 'zinc');
      expect(pkg.ingredients.single.amount, 25);
      expect(pkg.ingredients.single.unit, LabelUnit.mg);
      expect(pkg.ingredients.single.compoundKind, CompoundKind.elemental);
    });

    test('parsePackage fuzzy matching sửa lỗi OCR sai ký tự chất, dạng và đơn vị', () {
      final pkg = SupplementLabelParser.parsePackage(const [
        'Serving Size: 2 Capsules',
        'Caleium carbonat 1250 mq',
        'Cholecalciferol 1000 1U',
        'Zine 500 meg',
      ]);
      expect(pkg.suggestedUnitsPerServing, 2);
      expect(pkg.ingredients, hasLength(3));
      expect(pkg.ingredients[0].nutrientId, 'calcium');
      expect(pkg.ingredients[0].form, 'calcium_carbonate');
      expect(pkg.ingredients[0].compoundKind, CompoundKind.compound);
      expect(pkg.ingredients[0].unit, LabelUnit.mg);
      expect(pkg.ingredients[1].nutrientId, 'vitD');
      expect(pkg.ingredients[1].unit, LabelUnit.iu);
      expect(pkg.ingredients[2].nutrientId, 'zinc');
      expect(pkg.ingredients[2].unit, LabelUnit.ug);

      final viPkg = SupplementLabelParser.parsePackage(const [
        'Khẩu phần: 2 viên',
        'Mỗi lần uống 1 gói',
        'Vitamin C 500 mg',
        'Folate (as Folic Acid) 667 mcg DFE',
      ]);
      expect(viPkg.suggestedUnitsPerServing, 2);
      expect(viPkg.suggestedBoxRemaining, isNull);
      expect(viPkg.ingredients[1].nutrientId, 'folate');
      expect(viPkg.ingredients[1].unit, LabelUnit.ugDfe);
      expect(unitLabel(LabelUnit.ugDfe.name), 'µg DFE');
      expect(unitLabel(LabelUnit.ugRae.name), 'µg RAE');
      expect(unitLabel(LabelUnit.mgNe.name), 'mg NE');
      expect(unitLabel(LabelUnit.iu.name), 'IU');
      expect(unitLabel(LabelUnit.ug.name), 'µg');

      final nwPkg = SupplementLabelParser.parsePackage(const [
        "Nature's Way Kids Smart",
        'Vitamin D3 25 micrograms',
        'Vitamin C 100 milligrams',
        'Vitamin A 225 micrograms RE',
      ]);
      expect(nwPkg.ingredients, hasLength(3));
      expect(nwPkg.ingredients[0].nutrientId, 'vitD');
      expect(nwPkg.ingredients[0].unit, LabelUnit.ug);
      expect(nwPkg.ingredients[1].nutrientId, 'vitC');
      expect(nwPkg.ingredients[1].unit, LabelUnit.mg);
      expect(nwPkg.ingredients[2].nutrientId, 'vitA');
      expect(nwPkg.ingredients[2].amount, 225);
      expect(nwPkg.ingredients[2].unit, LabelUnit.ug);
      expect(nwPkg.ingredients[2].form, NutrientForm.unknown);

      final longParagraph = SupplementLabelParser.parsePackage(const [
        'Each capsule contains: Vitamin A (retinyl palmitate) 225 micrograms RE, Vitamin D3 25 micrograms, Calcium (as calcium carbonate) 1,250 mg',
        'Vitamin B1 10 mg Vitamin B2 10 mg Vitamin B6 5 mg',
      ]);
      expect(longParagraph.ingredients, hasLength(6));
      expect(longParagraph.ingredients[0].nutrientId, 'vitA');
      expect(longParagraph.ingredients[0].form, NutrientForm.retinol);
      expect(longParagraph.ingredients[1].nutrientId, 'vitD');
      expect(longParagraph.ingredients[2].nutrientId, 'calcium');
      expect(longParagraph.ingredients[2].amount, 1250);
      expect(longParagraph.ingredients[3].nutrientId, 'thiamin');
      expect(longParagraph.ingredients[4].nutrientId, 'riboflavin');
      expect(longParagraph.ingredients[5].nutrientId, 'vitB6');
    });

    test('parseAiJson đọc JSON từ Gemini Nano và trả null khi JSON lỗi', () {
      expect(SupplementLabelParser.parseAiJson('not-json', const []), isNull);
      final pkg = SupplementLabelParser.parseAiJson(
        '{"productName":"Sports Research B-Complex","boxCount":120,"servings":2,"unit":"capsule", '
        '"ingredients":[{"name":"Folate","amount":667,"unit":"ug_dfe","form":"L-5-Methylfolate","elemental":false}, '
        '{"name":"Vitamin B12","amount":500,"unit":"ug","form":"Methylcobalamin","elemental":false}]}',
        const ['raw'],
      );
      expect(pkg, isNotNull);
      expect(pkg!.suggestedProductName, 'Sports Research B-Complex');
      expect(pkg.suggestedBoxRemaining, 120);
      expect(pkg.suggestedUnitsPerServing, 2);
      expect(pkg.suggestedCountUnit, CountUnit.capsule);
      expect(pkg.ingredients, hasLength(2));
      expect(pkg.ingredients[0].nutrientId, 'folate');
      expect(pkg.ingredients[0].unit, LabelUnit.ugDfe);
      expect(pkg.ingredients[1].nutrientId, 'vitB12');
      expect(pkg.ingredients[1].unit, LabelUnit.ug);
    });

    group('ô hạn dùng tự thêm dấu /', () {
      const f = ExpiryMonthInputFormatter();
      String type(String old, String next) =>
          f.formatEditUpdate(TextEditingValue(text: old), TextEditingValue(text: next)).text;

      test('gõ đủ 2 số tháng thì thêm /, rồi chỉ cần gõ năm', () {
        expect(type('', '1'), '1');
        expect(type('1', '11'), '11/');
        expect(type('11/', '11/2'), '11/2');
        expect(type('11/202', '11/2027'), '11/2027');
        expect(parseExpiryMmYyyy(type('11/202', '11/2027')).yyyyMm, '2027-11');
      });

      test('số đầu từ 2 đến 9 là tháng một chữ số', () {
        expect(type('', '8'), '08/');
        expect(type('', '0'), '0');
      });

      test('xóa lùi qua dấu / không bị thêm lại', () {
        expect(type('08/', '08'), '08');
        expect(type('08', '0'), '0');
        expect(type('08/2', '08/'), '08/');
      });

      test('chỉ nhận số, tối đa 6 chữ số; dán 08/2027 giữ nguyên', () {
        expect(type('', '08/2027'), '08/2027');
        expect(type('08/2027', '08/20275'), '08/2027');
        expect(type('', 'ab'), '');
      });
    });

    test('parseExpiryMmYyyy kiểm hợp lệ tháng 01..12 và chuyển sang YYYY-MM', () {
      expect(parseExpiryMmYyyy('').ok, isTrue);
      expect(parseExpiryMmYyyy('').yyyyMm, isNull);
      expect(parseExpiryMmYyyy('08/2027'), (ok: true, yyyyMm: '2027-08'));
      expect(parseExpiryMmYyyy('13/2027').ok, isFalse);
      expect(parseExpiryMmYyyy('00/2027').ok, isFalse);
      expect(parseExpiryMmYyyy('2027-08').ok, isFalse);
    });
  });

  group('Luồng Việc 5: 4 tab, OCR giả lập, mã vạch, kho và cảnh báo', () {
    Future<AppBootstrap> makeReadyState({required FakeOcrService ocr, required FakeBarcodeService scanner}) async {
      final repo = InMemoryJournalRepository();
      await repo.saveProfileWithCaution(
        const Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.inactive),
        caution: false,
      );
      await repo.saveHideCalories(false);
      await repo.saveOnboardingStep(OnboardingStep.done);
      final state = testApp(pack: pack, repo: repo, ocr: ocr, barcodeService: scanner);
      await state.start();
      return state;
    }

    testWidgets('quét mã vạch, từ chối camera -> thư viện OCR, cảnh báo mg/µg, xác nhận từng dòng, lưu và quét lại', (
      tester,
    ) async {
      final ocr = FakeOcrService(
        nextCaptureResult: const OcrImagePickResult(permissionDenied: true),
        nextGalleryResult: const OcrImagePickResult(paths: ['/fake/label.jpg']),
        nextOcrResult: const OcrLabelResult(lines: ['Vitamin D3 25 mg', 'Calcium carbonate 1250 mg']),
      );
      final scanner = FakeBarcodeService(nextBarcode: '8935001122');
      final state = await makeReadyState(ocr: ocr, scanner: scanner);

      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      // Mở tab Bổ sung (tab 3/4).
      await tester.tap(find.descendant(of: find.byType(FloatingTabBar), matching: find.text('Bổ sung')));
      await tester.pumpAndSettle();
      expect(find.text('Chưa có sản phẩm bổ sung nào.'), findsOneWidget);

      await tester.tap(find.text('Thêm sản phẩm'));
      await tester.pumpAndSettle();

      // Quét mã vạch chưa có trong máy.
      await tester.tap(find.text('Quét mã vạch'));
      await tester.pumpAndSettle();
      expect(find.textContaining('8935001122'), findsOneWidget);

      // Chụp ảnh bị từ chối quyền camera -> thông báo chuyển sang chọn ảnh thư viện + nút Mở cài đặt.
      await tester.ensureVisible(find.text('Chụp ảnh nhãn (tên, thành phần)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chụp ảnh nhãn (tên, thành phần)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Chưa có quyền máy ảnh'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Mở cài đặt'), findsOneWidget, reason: 'nút viền trên thẻ lỗi');

      // Chọn ảnh từ thư viện -> bấm Đọc 1 ảnh -> mở Xác nhận thành phần.
      await tester.ensureVisible(find.text('Chọn ảnh từ thư viện'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chọn ảnh từ thư viện'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Đọc 1 ảnh'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đọc 1 ảnh'));
      await tester.pumpAndSettle();
      expect(find.text('Xác nhận thành phần'), findsOneWidget);
      // Vitamin D3 25 mg phải hiện cảnh báo nghi nhầm đơn vị!
      expect(find.textContaining('kiểm lại đơn vị mg/µg'), findsOneWidget);

      // Nút Tiếp tục chưa bật vì chưa xác nhận dòng nào.
      expect(find.text('Đã xác nhận 0/2 dòng'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Tiếp tục')).onPressed, isNull);

      // Sửa Vitamin D3 thành 25 µg rồi xác nhận cả 2 dòng.
      await tester.tap(find.byTooltip('Sửa').first);
      await tester.pumpAndSettle();
      await pickFromDropdown(tester, find.byType(DsDropdown<LabelUnit>), 'µg');
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();
      expect(find.textContaining('kiểm lại đơn vị mg/µg'), findsNothing);

      // Đánh dấu xác nhận dòng Canxi còn lại.
      await tester.tap(find.byType(Checkbox).last);
      await tester.pumpAndSettle();
      expect(find.text('Đã xác nhận 2/2 dòng'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Tiếp tục'));
      await tester.pumpAndSettle();

      // Nhập tên sản phẩm và hạn dùng sai rồi sửa thành đúng.
      await tester.enterText(find.widgetWithText(TextField, 'Tên sản phẩm'), 'Canxi D3 Test');
      await tester.enterText(find.widgetWithText(TextField, 'Số còn lại'), '30');
      await tester.enterText(find.widgetWithText(TextField, 'Hạn dùng'), '13/2027');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Nhập hạn dùng theo tháng/năm (MM/YYYY), tháng từ 01 đến 12.'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextField, 'Hạn dùng'), '08/2027');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();

      // Đã sang Chi tiết sản phẩm: Canxi carbonat 1.250 mg -> nguyên tố 500 mg.
      expect(find.text('Canxi D3 Test'), findsOneWidget);
      // Mục thành phần thu gọn sẵn: mở ra mới thấy lượng.
      expect(find.text('500 mg'), findsNothing);
      await tester.tap(find.textContaining('Thành phần mỗi khẩu phần'));
      await tester.pumpAndSettle();
      expect(find.text('500 mg'), findsOneWidget);
      expect(find.textContaining('Còn 30\u00a0viên'), findsOneWidget);

      // Quay về Bổ sung -> bấm Thêm sản phẩm -> quét lại đúng mã vạch -> mở thẳng Chi tiết sản phẩm.
      await pageBack(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Thêm sản phẩm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Quét mã vạch'));
      await tester.pumpAndSettle();
      expect(find.text('Canxi D3 Test'), findsOneWidget);
    });

    testWidgets('hộp hết hạn hỏi Trừ/Không trừ, vừa shortfall vừa vượt UL chỉ hiện 1 bảng cảnh báo', (tester) async {
      final ocr = FakeOcrService();
      final scanner = FakeBarcodeService();
      final state = await makeReadyState(ocr: ocr, scanner: scanner);

      final pid = await state.createProductWithIngredientsAndBox(
        name: 'Magie Cao',
        countUnit: CountUnit.tablet,
        unitsPerServing: 1,
        ingredients: const [
          IngredientDraft(
            nutrientId: 'magnesium',
            form: NutrientForm.unknown,
            amountPerServing: 400,
            unit: 'mg',
            labelAmount: 400,
            labelUnit: 'mg',
            origin: IngredientOrigin.manual,
            confirmed: true,
          ),
        ],
        initialBoxRemaining: 1,
        initialBoxExpiryMonth: '2025-01', // Đã hết hạn
      );
      expect(pid, isNotNull);

      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      // 3 chạm từ nút nổi Ghi: Ghi -> Bổ sung -> chọn sản phẩm -> Lưu.
      await tester.tap(find.byTooltip('Ghi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bổ sung').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Magie Cao'));
      await tester.pumpAndSettle();

      // Đổi sang 2 khẩu phần (hộp hết hạn chỉ còn 1 -> vừa NeedsExpiredChoice vừa shortfall = 1) và vượt UL 400*2 = 800 > 350.
      await tester.enterText(find.byType(TextField).first, '2');
      await tester.tap(find.text('Lưu').last);
      await tester.pumpAndSettle();

      // Hiện hộp thoại hỏi trừ hộp hết hạn.
      expect(find.text('Trừ vào hộp đã hết hạn?'), findsOneWidget);
      await tester.tap(find.text('Trừ'));
      await tester.pumpAndSettle();

      // Chỉ 1 phản hồi chính: Bảng cảnh báo vượt UL kèm dòng "Kho đã hết" và nút "Thêm hộp" bên trong.
      expect(find.textContaining('Magie vượt giới hạn an toàn'), findsAtLeastNWidgets(1));
      expect(find.textContaining('⚠'), findsNothing, reason: 'thẻ cảnh báo đã có biểu tượng');
      expect(find.text('Kho đã hết'), findsOneWidget);
      expect(find.text('Thêm hộp'), findsOneWidget, reason: 'chỉ nút, chữ không lặp lại hành động');
      expect(find.byType(SnackBar), findsNothing);

      // Đóng bảng cảnh báo -> sang Nhật ký phải hiện đúng tên sản phẩm "Magie Cao" (không bị "Bổ sung").
      await tester.tap(find.text('Đã hiểu'));
      await tester.pumpAndSettle();
      await openDiaryDay(tester);
      await tester.pumpAndSettle();
      expect(find.text('Magie Cao'), findsOneWidget);
    });

    testWidgets('sửa lần uống Ghi một lần giữ tên mới và khôi phục dạng Vitamin A/E', (tester) async {
      final state = await makeReadyState(ocr: FakeOcrService(), scanner: FakeBarcodeService());
      await state.supplementDoseRepository
          .recordDose(
            name: 'Viên cũ',
            servings: 1,
            at: DateTime(state.day.year, state.day.month, state.day.day, 9, 0),
            lines: const [
              IntakeLine(
                nutrientId: 'vitE',
                source: IntakeSource.supplement,
                form: NutrientForm.synthetic2r,
                labelAmount: 100,
                labelUnit: 'iu',
                amounts: {'vitE': 45},
                ulAmounts: {'vitE': 90.9},
              ),
              IntakeLine(
                nutrientId: 'vitA',
                source: IntakeSource.supplement,
                form: NutrientForm.betaCarotene,
                labelAmount: 1000,
                labelUnit: 'iu',
                amounts: {'vitA': 300},
              ),
            ],
            summaryLabel: 'Viên cũ',
          )
          .ok;

      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      await openDiaryDay(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Viên cũ'));
      await tester.pumpAndSettle();

      // Khôi phục đúng dạng Vitamin E tổng hợp và Vitamin A beta-caroten (ô chọn retinol chưa đánh dấu).
      expect(find.text('Dạng tổng hợp (dl-alpha)'), findsOneWidget);
      final vitABox = tester.widget<CheckboxRow>(find.byType(CheckboxRow));
      expect(vitABox.value, isFalse);

      // Đổi tên mới -> Lưu -> Nhật ký hiện tên mới.
      await tester.enterText(find.widgetWithText(TextField, 'Tên sản phẩm (tùy chọn)'), 'Viên mới');
      await tester.tap(find.text('Lưu').last);
      await tester.pumpAndSettle();
      expect(find.text('Viên mới'), findsOneWidget);
    });

    testWidgets('OCR đọc nhầm đơn vị (Folate 400 mg) không crash đỏ và cho phép sửa sang µg', (tester) async {
      final ocr = FakeOcrService(
        nextGalleryResult: const OcrImagePickResult(paths: ['/fake/bcomplex.jpg']),
        nextOcrResult: const OcrLabelResult(
          lines: ['Sports Research B-Complex', 'Folate 400 mg', 'Vitamin B12 500 mcg'],
        ),
      );
      final state = await makeReadyState(ocr: ocr, scanner: FakeBarcodeService());

      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      await tester.tap(find.descendant(of: find.byType(FloatingTabBar), matching: find.text('Bổ sung')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thêm sản phẩm'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Chọn ảnh từ thư viện'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chọn ảnh từ thư viện'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Đọc 1 ảnh'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đọc 1 ảnh'));
      await tester.pumpAndSettle();

      // Không crash đỏ, hiện cảnh báo đơn vị chưa phù hợp cho Folate 400 mg.
      expect(find.text('Xác nhận thành phần'), findsOneWidget);
      expect(find.textContaining('chưa phù hợp với chất này'), findsOneWidget);

      // Sửa Folate: `mg` không hợp nên ô đơn vị để trống (không tự chọn), chọn µg -> cảnh báo biến mất.
      await tester.tap(find.byTooltip('Sửa').first);
      await tester.pumpAndSettle();
      await pickFromDropdown(tester, find.byType(DsDropdown<LabelUnit>), 'µg');
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();
      expect(find.textContaining('chưa phù hợp với chất này'), findsNothing);
    });

    testWidgets('OCR nhiều chất có nút Chọn tất cả / Bỏ chọn tất cả mà không tự lưu', (tester) async {
      final ocr = FakeOcrService(
        nextGalleryResult: const OcrImagePickResult(paths: ['/fake/multi.jpg']),
        nextOcrResult: const OcrLabelResult(lines: ['Vitamin C 500 mg', 'Zinc Gluconate 15 mg']),
      );
      final state = await makeReadyState(ocr: ocr, scanner: FakeBarcodeService());

      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      await tester.tap(find.descendant(of: find.byType(FloatingTabBar), matching: find.text('Bổ sung')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thêm sản phẩm'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Chọn ảnh từ thư viện'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chọn ảnh từ thư viện'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Đọc 1 ảnh'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đọc 1 ảnh'));
      await tester.pumpAndSettle();

      expect(find.text('Đã xác nhận 0/2 dòng'), findsOneWidget);
      await tester.tap(find.text('Chọn tất cả (2)'));
      await tester.pumpAndSettle();

      expect(find.text('Đã xác nhận 2/2 dòng'), findsOneWidget);
      expect(find.text('Bỏ chọn tất cả'), findsOneWidget);
      expect(await state.allProducts(), isEmpty);

      await tester.tap(find.text('Bỏ chọn tất cả'));
      await tester.pumpAndSettle();
      expect(find.text('Đã xác nhận 0/2 dòng'), findsOneWidget);
    });
  });
}
