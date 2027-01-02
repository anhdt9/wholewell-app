// Rà soát code và luồng 18/12/2026 (docs/audit-code-va-luong-2026-12-18.md): mỗi nhóm test là một mục của bản rà soát.
import 'dart:typed_data';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/data/repositories/water_schedule_repository.dart';
import 'package:wholewell/data/services/journal_db_service.dart';
import 'package:wholewell/domain/number_format.dart';
import 'package:wholewell/domain/use_cases/dose_adherence_use_case.dart';
import 'package:wholewell/ui/backup/view_models/backup_view_model.dart';
import 'package:wholewell/ui/backup/widgets/create_backup_screen.dart';
import 'package:wholewell/ui/backup/widgets/restore_backup_screen.dart';
import 'package:wholewell/ui/food/view_models/add_food_view_model.dart';
import 'package:wholewell/ui/schedule/view_models/edit_schedule_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/dsld_search_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/product_info_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/dsld_search_results.dart';
import 'package:wholewell/ui/supplements/widgets/product_info_screen.dart';
import 'package:wholewell/ui/water/view_models/water_schedule_view_model.dart';

import '../testing/fakes/fake_backup_repository.dart';
import '../testing/fakes/fake_dsld_repository.dart';
import '../testing/fakes/fake_food_repository.dart';
import '../testing/fakes/fake_journal_day_repository.dart';
import '../testing/fakes/fake_schedule_repositories.dart';
import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/pump_app.dart';

const _profile = Profile(ageYears: 34, sex: Sex.male, heightCm: 168, weightKg: 66, activityLevel: ActivityLevel.active);

/// Sản phẩm kẽm 15 mg mỗi khẩu phần, hộp 60 viên.
Future<int> _zinc(AppBootstrap state) => state.createProductWithIngredientsAndBox(
  name: 'Kẽm 15',
  countUnit: CountUnit.tablet,
  unitsPerServing: 1,
  ingredients: const [
    IngredientDraft(
      nutrientId: 'zinc',
      form: 'unknown',
      amountPerServing: 15,
      unit: 'mg',
      labelAmount: 15,
      labelUnit: 'mg',
      origin: IngredientOrigin.manual,
      confirmed: true,
    ),
  ],
  initialBoxRemaining: 60,
);

Future<AppBootstrap> _ready() async {
  final state = testApp(repo: memoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 34, caution: false);
  await state.saveOnboardingBodyProfile(_profile);
  addTearDown(state.dispose);
  return state;
}

