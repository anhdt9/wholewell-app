// Đặc tả audit-logic-2026-12: mục 3 (dòng chất trùng trong nhãn DSLD) và mục 4 (giới hạn kích thước bản sao lưu).
import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/backup_repository.dart';
import 'package:wholewell/domain/dose_lines.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/supplement_ingredient_helper.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/services/drive_service.dart';
import 'package:wholewell/ui/backup/view_models/backup_view_model.dart';
import 'package:wholewell/ui/backup/widgets/create_backup_screen.dart';
import 'package:wholewell/ui/supplements/view_models/confirm_ingredients_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/confirm_ingredients_screen.dart';

import '../testing/fakes/fake_backup_repository.dart';
import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/pump_app.dart';

const _adult = 'Adults and children 4 or more years of age';

DsldFact _fact(String ing, String amount, String unit, {String cat = 'mineral'}) =>
    DsldFact(ingredient: ing, category: cat, amount: amount, unit: unit, dvPercent: '', dvGroup: _adult);

/// Cùng cấu trúc sản phẩm DSLD 2955: một nhóm đối tượng, 2 viên một khẩu phần, hai dòng canxi và hai dòng vitamin D.
DsldProductDetail _like2955() => DsldProductDetail(
  dsldId: 2955,
  barcode: '',
  productName: 'Thử 2955',
  brandName: '',
  servingSize: '2 Capsule(s)',
  supplementForm: 'Capsule',
  netContents: '',
  suggestedUse: '',
  otherIngredients: '',
  facts: [
    _fact('Calcium', '400', 'mg'),
    _fact('Calcium', '1200', 'mg'),
    _fact('Vitamin D', '133', 'IU', cat: 'vitamin'),
    _fact('Vitamin D', '400', 'IU', cat: 'vitamin'),
    _fact('Magnesium', '100', 'mg'),
  ],
);

ConfirmIngredientsViewModel _confirm(List<EditableIngredient> lines) {
  final vm = ConfirmIngredientsViewModel(
    settings: testApp().settingsRepository,
    pack: testPack,
    initialLines: lines,
    fromDsld: true,
  );
  addTearDown(vm.dispose);
  return vm;
}

/// Lưu các dòng như bấm Xác nhận rồi ghi 1 khẩu phần: dòng chất của lần uống.
Future<List<IntakeLine>> _oneServing(List<EditableIngredient> lines) async {
  final journal = InMemoryJournalRepository();
  final pid = await journal.addProduct('Thử', CountUnit.capsule, 2);
  await journal.saveProductIngredients(pid, [
    for (final l in lines)
      SupplementIngredientHelper.toDraft(
        testPack,
        nutrientId: l.nutrientId,
        freeName: l.freeName,
        form: l.form,
        labelAmount: l.labelAmount,
        labelUnit: l.labelUnit!,
        isCompound: l.isCompound,
        origin: l.origin,
        confirmed: true,
        folicAcidUg: l.folicAcidUg,
      ),
  ]);
  return doseLinesFromIngredients(testPack, (await journal.productDetail(pid)).ingredients, 1);
}

double _sum(List<IntakeLine> lines, String id, {bool ul = false}) =>
    lines.fold(0.0, (s, l) => s + ((ul ? (l.ulAmounts ?? l.amounts) : l.amounts)[id] ?? 0));

int _indexOf(ConfirmIngredientsViewModel vm, String id, double amount) =>
    vm.lines.indexWhere((l) => l.nutrientId == id && l.labelAmount == amount);

