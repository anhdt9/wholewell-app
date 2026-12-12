// Đánh giá chất lượng app 08/12/2026 (docs/audit-chat-luong-app-2026-12-08.md): mỗi nhóm test là tiêu chí kiểm lại
// của một mục. Mục 4 (cơm trắng) và phần dữ liệu của mục 2 kiểm trong tools/check_food_library.py (CI).
import 'dart:async';
import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/data/repositories/backup_repository.dart';
import 'package:wholewell/data/services/drive/google_drive.dart' show readBackupStream;
import 'package:wholewell/data/services/drive_service.dart';
import 'package:wholewell/data/services/error_log.dart';
import 'package:wholewell/domain/dose_lines.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/label_food_builder.dart';
import 'package:wholewell/domain/models/editable_ingredient.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

import 'helpers/pump_app.dart';

const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.lowActive,
);

DsldProductDetail _dsld(List<DsldFact> facts) => DsldProductDetail(
  dsldId: 1,
  barcode: '000',
  productName: 'Test',
  brandName: 'Brand',
  servingSize: '1 Tablet',
  supplementForm: 'Tablet',
  netContents: '60',
  suggestedUse: '',
  otherIngredients: '',
  facts: facts,
);

DsldFact _fact(String ingredient, String amount, String unit, {String category = 'mineral'}) =>
    DsldFact(ingredient: ingredient, category: category, amount: amount, unit: unit, dvPercent: '', dvGroup: '');

ProductIngredient _ingredient(EditableIngredient e) => ProductIngredient(
  id: 1,
  productId: 1,
  nutrientId: e.nutrientId,
  freeName: e.freeName,
  form: e.form,
  amountPerServing: e.labelAmount,
  unit: e.labelUnit?.name,
  labelAmount: e.labelAmount,
  labelUnit: e.labelUnit?.name,
  isCompound: e.isCompound,
  origin: IngredientOrigin.barcode,
  confirmed: true,
);

FoodEntry _food(String? foodRef, List<IntakeLine> lines) => FoodEntry(
  id: 1,
  at: DateTime(2026, 12, 8, 12),
  day: '2026-12-08',
  meal: Meal.lunch,
  name: 'Món',
  foodRef: foodRef,
  portionUnit: 'g',
  portionQty: 100,
  labelBasisQty: null,
  labelBasisUnit: null,
  addedSugarKnown: true,
  packVersion: 'test',
  lines: lines,
);

IntakeLine _l(String id, double v, {IntakeSource source = IntakeSource.food}) =>
    IntakeLine(nutrientId: id, source: source, amounts: {id: v});