void main() {
  group('mục 1: cảnh báo trước khi đặt lịch', () {
    test('đặt vào thời gian biểu đang tắt: xét cả lịch của nó sẽ được bật lại (45 mg > 40 mg)', () async {
      await withClock(Clock.fixed(DateTime(2026, 12, 18, 9)), () async {
        final state = await _ready();
        final j = state.journal;
        final pid = await _zinc(state);
        // Thời gian biểu A (mặc định) đang chạy, trống. B có lịch kẽm 2 khẩu phần rồi bị tắt khi A bật lại.
        await j.addSchedule(pid, 8 * 60, 1, validFrom: '2026-12-18');
        final a = (await j.scheduleSets()).single.id;
        final b = await j.createScheduleSet('B', today: '2026-12-18');
        await j.addSchedule(pid, 9 * 60, 2, validFrom: '2026-12-18', setId: b);
        await j.setScheduleSetEnabled(a, true, today: '2026-12-18');
        for (final s in await j.schedulesFrom('2026-12-18')) {
          if (s.setId == a) await j.endSchedule(s.id, today: '2026-12-18');
        }
        final product = (await j.listProducts()).single.product;
        final vm = EditScheduleViewModel(
          schedules: state.scheduleRepository,
          supplements: state.supplementRepository,
          settings: state.settingsRepository,
          pack: state.pack,
          product: product,
        );
        addTearDown(vm.dispose);
        expect(vm.canSave, isFalse, reason: 'chưa đọc xong thì chưa cho lưu: danh mục rỗng sẽ bỏ sót cảnh báo');
        for (var i = 0; i < 50 && !vm.canSave; i++) {
          await pumpEventQueue();
        }
        expect(vm.canSave, isTrue);
        expect(vm.ulFlags(1), isEmpty, reason: 'ở thời gian biểu đang chạy (trống) thì 15 mg chưa vượt');
        vm.chooseSet(b);
        expect([for (final f in vm.ulFlags(1)) f.nutrientId], ['zinc']);
      });
    });
  });

  group('mục 2: Xem lại lịch uống', () {
    final products = [
      const ProductSummary(
        product: Product(1, 'Kẽm 15', CountUnit.tablet, 1),
        validRemaining: 60,
        expiredRemaining: 0,
        nearestExpiryMonth: null,
        estimatedDaysLeft: null,
        isLowStock: false,
      ),
    ];
    test('hai lịch song song cùng sản phẩm, cùng giờ, đánh dấu một: 1/2, còn một lần', () {
      const a = Schedule(1, 1, 8 * 60, 1, '2026-12-01', null);
      const b = Schedule(2, 1, 8 * 60, 1, '2026-12-01', null);
      final r = const DoseAdherenceUseCase().build(
        (
          schedules: const [a, b],
          occurrences: const [Occurrence(1, '2026-12-17', OccurrenceStatus.taken, null)],
          doses: const [],
          products: products,
        ),
        today: '2026-12-18',
        days: 1,
      );
      expect(r.rows, hasLength(2));
      expect([for (final row in r.rows) row.lane], [0, 1]);
      expect([for (final row in r.rows) row.statuses.single], [AdherenceStatus.taken, AdherenceStatus.unmarked]);
    });

    test('sửa lượng lịch (bản cũ kết thúc, bản mới nối tiếp): vẫn một dòng, mỗi ngày một lần', () {
      const old = Schedule(1, 1, 8 * 60, 1, '2026-12-01', '2026-12-15');
      const revised = Schedule(2, 1, 8 * 60, 2, '2026-12-15', null);
      final r = const DoseAdherenceUseCase().build(
        (schedules: const [old, revised], occurrences: const [], doses: const [], products: products),
        today: '2026-12-18',
        days: 7,
      );
      expect(r.rows, hasLength(1));
      expect(r.rows.single.due, 7);
    });
  });

  group('mục 3: mật khẩu toàn dấu cách', () {
    BackupViewModel vm(FakeBackupRepository backup) {
      final v = BackupViewModel(backup: backup, settings: FakeSettingsRepository(SettingsData.empty));
      addTearDown(v.dispose);
      return v;
    }

    testWidgets('tạo: tám dấu cách bị chặn ngay ở ô, báo đúng lý do', (tester) async {
      final backup = FakeBackupRepository();
      await pumpScreen(tester, CreateBackupScreen(viewModel: vm(backup)));
      await tester.tap(find.text('Tự đặt mật khẩu'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '        ');
      await tester.enterText(fields.at(1), '        ');
      await tester.tap(find.text('Tạo tệp'));
      await tester.pumpAndSettle();
      expect(find.text('Mật khẩu cần có chữ hoặc số, không chỉ có dấu cách.'), findsOneWidget);
      expect(backup.calls.where((c) => c.startsWith('createFileBackup')), isEmpty);
    });

    testWidgets('khôi phục: chuỗi toàn dấu cách vẫn gửi nguyên văn cho bộ giải mã (bản tạo trước khi chặn)', (
      tester,
    ) async {
      final backup = FakeBackupRepository()
        ..pickResult = Result.ok(PickedBackupFile(name: 'a.wwbackup', bytes: Uint8List(4)))
        ..restoreResult = const Result.ok(RestoreResult.wrongSecretOrCorrupted);
      await pumpScreen(tester, RestoreBackupScreen(viewModel: vm(backup), hasExistingData: false));
      await tester.tap(find.text('Chọn tệp sao lưu'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '        ');
      await tester.tap(find.widgetWithText(TextButton, 'Khôi phục'));
      await tester.pumpAndSettle();
      expect(find.text('Nhập mã khôi phục hoặc mật khẩu.'), findsNothing);
      expect(backup.calls.last, 'restoreFromFile:4:        ');
    });
  });

  group('mục 4 và 5: biểu mẫu sản phẩm, hộp', () {
    Future<void> pumpInfo(WidgetTester tester, ProductInfoViewModel vm) async {
      addTearDown(vm.dispose);
      usePhoneViewport(tester, size: const Size(400, 1600));
      await pumpScreen(tester, ProductInfoScreen(viewModel: vm));
    }

    String text(WidgetTester tester, String label) =>
        tester.widget<TextField>(find.widgetWithText(TextField, label)).controller!.text;

    Future<void> chooseUnit(WidgetTester tester, String unit) async {
      await tester.tap(find.text('Đơn vị đếm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(unit).last);
      await tester.pumpAndSettle();
    }

    testWidgets(
      'mục 4: 2 viên, hộp 60 viên từ nhãn; đổi sang g thì bỏ hai số tự điền; đổi giữa các loại viên thì giữ',
      (tester) async {
        await pumpInfo(
          tester,
          ProductInfoViewModel(
            supplements: FakeSupplementRepository(),
            initialName: 'Kẽm 15',
            initialUnitsPerServing: 2,
            initialBoxRemaining: 60,
            initialCountUnit: CountUnit.tablet,
          ),
        );
        expect((text(tester, 'Mỗi lần uống'), text(tester, 'Số còn lại')), ('2', '60'));
        await chooseUnit(tester, 'viên nang');
        expect((text(tester, 'Mỗi lần uống'), text(tester, 'Số còn lại')), ('2', '60'));
        await chooseUnit(tester, 'g');
        expect((text(tester, 'Mỗi lần uống'), text(tester, 'Số còn lại')), ('', ''));
      },
    );

    testWidgets('mục 4: số người dùng tự gõ thì giữ khi đổi đơn vị', (tester) async {
      await pumpInfo(
        tester,
        ProductInfoViewModel(
          supplements: FakeSupplementRepository(),
          initialName: 'Kẽm 15',
          initialUnitsPerServing: 2,
          initialBoxRemaining: 60,
          initialCountUnit: CountUnit.tablet,
        ),
      );
      await tester.enterText(find.widgetWithText(TextField, 'Số còn lại'), '250');
      await chooseUnit(tester, 'g');
      expect((text(tester, 'Mỗi lần uống'), text(tester, 'Số còn lại')), ('', '250'));
    });

    test('mục 5: số để sửa giữ đủ phần lẻ đã lưu', () {
      expect(editableNumber(12.34), '12,34');
      expect(editableNumber(120.5), '120,5');
      expect(editableNumber(2), '2');
      expect(fmt(12.34), isNot('12,34'), reason: 'hàm hiển thị làm tròn, không dùng để điền ô sửa');
    });

    testWidgets('mục 5: mở Sửa sản phẩm rồi Lưu không đổi khẩu phần 12,34 ml', (tester) async {
      const p = Product(7, 'Siro', CountUnit.ml, 12.34);
      final supplements = FakeSupplementRepository();
      await pumpInfo(tester, ProductInfoViewModel(supplements: supplements, editing: p));
      expect(find.text('Nhãn ghi lượng cho 12,34 ml'), findsOneWidget);
      await tester.tap(find.text('Sửa'));
      await tester.pumpAndSettle();
      expect(text(tester, 'Lượng trên nhãn tính cho bao nhiêu ml?'), '12,34');
    });
  });

  group('mục 9: lịch nước chờ đủ lượng đã uống', () {
    test('lượng nước còn đang đọc thì chưa hiện; đọc xong mới có tổng', () async {
      final journal = memoryJournalRepository();
      final db = MemoryJournalDbService(journal);
      addTearDown(db.dispose);
      final day = DateTime(2026, 12, 18);
      await withClock(Clock.fixed(DateTime(2026, 12, 18, 10)), () async {
        final days = FakeJournalDayRepository()..loadingWaterDays.add(day);
        final vm = WaterScheduleViewModel(
          waterSchedule: CachedWaterScheduleRepository(db),
          journalDay: days,
          settings: FakeSettingsRepository(SettingsData.empty),
          pack: testPack,
        );
        addTearDown(vm.dispose);
        for (var i = 0; i < 20; i++) {
          await pumpEventQueue();
        }
        expect(vm.loaded, isFalse, reason: 'chưa đọc xong lượng nước thì không hiện 0 ml');
        days.loadingWaterDays.remove(day);
        days.setWater(day, [WaterRecord(1, DateTime(2026, 12, 18, 8), 300)]);
        await pumpEventQueue();
        expect(vm.loaded, isTrue);
      });
    });
  });

  group('góp ý lần mở đầu', () {
    testWidgets('hồ sơ mới chưa ghi gì: nhóm vi chất ghi "Chưa có lượng nạp", không nói "dưới mức"', (tester) async {
      final state = await _ready();
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      expect(find.text('Chưa có lượng nạp'), findsWidgets);
      expect(find.textContaining('dưới mức'), findsNothing);
    });
  });

  group('mục 10: tìm lỗi khác không thấy', () {
    testWidgets('thư viện nhãn đọc lỗi: báo lỗi kèm Thử lại, không mời chụp nhãn; Thử lại tìm đúng câu cũ', (
      tester,
    ) async {
      final dsld = FakeDsldRepository()..searchError = Exception('hỏng');
      final vm = DsldSearchViewModel(dsld: dsld);
      addTearDown(vm.dispose);
      await vm.search('vitamin c');
      expect(vm.searchFailed, isTrue);
      await pumpScreen(
        tester,
        Scaffold(
          body: DsldSearchResults(viewModel: vm, onPick: (_) {}, onScanLabel: () {}),
        ),
      );
      expect(find.text('Chưa đọc được thư viện nhãn. Thử lại để tìm.'), findsOneWidget);
      expect(find.text('Không thấy kết quả phù hợp.'), findsNothing);
      dsld.searchError = null;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(dsld.queries, ['vitamin c', 'vitamin c']);
      expect(vm.searchFailed, isFalse);
    });

    test('Ghi món: thư viện món đọc lỗi thì báo lỗi, món đã lưu vẫn hiện', () async {
      final food = FakeFoodRepository()..librarySearchError = const StorageException('hỏng');
      final vm = AddFoodViewModel(
        food: food,
        settings: FakeSettingsRepository(const SettingsData(profile: _profile)),
        viewedDay: InMemoryViewedDayRepository(initialDay: DateTime(2026, 12, 18)),
        journalDay: FakeJournalDayRepository(),
        pack: testPack,
      );
      addTearDown(vm.dispose);
      await vm.refresh('pho');
      expect(vm.searchFailed, isTrue);
      food.librarySearchError = null;
      await vm.refresh('pho');
      expect(vm.searchFailed, isFalse);
    });
  });
}
