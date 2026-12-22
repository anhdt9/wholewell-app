// Phản hồi khi ghi lần uống theo lịch (kiểm toán S24 22/12/2026).
// Mục 1: phản hồi vẫn hiện khi nút vừa bấm đã rời cây. Nút "Đã uống cả N" ở Lần uống hôm nay bỏ đi ngay khi không còn
// lần chờ, ở Chưa đánh dấu cả mục ngày (và dòng vừa ghi) bỏ đi khi đã ghi. Lưu chậm (đọc báo cáo sau khi ghi mất hơn một
// khung hình) thì trước đây mất bảng cảnh báo và Hoàn tác, dù chất mới vượt đã bị ghi là đã đọc.
// Mục 6: đọc sản phẩm lỗi lúc bấm "Đã uống" thì báo "Chưa lưu được", không ghi gì; trước đây màn im lặng.
import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/ui_state_keys.dart';
import 'package:wholewell/domain/ul_seen.dart';
import 'package:wholewell/ui/schedule/view_models/unmarked_doses_view_model.dart';
import 'package:wholewell/ui/schedule/widgets/unmarked_doses_screen.dart';

import '../../helpers/pump_app.dart';

/// Nhật ký bộ nhớ đọc hồ sơ chậm 80 ms sau lần ghi đầu: báo cáo sau khi ghi về muộn hơn lần dựng lại danh sách.
class _SlowReportJournal extends DriftJournalRepository {
  _SlowReportJournal() : super(memoryJournalDatabase());

  bool _wrote = false;

  @override
  Future<DoseResult> recordDose(DoseInput d) async {
    final r = await super.recordDose(d);
    _wrote = true;
    return r;
  }

  @override
  Future<Profile?> loadProfile() async {
    if (_wrote) await Future<void>.delayed(const Duration(milliseconds: 80));
    return super.loadProfile();
  }
}

/// Nhật ký bộ nhớ đọc lỗi các sản phẩm trong [failing] (đặt sau khi màn đã hiện đủ, như lỗi đúng lúc bấm).
class _ProductReadFailJournal extends DriftJournalRepository {
  _ProductReadFailJournal() : super(memoryJournalDatabase());

  Set<int> failing = {};
  int failedReads = 0;

  @override
  Future<ProductDetail> productDetail(int productId) async {
    if (failing.contains(productId)) {
      failedReads++;
      throw const JournalStorageException('io');
    }
    return super.productDetail(productId);
  }
}