void main() {
  final pack = testPack;

  group('mục 1: natri trên nhãn bổ sung', () {
    String? id(String line) => SupplementLabelParser.parseLines([line]).single.nutrientId;

    test('bộ đọc chữ nhận natri khi là tên của dòng, không nhận tên muối', () {
      for (final line in const [
        'Sodium 200 mg',
        'Natri 200 mg',
        'Sodium (as sodium chloride) 200 mg',
        '• Sodium 5 mg',
      ]) {
        expect(id(line), 'sodium', reason: line);
      }
      expect(id('Sodium Ascorbate 500 mg'), 'vitC');
      for (final line in const ['Sodium Hyaluronate 100 mg', 'Sodium Chloride 500 mg', 'Sodium Bicarbonate 300 mg']) {
        expect(id(line), isNull, reason: line);
      }
    });

    test('nhập từ bộ đọc chữ và từ DSLD: 2.200 mg đã ghi + 200 mg từ viên = 2.400 mg, có cảnh báo vượt giới hạn', () {
      final ocr = SupplementLabelParser.parseLines(['Sodium 200 mg']).single;
      final fromOcr = EditableIngredient(
        nutrientId: ocr.nutrientId,
        form: ocr.form,
        labelAmount: ocr.amount,
        labelUnit: ocr.unit,
        isCompound: ocr.compoundKind != CompoundKind.elemental,
        origin: IngredientOrigin.ocr,
        confirmed: true,
      );
      final fromDsld = DsldIngredientMapper.mapProduct(_dsld([_fact('Sodium', '200', 'mg')]), pack).ingredients.single;
      for (final (how, e) in [('OCR', fromOcr), ('DSLD', fromDsld)]) {
        final lines = doseLinesFromIngredients(pack, [_ingredient(e)], 1);
        expect(lines.single.amounts, {'sodium': 200}, reason: how);
        final report = dailyReport(pack, _profile, [
          ...intakeItemsOfFood(_food('usda:1', [_l('energyKcal', 500), _l('sodium', 2200)])),
          ...intakeItemsOfDose(
            DoseEntry(
              id: 1,
              at: DateTime(2026, 12, 8, 8),
              day: '2026-12-08',
              productId: 1,
              name: 'Viên',
              kind: DoseKind.oneOff,
              servings: 1,
              packVersion: 'test',
              lines: lines,
              deductions: const [],
            ),
          ),
        ]);
        final na = report.nutrients.singleWhere((s) => s.nutrientId == 'sodium');
        expect(na.amount, 2400, reason: how);
        expect(report.ulFlags.map((f) => f.nutrientId), contains('sodium'), reason: how);
      }
    });
  });

  group('mục 2: món thư viện thiếu số năng lượng', () {
    test('xem trước khẩu phần: không có dòng năng lượng là "chưa rõ"; 0 kcal nguồn ghi rõ giữ số 0', () {
      final oil = LabelFoodBuilder.previewFromLines([_l('fat', 9.37)], sugarKnown: true);
      expect(oil.kcal, isNull);
      expect(oil.fat, 9.37);
      final water = LabelFoodBuilder.previewFromLines([_l('energyKcal', 0), _l('sodium', 5)], sugarKnown: true);
      expect(water.kcal, 0);
    });

    test('sửa khẩu phần món thư viện thiếu năng lượng: "chưa rõ", không phải 0 kcal', () {
      const oil = FoodDetail(
        id: 'usda:748608',
        kind: FoodKind.usdaFoundation,
        nameVi: 'Oil, olive, extra virgin',
        isEstimate: false,
        addedSugarKnown: true,
        niacinFortifiedUnseparated: false,
        folateUnseparated: false,
        portions: [],
        nutrientsPer100g: [FoodNutrientPer100g(nutrientId: 'fat', source: IntakeSource.food, amount: 93.7, unit: 'g')],
      );
      final entry = _food('usda:748608', [_l('fat', 9.37)]);
      expect(LabelFoodBuilder.previewEditEntryKcal(entry, qty: 20, unitLabel: 'g', libraryDetail: oil), isNull);
    });

    test('báo cáo ngày: món thiếu năng lượng được đếm là thiếu, món 0 kcal nguồn ghi rõ thì không', () {
      final report = dailyReport(pack, _profile, [
        ...intakeItemsOfFood(_food('usda:748608', [_l('fat', 9.37)])),
        ...intakeItemsOfFood(_food('usda:2710707', [_l('energyKcal', 0), _l('sodium', 10)])),
        ...intakeItemsOfFood(_food('recipe:com-trang', [_l('energyKcal', 195), _l('carbohydrate', 42)])),
      ]);
      expect(report.foodsMissingEnergy, 1);
      expect(report.energyInKcal, 195);
    });
  });

  group('mục 3: tệp JSON tạm khi xuất', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('ww_export_'));
    tearDown(() => tmp.deleteSync(recursive: true));

    test('tệp tạm còn sót (app bị đóng lúc bộ chọn đang mở) bị xóa; tệp khác trong thư mục tạm giữ nguyên', () async {
      final service = PlatformBridgeBackupFileService(tempDir: () async => tmp);
      final left = File('${tmp.path}/${PlatformBridgeBackupFileService.exportTempName}')..writeAsStringSync('{}');
      final other = File('${tmp.path}/other.tmp')..writeAsStringSync('x');
      await service.purgeTempFiles();
      expect(left.existsSync(), isFalse);
      expect(other.existsSync(), isTrue);
      await service.purgeTempFiles(); // không có tệp: không lỗi
    });

    test('mở app và xóa toàn bộ dữ liệu đều dọn tệp tạm (cả ảnh nhãn)', () async {
      final files = FakeBackupFileService();
      final ocr = FakeOcrService();
      final errorLog = FakeErrorLogService('x');
      final state = testApp(pack: pack, backupFiles: files, ocr: ocr, errorLog: errorLog);
      addTearDown(state.dispose);
      await state.start();
      await Future<void>.delayed(Duration.zero);
      expect((files.purgeCalls, ocr.purgeCalls), (1, 1));
      expect(errorLog.clears, 0, reason: 'mở app không xóa nhật ký lỗi');
      await state.clear();
      expect((files.purgeCalls, ocr.purgeCalls), (2, 2));
      // Xóa toàn bộ dữ liệu xóa cả nhật ký lỗi (đặc tả error-log-export).
      expect(errorLog.clears, 1);
    });
  });

  group('mục 5: chất xơ trên nhãn DSLD', () {
    test('dòng tổng và dòng chất xơ hòa tan: chỉ giữ dòng tổng, như bộ đọc chữ (5 g, không phải 9 g)', () {
      final mapped = DsldIngredientMapper.mapProduct(
        _dsld([
          _fact('Dietary Fiber', '5', 'Gram(s)', category: 'fiber'),
          _fact('Soluble Fiber', '4', 'Gram(s)', category: 'fiber'),
          _fact('Zinc', '10', 'mg'),
        ]),
        pack,
      );
      expect([for (final l in mapped.ingredients) (l.nutrientId, l.labelAmount)], [('fiber', 5.0), ('zinc', 10.0)]);
      final ocr = SupplementLabelParser.parseLines(['Dietary Fiber 5 g', 'Soluble Fiber 4 g']);
      expect([for (final l in ocr) (l.nutrientId, l.amount)], [('fiber', 5.0)]);
    });
  });

  group('mục 6: tải bản sao lưu từ Drive', () {
    test('luồng lớn hơn 50 MiB: dừng đọc ngay khi vượt, báo như tệp hỏng', () async {
      const mib = 1024 * 1024;
      var read = 0;
      final chunk = List<int>.filled(mib, 0);
      Stream<List<int>> sixtyMib() async* {
        for (var i = 0; i < 60; i++) {
          read++;
          yield chunk;
        }
      }

      await expectLater(
        readBackupStream(sixtyMib()),
        throwsA(isA<BackupCorruptedException>().having((e) => e.reason, 'reason', 'too_large')),
      );
      expect(read, 51, reason: 'ngừng đọc ngay ở khối vượt 50 MiB');
      expect(BackupCodec.maxBackupFileBytes, 50 * mib);
    });

    test('Drive báo trước cỡ tệp vượt giới hạn: không đọc khối nào', () async {
      var listened = false;
      final source = StreamController<List<int>>(onListen: () => listened = true);
      // Không ai nghe nên close() không xong: không chờ.
      addTearDown(() => unawaited(source.close()));
      await expectLater(
        readBackupStream(source.stream, declaredLength: 51 * 1024 * 1024),
        throwsA(isA<BackupCorruptedException>()),
      );
      expect(listened, isFalse);
    });

    test('tệp trong giới hạn: đọc đủ', () async {
      final bytes = await readBackupStream(
        Stream.fromIterable([
          [1, 2],
          [3],
        ]),
        maxBytes: 3,
      );
      expect(bytes, [1, 2, 3]);
    });

    test('khôi phục từ Drive khi tệp quá lớn: báo "sai mã hoặc tệp hỏng" như bộ giải mã, không lỗi lạ', () async {
      final app = testApp(pack: pack);
      addTearDown(app.dispose);
      final drive = FakeDriveBackupFiles()..errorOnDownload = const BackupCorruptedException('too_large');
      final driveService = DriveService(
        auth: FakeGoogleAuth(),
        backups: drive,
        pending: InMemoryDrivePendingDeleteStore(),
      );
      addTearDown(driveService.dispose);
      final repo = JournalBackupRepository(
        db: app.journalDb,
        files: FakeBackupFileService(),
        drive: driveService,
        lifecycle: app,
      );
      final r = await repo.restoreFromDrive('b1', 'secret-1234');
      expect((r as Ok<RestoreResult>).value, RestoreResult.wrongSecretOrCorrupted);
    });
  });
}
