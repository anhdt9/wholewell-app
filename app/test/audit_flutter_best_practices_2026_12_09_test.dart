// Rà soát Flutter best practices, bản cập nhật 09/12/2026 (mục 9, docs/audit-flutter-best-practices-2026-12-08.md):
// mỗi ca thất bại trên mã trước khi sửa.
import 'dart:async';
import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/journal_day_repository.dart';
import 'package:wholewell/data/repositories/schedule_repository.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/data/services/drive_service.dart';
import 'package:wholewell/data/services/journal_db_service.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/core/expired_box_dialog.dart';
import 'package:wholewell/ui/core/listenable_memo.dart';
import 'package:wholewell/ui/food/view_models/edit_food_view_model.dart';
import 'package:wholewell/ui/food/widgets/edit_food_screen.dart';
import 'package:wholewell/ui/log/view_models/workout_log_view_model.dart';
import 'package:wholewell/ui/log/widgets/workout_log_screen.dart';
import 'package:wholewell/ui/schedule/view_models/edit_schedule_view_model.dart';

import '../testing/fakes/fake_food_repository.dart';
import '../testing/fakes/fake_journal_day_repository.dart';
import '../testing/fakes/fake_schedule_repositories.dart';
import '../testing/fakes/fake_activity_repository.dart';
import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/pump_app.dart';

const _today = '2026-12-09';

/// Nhật ký drift thật (giao dịch rollback thật, khóa ngoại bật); đóng khi test xong.
Future<DriftJournalRepository> _drift() async {
  final dir = Directory.systemTemp.createTempSync('ww_audit_0912_');
  addTearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  final r = await DbOpener(
    files: DbFiles(dir),
    keys: FakeSecureKeyStore(),
    executorFactory: sameIsolateExecutor,
    retryDelay: Duration.zero,
  ).createNew(const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 30, caution: false));
  final repo = (r as Opened).repository;
  addTearDown(repo.close);
  return repo;
}

/// Chờ tới khi [done] (cache đọc CSDL xong), tối đa 2 giây.
Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 200 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(done(), isTrue, reason: 'chưa đọc xong');
}

/// Cờ chờ xóa Drive đọc chậm: [gate] mở thì trả "còn cờ".
class _GatedPendingStore extends InMemoryDrivePendingDeleteStore {
  final gate = Completer<void>();

  @override
  Future<bool> hasPendingDelete() async {
    await gate.future;
    return true;
  }
}

/// Xóa mục nhật ký chờ [gate], rồi báo lỗi (màn không đóng, test không phải dựng route trước).
class _GatedDeleteJournal extends FakeJournalDayRepository {
  final gate = Completer<void>();

  @override
  Future<Result<UndoableDelete?>> deleteEntry(JournalEntryRef ref) async {
    await gate.future;
    return const Result.error(StorageException('lỗi giả'));
  }
}

const _profile = Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55);