void main() {
  group('Mục 3: dòng chất trùng', () {
    test(
      'Xác nhận tất cả để lại 4 dòng trùng; xóa dòng thừa thì dòng còn lại chọn được; ghi 1 khẩu phần đúng 400 mg',
      () async {
        final vm = _confirm(DsldIngredientMapper.mapProduct(_like2955(), testPack).ingredients);
        vm.setAllConfirmed(true);
        final flagged = [
          for (final l in vm.lines)
            if (vm.reviewReason(l) == IngredientReviewReason.duplicateNutrient) (l.nutrientId, l.labelAmount),
        ];
        expect(flagged, unorderedEquals([('calcium', 400.0), ('calcium', 1200.0), ('vitD', 133.0), ('vitD', 400.0)]));
        expect(vm.lines.where((l) => l.confirmed).map((l) => l.nutrientId), ['magnesium']);
        expect(vm.allConfirmed, isFalse);

        vm.removeLine(_indexOf(vm, 'calcium', 1200));
        vm.removeLine(_indexOf(vm, 'vitD', 133));
        expect(vm.reviewCount, 0);
        vm.setAllConfirmed(true);
        expect(vm.allConfirmed, isTrue);

        final lines = await _oneServing(vm.lines);
        expect(_sum(lines, 'calcium'), 400);
        expect(_sum(lines, 'calcium', ul: true), 400);
      },
    );

    test('sửa và xác nhận riêng từng dòng thì lưu được cả hai, lượng là tổng như hiện nay', () async {
      final vm = _confirm(DsldIngredientMapper.mapProduct(_like2955(), testPack).ingredients);
      for (final (id, amount) in [('calcium', 400.0), ('calcium', 1200.0), ('vitD', 133.0), ('vitD', 400.0)]) {
        final i = _indexOf(vm, id, amount);
        final l = vm.lines[i];
        vm.saveLine(
          i,
          EditableIngredient(
            nutrientId: l.nutrientId,
            form: l.form,
            labelAmount: l.labelAmount,
            labelUnit: l.labelUnit,
            origin: l.origin,
            confirmed: true,
            duplicateReviewed: true,
          ),
        );
      }
      vm.setAllConfirmed(true);
      expect(vm.allConfirmed, isTrue);
      expect(_sum(await _oneServing(vm.lines), 'calcium'), 1600);
    });

    test('khác dạng chất (vitamin A có sẵn và beta-caroten) không bị đánh dấu', () {
      final vm = _confirm([
        EditableIngredient(nutrientId: 'vitA', form: NutrientForm.retinol, labelAmount: 300, labelUnit: LabelUnit.ug),
        EditableIngredient(
          nutrientId: 'vitA',
          form: NutrientForm.betaCarotene,
          labelAmount: 600,
          labelUnit: LabelUnit.ugRae,
        ),
      ]);
      expect([for (final l in vm.lines) vm.reviewReason(l)], [null, null]);
    });

    testWidgets('màn: dòng trùng hiện lý do, ô chọn khóa', (tester) async {
      final vm = _confirm(DsldIngredientMapper.mapProduct(_like2955(), testPack).ingredients);
      await pumpScreen(tester, ConfirmIngredientsScreen(viewModel: vm, onConfirmed: (_, _) async {}));
      expect(
        find.text('Nhãn có hai dòng cùng chất này. So với nhãn: xóa dòng thừa, hoặc bấm Sửa để xác nhận từng dòng.'),
        findsWidgets,
      );
    });
  });

  group('Mục 4: bản sao lưu quá lớn', () {
    test('vượt giới hạn: không mở chỗ lưu, không tải lên Drive, không ghi mốc sao lưu', () async {
      final dir = Directory.systemTemp.createTempSync('ww_backup_limit_');
      final keys = FakeSecureKeyStore();
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      DbOpener opener() =>
          DbOpener(files: DbFiles(dir), keys: keys, executorFactory: sameIsolateExecutor, retryDelay: Duration.zero);
      final created = await opener().createNew(
        const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 30, caution: false),
      );
      final seed = (created as Opened).repository;
      await seed.saveOnboardingStep(OnboardingStep.done);
      await seed.addWater(DateTime(2026, 11, 24, 9), 250);
      await seed.close();
      final files = FakeBackupFileService();
      final app = testAppWithOpener(opener(), backupFiles: files);
      await app.start();
      addTearDown(() async {
        await app.journalDb.journal?.close();
        app.dispose();
      });
      final journal = app.journalDb.journal!;
      final drive = FakeDriveBackupFiles();
      final driveService = DriveService(
        auth: FakeGoogleAuth(),
        backups: drive,
        pending: InMemoryDrivePendingDeleteStore(),
      );
      addTearDown(driveService.dispose);
      await driveService.signIn();
      final repo = JournalBackupRepository(
        db: app.journalDb,
        files: files,
        drive: driveService,
        lifecycle: app,
        memoryKiB: 256,
        iterations: 1,
        maxBackupFileBytes: 64,
      );

      final file = await repo.createFileBackup('secret-1234');
      expect((file as Err<String?>).error, isA<BackupSizeLimitExceeded>());
      expect(files.savedFiles, isEmpty);
      final driveRes = await repo.createDriveBackup('secret-1234');
      expect(driveRes, isA<Err<void>>());
      expect((driveRes as Err<void>).error, isA<BackupSizeLimitExceeded>());
      expect(await drive.listBackups(), isEmpty);
      expect(await journal.getUiState(UiStateKeys.lastFileBackupAt), isNull);
      expect(await journal.getUiState(UiStateKeys.lastDriveBackupAt), isNull);

      // Trong giới hạn thì tạo được như cũ.
      final ok = JournalBackupRepository(
        db: app.journalDb,
        files: files,
        drive: app.drive,
        lifecycle: app,
        memoryKiB: 256,
        iterations: 1,
      );
      expect(await ok.createFileBackup('secret-1234'), isA<Ok<String?>>());
      expect(files.savedFiles, hasLength(1));
    });

    testWidgets('màn Tạo tệp sao lưu: quá lớn thì hiện hộp thoại "Chưa lưu được" có nút Đóng', (tester) async {
      final backup = FakeBackupRepository()..createFileResult = const Result.error(BackupSizeLimitExceeded());
      final vm = BackupViewModel(backup: backup, settings: FakeSettingsRepository(SettingsData.empty));
      addTearDown(vm.dispose);
      await pumpScreen(tester, CreateBackupScreen(viewModel: vm), settle: false);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tôi đã lưu mã này ở nơi an toàn.'));
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, 'Tạo tệp'));
      await tester.pumpAndSettle();
      const msg = 'Nhật ký quá lớn để sao lưu vào một tệp. Dữ liệu trên máy vẫn nguyên.';
      expect(find.text(msg), findsOneWidget);
      await tester.pump(const Duration(seconds: 30));
      expect(find.descendant(of: find.byType(AlertDialog), matching: find.text(msg)), findsOneWidget);
      expect(find.text('Chưa lưu được'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Đóng'));
      await tester.pumpAndSettle();
      expect(find.text(msg), findsNothing);
    });
  });
}