Future<AppBootstrap> _readyState(JournalRepository journal) async {
  final state = testApp(repo: journal);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

/// Sản phẩm [name] có [zincMg] mg kẽm mỗi viên, 10 viên, lịch 08:00 từ [validFrom].
Future<int> _zincProduct(AppBootstrap state, String name, double zincMg, {required String validFrom}) async {
  final pid = await state.createProductWithIngredientsAndBox(
    name: name,
    countUnit: CountUnit.tablet,
    unitsPerServing: 1,
    ingredients: [
      IngredientDraft(
        nutrientId: 'zinc',
        form: 'unknown',
        amountPerServing: zincMg,
        unit: 'mg',
        labelAmount: zincMg,
        labelUnit: 'mg',
        origin: IngredientOrigin.manual,
        confirmed: true,
      ),
    ],
    initialBoxRemaining: 10,
  );
  await state.addSchedule(pid, 8 * 60, 1, validFrom: validFrom);
  return pid;
}

/// Bấm rồi cho danh sách dựng lại trước khi báo cáo sau khi ghi về (khung hình chen giữa ghi và kết quả).
Future<void> _tapWithFrameBeforeResult(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pumpAndSettle();
}

Future<Set<String>> _seenToday(AppBootstrap state) async =>
    seenUlIdsFor(await state.journal.getUiState(UiStateKeys.seenUlNutrients), dayKey(clock.now()));

UnmarkedDosesScreen _unmarkedScreen(AppBootstrap state) {
  final vm = UnmarkedDosesViewModel(
    schedules: state.scheduleRepository,
    supplements: state.supplementRepository,
    journalDay: state.journalDayRepository,
    doses: state.supplementDoseRepository,
    pack: state.pack,
  );
  addTearDown(vm.dispose);
  return UnmarkedDosesScreen(viewModel: vm);
}

void main() {
  testWidgets('Lần uống hôm nay: "Đã uống cả 2" làm vượt giới hạn, nút biến mất trước khi lưu xong: vẫn hiện bảng '
      'cảnh báo, Hoàn tác gỡ cả nhóm và trả kho', (tester) async {
    final at0810 = DateTime(2026, 12, 3, 8, 10);
    await withClock(Clock.fixed(at0810), () async {
      final state = await _readyState(_SlowReportJournal());
      addTearDown(state.dispose);
      final a = await _zincProduct(state, 'Kẽm A', 30, validFrom: '2026-11-01');
      final b = await _zincProduct(state, 'Kẽm B', 30, validFrom: '2026-11-01');
      await pumpApp(tester, state, testTodayDosesScreen(state, now: at0810));

      await _tapWithFrameBeforeResult(tester, find.text('Đã uống cả 2'));
      expect(find.text('Đã uống cả 2'), findsNothing, reason: 'nút nhóm đã rời cây khi không còn lần chờ');
      expect((await state.dayData()).doses, hasLength(2));
      expect(find.text('Vừa vượt giới hạn an toàn'), findsOneWidget);
      expect(await _seenToday(state), contains('zinc'), reason: 'bảng đã hiện thì kẽm là đã đọc');

      await tester.tap(find.text('Hoàn tác lần ghi'));
      await tester.pumpAndSettle();
      expect((await state.dayData()).doses, isEmpty);
      final products = {for (final p in await state.journal.listProducts()) p.product.id: p.validRemaining};
      expect(products, {a: 10, b: 10});
    });
  });

  testWidgets('Lần uống hôm nay: nhóm không vượt giới hạn, nút biến mất trước khi lưu xong: vẫn có thông báo nhỏ '
      '"Đã ghi 2 lần uống" kèm Hoàn tác', (tester) async {
    final at0810 = DateTime(2026, 12, 3, 8, 10);
    await withClock(Clock.fixed(at0810), () async {
      final state = await _readyState(_SlowReportJournal());
      addTearDown(state.dispose);
      await _zincProduct(state, 'Kẽm A', 5, validFrom: '2026-11-01');
      await _zincProduct(state, 'Kẽm B', 5, validFrom: '2026-11-01');
      await pumpApp(tester, state, testTodayDosesScreen(state, now: at0810));

      await _tapWithFrameBeforeResult(tester, find.text('Đã uống cả 2'));
      expect(find.text('Đã ghi 2 lần uống'), findsOneWidget);
      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect((await state.dayData()).doses, isEmpty);
    });
  });

  testWidgets('Chưa đánh dấu: "Đã uống cả 2" của hôm qua, mục ngày biến mất trước khi lưu xong: vẫn hiện bảng cảnh '
      'báo và Hoàn tác', (tester) async {
    await withClock(Clock.fixed(DateTime(2026, 12, 4, 10)), () async {
      final state = await _readyState(_SlowReportJournal());
      addTearDown(state.dispose);
      await _zincProduct(state, 'Kẽm A', 30, validFrom: '2026-12-03');
      await _zincProduct(state, 'Kẽm B', 30, validFrom: '2026-12-03');
      await pumpApp(tester, state, _unmarkedScreen(state));

      await _tapWithFrameBeforeResult(tester, find.text('Đã uống cả 2'));
      expect(await state.journal.dosesOn('2026-12-03'), hasLength(2));
      expect(find.text('Vừa vượt giới hạn an toàn'), findsOneWidget);

      await tester.tap(find.text('Hoàn tác lần ghi'));
      await tester.pumpAndSettle();
      expect(await state.journal.dosesOn('2026-12-03'), isEmpty);
    });
  });

  testWidgets(
    'Chưa đánh dấu: "Đã uống" một dòng, dòng biến mất trước khi lưu xong: vẫn có thông báo nhỏ kèm Hoàn tác',
    (tester) async {
      await withClock(Clock.fixed(DateTime(2026, 12, 4, 10)), () async {
        final state = await _readyState(_SlowReportJournal());
        addTearDown(state.dispose);
        await _zincProduct(state, 'Kẽm A', 5, validFrom: '2026-12-03');
        await pumpApp(tester, state, _unmarkedScreen(state));

        await _tapWithFrameBeforeResult(tester, find.text('Đã uống'));
        expect(await state.journal.dosesOn('2026-12-03'), hasLength(1));
        expect(find.text('Đã ghi lần uống 08:00 theo lịch'), findsOneWidget);
        await tester.tap(find.text('Hoàn tác'));
        await tester.pumpAndSettle();
        expect(await state.journal.dosesOn('2026-12-03'), isEmpty);
      });
    },
  );

  group('mục 6: đọc sản phẩm lỗi lúc bấm', () {
    final at0810 = DateTime(2026, 12, 3, 8, 10);

    testWidgets('"Đã uống": báo "Chưa lưu được", không ghi; hết lỗi thì bấm lại ghi được', (tester) async {
      await withClock(Clock.fixed(at0810), () async {
        final journal = _ProductReadFailJournal();
        final state = await _readyState(journal);
        addTearDown(state.dispose);
        final a = await _zincProduct(state, 'Kẽm A', 5, validFrom: '2026-11-01');
        await pumpApp(tester, state, testTodayDosesScreen(state, now: at0810));

        journal.failing = {a};
        await tester.tap(find.text('Đã uống'));
        await tester.pumpAndSettle();
        expect(journal.failedReads, 1);
        expect((await state.dayData()).doses, isEmpty);
        expect(find.text('Chưa lưu được. Thử lại'), findsOneWidget);

        journal.failing = {};
        await tester.tap(find.text('Đã uống'));
        await tester.pumpAndSettle();
        expect((await state.dayData()).doses, hasLength(1));
        expect(find.text('Đã ghi lần uống 08:00 theo lịch'), findsOneWidget);
      });
    });

    testWidgets('"Đã uống cả 2", sản phẩm thứ hai đọc lỗi: báo "Chưa lưu được", không ghi lần nào, kho giữ nguyên', (
      tester,
    ) async {
      await withClock(Clock.fixed(at0810), () async {
        final journal = _ProductReadFailJournal();
        final state = await _readyState(journal);
        addTearDown(state.dispose);
        final a = await _zincProduct(state, 'Kẽm A', 5, validFrom: '2026-11-01');
        final b = await _zincProduct(state, 'Kẽm B', 5, validFrom: '2026-11-01');
        await pumpApp(tester, state, testTodayDosesScreen(state, now: at0810));

        journal.failing = {b};
        await tester.tap(find.text('Đã uống cả 2'));
        await tester.pumpAndSettle();
        expect(journal.failedReads, 1, reason: 'đọc A xong mới tới B');
        expect((await state.dayData()).doses, isEmpty);
        expect(find.text('Chưa lưu được. Thử lại'), findsOneWidget);
        final stock = {for (final p in await state.journal.listProducts()) p.product.id: p.validRemaining};
        expect(stock, {a: 10, b: 10});
      });
    });

    test('sản phẩm vừa bị xóa: không ghi, không coi là lỗi (kết quả null, cả một lần lẫn cả nhóm)', () async {
      final state = testApp();
      final repo = state.supplementDoseRepository;
      const gone = Schedule(99, 999, 8 * 60, 1, '2026-11-01', null);
      final single = await repo.recordScheduledDose(schedule: gone, scheduleDay: '2026-12-03', at: at0810);
      expect((single as Ok<DoseLogOutcome?>).value, isNull);
      final group = await repo.recordScheduledDoses(
        items: const [(schedule: gone, day: '2026-12-03'), (schedule: gone, day: '2026-12-03')],
        at: at0810,
      );
      expect((group as Ok<DoseLogOutcome?>).value, isNull);
      expect(await state.journal.dosesOn('2026-12-03'), isEmpty);
    });
  });
}