void main() {
  group('9.1: Listenable.merge gộp theo nguồn', () {
    test('cùng nguồn trả lại đúng bản gộp; đổi ViewModel thì gộp lại và nghe nguồn mới', () {
      final a = ValueNotifier(0);
      final b = ValueNotifier(0);
      final c = ValueNotifier(0);
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      addTearDown(c.dispose);
      final memo = ListenableMemo();
      final first = memo([a, b]);
      expect(identical(memo([a, b]), first), isTrue);
      final second = memo([c, b]);
      expect(identical(second, first), isFalse);
      var heard = 0;
      void listener() => heard++;
      second.addListener(listener);
      addTearDown(() => second.removeListener(listener));
      c.value++;
      b.value++;
      expect(heard, 2);
    });
  });

  test('9.1: DriveService đang đọc trạng thái thì bị hủy: xong sau đó không báo người nghe', () async {
    final pending = _GatedPendingStore();
    final drive = DriveService(auth: FakeGoogleAuth(), backups: FakeDriveBackupFiles(), pending: pending);
    final check = drive.checkState();
    drive.dispose();
    pending.gate.complete();
    // Trước khi sửa: báo người nghe sau khi hủy, bản debug ném "used after being disposed".
    await expectLater(check, completes);
  });

  testWidgets('9.1: Sửa món đang xóa: ✕ tắt, không đóng màn giữa chừng', (tester) async {
    final at = DateTime(2026, 12, 9, 12);
    final journal = _GatedDeleteJournal();
    final vm = EditFoodViewModel(
      food: FakeFoodRepository(),
      settings: FakeSettingsRepository(),
      journalDay: journal,
      entry: FoodEntry(
        id: 3,
        at: at,
        day: dayKey(at),
        meal: Meal.lunch,
        name: 'Cơm',
        foodRef: 'fdc:1',
        portionUnit: 'Bát',
        portionQty: 1,
        labelBasisQty: null,
        labelBasisUnit: null,
        addedSugarKnown: true,
        packVersion: 'test',
        lines: const [],
      ),
    );
    addTearDown(vm.dispose);
    await pumpScreen(tester, EditFoodScreen(viewModel: vm));
    await tester.ensureVisible(find.text('Xóa khỏi nhật ký'));
    await tester.tap(find.text('Xóa khỏi nhật ký'));
    await tester.pump();
    expect(vm.delete.running, isTrue);
    final close = tester.widget<IconButton>(
      find.descendant(of: find.byType(AppBar), matching: find.byType(IconButton)).first,
    );
    expect(close.onPressed, isNull);
    journal.gate.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('9.1: ô tìm buổi tập: bàn phím ẩn thì kết quả chừa thanh điều hướng 3 nút', (tester) async {
    tester.view.padding = const FakeViewPadding(bottom: 144);
    tester.view.viewPadding = const FakeViewPadding(bottom: 144);
    addTearDown(tester.view.reset);
    final vm = WorkoutLogViewModel(
      journalDay: FakeJournalDayRepository(),
      activities: FakeActivityRepository(),
      viewedDay: InMemoryViewedDayRepository(initialDay: DateTime(2026, 12, 9, 9)),
      settings: FakeSettingsRepository(const SettingsData(profile: _profile)),
      pack: testPack,
    );
    addTearDown(vm.dispose);
    await pumpScreen(tester, WorkoutLogScreen(viewModel: vm));
    await tester.tap(find.byType(SearchViewBar));
    await tester.pumpAndSettle();
    final bar = 144 / tester.view.devicePixelRatio;
    expect([
      for (final l in tester.widgetList<ListView>(find.byType(ListView))) l.padding,
    ], contains(EdgeInsets.only(bottom: bar)));
  });

  testWidgets('9.1: hộp "chỉ còn hộp hết hạn" dùng chung: cuộn được khi chữ lớn, trả lựa chọn', (tester) async {
    final picked = <ExpiredBoxChoice?>[];
    await pumpScreen(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) =>
              TextButton(onPressed: () async => picked.add(await askExpiredBox(context)), child: const Text('mở')),
        ),
      ),
    );
    await tester.tap(find.text('mở'));
    await tester.pumpAndSettle();
    expect(tester.widget<AlertDialog>(find.byType(AlertDialog)).scrollable, isTrue);
    await tester.tap(find.text('Trừ'));
    await tester.pumpAndSettle();
    expect(picked, [ExpiredBoxChoice.deduct]);
  });

  // Bản cập nhật sau PR #183: hộp ngắt Google Drive (có ô tích) và hộp cảnh báo đơn vị của Nhập theo nhãn dùng hộp
  // xác nhận chung thay vì tự dựng `AlertDialog`.
  testWidgets('9.1: hộp xác nhận chung nhận thân là widget: ô tích giữ trạng thái tới khi xác nhận, trả lựa chọn', (
    tester,
  ) async {
    final results = <(bool, bool)>[];
    await pumpScreen(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              var ticked = false;
              final ok = await showConfirmDialog(
                context,
                title: 'Tiêu đề',
                content: StatefulBuilder(
                  builder: (ctx, setDialogState) => CheckboxListTile(
                    value: ticked,
                    onChanged: (v) => setDialogState(() => ticked = v ?? false),
                    title: const Text('Ô tích'),
                  ),
                ),
                cancelLabel: 'Kiểm tra lại',
                confirmLabel: 'Vẫn lưu',
              );
              results.add((ok, ticked));
            },
            child: const Text('mở'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('mở'));
    await tester.pumpAndSettle();
    expect(tester.widget<AlertDialog>(find.byType(AlertDialog)).scrollable, isTrue);
    await tester.tap(find.text('Ô tích'));
    await tester.pump();
    expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isTrue);
    await tester.tap(find.text('Vẫn lưu'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);

    await tester.tap(find.text('mở'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kiểm tra lại'));
    await tester.pumpAndSettle();
    expect(results, [(true, true), (false, false)]);
  });

  group('9.1: lưu lịch kèm đổi thời gian biểu là một giao dịch', () {
    // Sản phẩm không có trong CSDL: dòng lịch vi phạm khóa ngoại nên lần lưu lỗi ở bước cuối.
    const missing = Product(999, 'Kẽm', CountUnit.tablet, 1);

    Future<(DriftJournalRepository, EditScheduleViewModel, int)> setUp() async {
      final j = await _drift();
      final morning = await j.createScheduleSet('Sáng', today: _today);
      final evening = await j.createScheduleSet('Tối', today: _today);
      await j.setScheduleSetEnabled(morning, true, today: _today);
      final schedules = CachedScheduleRepository(MemoryJournalDbService(j));
      addTearDown(schedules.dispose);
      final vm = EditScheduleViewModel(
        schedules: schedules,
        supplements: FakeSupplementRepository(),
        settings: FakeSettingsRepository(),
        pack: testPack,
        product: missing,
      );
      addTearDown(vm.dispose);
      // CSDL mới đã có thời gian biểu mặc định (đang tắt sau khi bật "Sáng").
      await _until(() => vm.choiceSets.length == 3);
      return (j, vm, evening);
    }

    Future<Map<String, bool>> sets(JournalRepository j) async => {
      for (final s in await j.scheduleSets()) s.name: s.enabled,
    };

    test('chọn thời gian biểu đang tắt, lưu lỗi: thời gian biểu đang chạy vẫn chạy', () async {
      await withClock(Clock.fixed(DateTime(2026, 12, 9, 9)), () async {
        final (j, vm, evening) = await setUp();
        vm.chooseSet(evening);
        await vm.save.execute(1);
        expect(vm.save.result, isA<Err<void>>());
        expect(await sets(j), {'Thời gian biểu của tôi': false, 'Sáng': true, 'Tối': false});
      });
    });

    test('"Thời gian biểu mới", lưu lỗi: không tạo thời gian biểu, cái đang chạy vẫn chạy', () async {
      await withClock(Clock.fixed(DateTime(2026, 12, 9, 9)), () async {
        final (j, vm, _) = await setUp();
        vm.chooseSet(null);
        await vm.save.execute(1);
        expect(vm.save.result, isA<Err<void>>());
        expect(await sets(j), {'Thời gian biểu của tôi': false, 'Sáng': true, 'Tối': false});
      });
    });
  });

  testWidgets('9.2: thẻ lần uống tới: máy ngủ rồi app trở lại thì bộ hẹn giờ tính lại theo giờ thật', (tester) async {
    var now = DateTime(2026, 12, 9, 7, 30);
    await withClock(Clock(() => now), () async {
      final state = testApp(repo: InMemoryJournalRepository());
      addTearDown(state.dispose);
      await state.start();
      await state.completeFirstConsent(ageYears: 30, caution: false);
      await state.saveOnboardingBodyProfile(_profile);
      final pid = await state.createProductWithIngredientsAndBox(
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
        initialBoxRemaining: 30,
      );
      await state.addSchedule(pid, 8 * 60, 1, validFrom: '2026-12-01');
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      // 07:30: chưa tới giờ uống 08:00, thẻ mời "Uống sớm?".
      expect(find.widgetWithText(OutlinedButton, 'Uống sớm?'), findsOneWidget);

      // Máy ngủ: giờ thật đã 07:55 nhưng bộ hẹn giờ chưa đếm thêm. App trở lại thì hẹn lại, còn 5 phút.
      now = DateTime(2026, 12, 9, 7, 55);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.widgetWithText(OutlinedButton, 'Uống sớm?'), findsOneWidget);

      now = DateTime(2026, 12, 9, 8);
      await tester.pump(const Duration(minutes: 5));
      await tester.pump();
      expect(find.widgetWithText(FilledButton, 'Đã uống'), findsOneWidget);
    });
  });
}
