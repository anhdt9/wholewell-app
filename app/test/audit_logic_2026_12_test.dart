// Rà soát logic và chất lượng mã 03/12/2026 (docs/audit-logic-quality-2026-12-03.md): mục 1, 2, 5, 6, 7 của luồng ghi
// bổ sung. Các ca cần tính nguyên tử chạy trên CSDL mã hóa thật (Drift), không dùng bản bộ nhớ (mục 6).
import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/day_journal_data.dart';
import 'package:wholewell/config/app_locale.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/domain/dose_lines.dart';
import 'package:wholewell/domain/models/food_log_feedback.dart';
import 'package:wholewell/domain/number_format.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/domain/supplement_ingredient_helper.dart';
import 'package:wholewell/ui/supplements/view_models/supplement_dose_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/supplement_dose_screen.dart';

import '../testing/fakes/fake_journal_day_repository.dart';
import '../testing/fakes/fake_settings_repository.dart';
import '../testing/fakes/fake_schedule_repositories.dart';
import 'helpers/pump_app.dart';

const _day = '2026-11-24';
DateTime _at(int h, [int m = 0]) => DateTime(2026, 11, 24, h, m);

Future<DriftJournalRepository> _drift() async {
  final dir = Directory.systemTemp.createTempSync('ww_audit_logic_');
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

const _profile = Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55);

/// Sản phẩm vitamin D [ug] µg mỗi viên, kèm các hộp (còn, tháng hết hạn).
Future<int> _product(JournalRepository j, String name, double ug, List<(double, String?)> boxes) async {
  final pid = await j.addProduct(name, CountUnit.softgel, 1);
  await j.saveProductIngredients(pid, [
    IngredientDraft(
      nutrientId: 'vitD',
      amountPerServing: ug,
      unit: 'ug',
      labelAmount: ug,
      labelUnit: 'ug',
      confirmed: true,
    ),
  ]);
  for (final (remaining, expiry) in boxes) {
    await j.addBox(pid, remaining, expiryMonth: expiry);
  }
  return pid;
}

Future<Map<int, double>> _stock(JournalRepository j, int pid) async => {
  for (final b in (await j.productDetail(pid)).boxes) b.id: b.remaining,
};

SupplementDoseViewModel _vm(AppBootstrap app, DoseEntry existing) {
  final vm = SupplementDoseViewModel(
    supplements: app.supplementRepository,
    doses: app.supplementDoseRepository,
    journalDay: app.journalDayRepository,
    viewedDay: app.viewedDay,
    schedules: app.scheduleRepository,
    settings: app.settingsRepository,
    pack: app.pack,
    existing: existing,
  );
  addTearDown(vm.dispose);
  return vm;
}

Future<void> _untilLoaded(SupplementDoseViewModel vm) async {
  for (var i = 0; i < 200 && !vm.loaded; i++) {
    await pumpEventQueue();
  }
  expect(vm.loaded, isTrue);
}

Future<DoseLogOutcome> _save(SupplementDoseViewModel vm, DoseEntry existing, {String? name}) async {
  await vm.save.execute((amountText: vm.amountText, name: name ?? existing.name ?? '', expired: ExpiredBoxChoice.ask));
  final r = vm.save.result!;
  vm.save.clearResult();
  // Cache đọc lại sau lần ghi xong hẳn trước khi test đóng CSDL.
  await pumpEventQueue(times: 100);
  return (r as Ok<DoseLogOutcome>).value;
}

/// Nhật ký bộ nhớ gây lỗi theo yêu cầu: trước khi ghi, hoặc khi đọc lại sau khi đã ghi.
class _FlakyJournal extends DriftJournalRepository {
  _FlakyJournal() : super(memoryJournalDatabase());

  bool failWrite = false;
  bool failReadAfterWrite = false;
  bool _wrote = false;

  @override
  Future<DoseResult> recordDose(DoseInput d) async {
    if (failWrite) throw const JournalStorageException('io');
    final r = await super.recordDose(d);
    _wrote = true;
    return r;
  }

  @override
  Future<Profile?> loadProfile() async {
    if (failReadAfterWrite && _wrote) throw const JournalStorageException('io');
    return super.loadProfile();
  }
}

/// Đặt [screen] trên một route riêng để biết màn có tự đóng không.
class _Host extends StatefulWidget {
  const _Host(this.screen);
  final Widget screen;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => widget.screen)),
    );
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: Text('Màn trước'));
}

Widget _app(Widget home) => MaterialApp(
  locale: appLocale,
  supportedLocales: appSupportedLocales,
  localizationsDelegates: appLocalizationsDelegates,
  theme: buildWholeWellTheme(Brightness.light),
  home: home,
);

const _zinc = Product(4, 'Kẽm 15', CountUnit.tablet, 1);
const _zincLine = ProductIngredient(
  id: 1,
  productId: 4,
  nutrientId: 'zinc',
  freeName: null,
  form: 'unknown',
  amountPerServing: 15,
  unit: 'mg',
  labelAmount: 15,
  labelUnit: 'mg',
  isCompound: false,
  origin: IngredientOrigin.manual,
  confirmed: true,
);

/// Màn Ghi bổ sung với sản phẩm Kẽm đã chọn, repository giả.
({SupplementDoseViewModel vm, FakeSupplementDoseRepository doses}) _fakeVm() {
  final supplements = FakeSupplementRepository((
    products: const [
      ProductSummary(
        product: _zinc,
        validRemaining: 30,
        expiredRemaining: 0,
        nearestExpiryMonth: null,
        estimatedDaysLeft: null,
        isLowStock: false,
      ),
    ],
    ingredients: const {
      4: [_zincLine],
    },
  ))..setDetail(const ProductDetail(product: _zinc, ingredients: [_zincLine], boxes: []));
  final doses = FakeSupplementDoseRepository();
  final vm = SupplementDoseViewModel(
    supplements: supplements,
    doses: doses,
    journalDay: FakeJournalDayRepository(),
    viewedDay: InMemoryViewedDayRepository(initialDay: DateTime(2026, 11, 28)),
    schedules: FakeScheduleRepository(),
    settings: FakeSettingsRepository(),
    pack: testPack,
    initialProductId: 4,
  );
  addTearDown(vm.dispose);
  return (vm: vm, doses: doses);
}

void main() {
  group('Mục 1: sửa lần uống giữ lượng đã lưu', () {
    test(
      'ghi một lần 100,4 µg vitamin D (vượt giới hạn): đổi giờ, đổi tên giữ dòng chất và cờ; đổi lượng thì theo ô',
      () async {
        final j = await _drift();
        await j.saveProfile(_profile);
        final app = testApp(repo: j);
        final line = SupplementIngredientHelper.toOneOffIntakeLine(
          testPack,
          nutrientId: 'vitD',
          form: NutrientForm.unknown,
          amount: 100.4,
          unit: LabelUnit.ug,
        )!;
        await j.recordDose(
          DoseInput(
            at: _at(8),
            name: 'D',
            kind: DoseKind.oneOff,
            servings: 1,
            packVersion: testPack.version,
            lines: [line],
          ),
        );
        Future<DoseEntry> dose() async => (await j.dosesOn(_day)).single;
        Future<bool> vitDOver() async =>
            (await readDayReport(j, testPack, _at(0)))!.ulFlags.any((f) => f.nutrientId == 'vitD');
        expect(await vitDOver(), isTrue);

        // Ô hiện số đã làm tròn.
        final vm1 = _vm(app, await dose());
        await _untilLoaded(vm1);
        expect(vm1.lines.single.amountText, fmt(100.4));
        vm1.setMinutes(9 * 60);
        expect(await _save(vm1, await dose()), isA<DoseLogged>());
        var saved = await dose();
        expect(saved.at, _at(9));
        expect(saved.lines.single.amounts['vitD'], 100.4);
        expect(saved.lines.single.labelAmount, line.labelAmount);
        expect(saved.lines.single.labelUnit, line.labelUnit);
        expect(saved.lines.single.form, line.form);
        expect(await vitDOver(), isTrue);

        final vm2 = _vm(app, saved);
        await _untilLoaded(vm2);
        await _save(vm2, saved, name: 'Tên mới');
        saved = await dose();
        expect(saved.name, 'Tên mới');
        expect(saved.lines.single.amounts['vitD'], 100.4);

        final vm3 = _vm(app, saved);
        await _untilLoaded(vm3);
        vm3.updateLine(vm3.lines.single, (l) => l.amountText = '50');
        await _save(vm3, saved);
        expect((await dose()).lines.single.amounts['vitD'], 50);
        expect(await vitDOver(), isFalse);
      },
    );

    test('lần uống theo sản phẩm với 4/3 khẩu phần: đổi giờ giữ đúng khẩu phần và dòng chất đã lưu', () async {
      final j = await _drift();
      final app = testApp(repo: j);
      final pid = await _product(j, 'D3', 75.3, [(30, '2027-06')]);
      final detail = await j.productDetail(pid);
      const servings = 4 / 3;
      await j.recordDose(
        DoseInput(
          at: _at(8),
          productId: pid,
          name: 'D3',
          kind: DoseKind.extra,
          servings: servings,
          packVersion: testPack.version,
          lines: doseLinesFromIngredients(testPack, detail.ingredients, servings),
        ),
      );
      final before = (await j.dosesOn(_day)).single;
      final vm = _vm(app, before);
      await _untilLoaded(vm);
      vm.setMinutes(10 * 60);
      await _save(vm, before);
      final after = (await j.dosesOn(_day)).single;
      expect(after.at, _at(10));
      expect(after.servings, servings);
      expect(after.lines.single.amounts['vitD'], before.lines.single.amounts['vitD']);
    });
  });

  group('Mục 2: Hoàn tác sau khi sửa', () {
    test('sửa giờ rồi Hoàn tác: lần uống trở lại đúng ID, giờ, dòng chất, lần theo lịch và từng hộp', () async {
      final j = await _drift();
      final app = testApp(repo: j);
      final pid = await _product(j, 'D3', 25, [(1, '2026-12'), (10, '2027-06')]);
      await j.addSchedule(pid, 8 * 60, 2, validFrom: '2026-11-01');
      final schedule = (await j.schedulesOn(_day)).single;
      await app.supplementDoseRepository.recordScheduledDose(schedule: schedule, scheduleDay: _day, at: _at(8, 10));
      final before = (await j.dosesOn(_day)).single;
      final stockBefore = await _stock(j, pid);
      expect((await j.occurrencesOn(_day)).single.doseEntryId, before.id);

      final vm = _vm(app, before);
      await _untilLoaded(vm);
      vm.setMinutes(14 * 60);
      expect(await _save(vm, before), isA<DoseLogged>());
      expect((await j.dosesOn(_day)).single.at, _at(14));
      expect(await j.occurrencesOn(_day), isEmpty);

      vm.undoEdit()!();
      for (var i = 0; i < 20; i++) {
        await pumpEventQueue();
      }
      final back = (await j.dosesOn(_day)).single;
      expect(back.id, before.id);
      expect(back.at, before.at);
      expect(back.servings, before.servings);
      expect(back.lines.single.amounts, before.lines.single.amounts);
      expect(
        {for (final d in back.deductions) d.boxId: d.amount},
        {for (final d in before.deductions) d.boxId: d.amount},
      );
      expect(await _stock(j, pid), stockBefore);
      final occ = (await j.occurrencesOn(_day)).single;
      expect((occ.scheduleId, occ.doseEntryId), (schedule.id, before.id));
    });

    test('ghi mới rồi Hoàn tác vẫn xóa lần vừa ghi', () async {
      final j = await _drift();
      final app = testApp(repo: j);
      final pid = await _product(j, 'D3', 25, [(10, '2027-06')]);
      final res = await app.supplementDoseRepository.recordDose(
        productId: pid,
        name: 'D3',
        servings: 1,
        at: _at(9),
        lines: const [],
        summaryLabel: 'D3',
      );
      final id = ((res as Ok<DoseLogOutcome>).value as DoseLogged).feedback.savedDoseId!;
      final vm = SupplementDoseViewModel(
        supplements: app.supplementRepository,
        doses: app.supplementDoseRepository,
        journalDay: app.journalDayRepository,
        viewedDay: app.viewedDay,
        schedules: app.scheduleRepository,
        settings: app.settingsRepository,
        pack: app.pack,
      );
      addTearDown(vm.dispose);
      vm.undoFor(id)();
      for (var i = 0; i < 20; i++) {
        await pumpEventQueue();
      }
      expect(await j.dosesOn(_day), isEmpty);
      expect((await _stock(j, pid)).values.single, 10);
    });
  });

  group('Mục 5: ghi lỗi giữ form; đã ghi mà đọc báo cáo lỗi thì vẫn là đã ghi', () {
    test('lỗi trước khi ghi: "chưa lưu", nhật ký và kho giữ nguyên', () async {
      final j = _FlakyJournal()..failWrite = true;
      final app = testApp(repo: j);
      final pid = await _product(j, 'D3', 25, [(10, '2027-06')]);
      final res = await app.supplementDoseRepository.recordDose(
        productId: pid,
        name: 'D3',
        servings: 1,
        at: _at(9),
        lines: const [],
        summaryLabel: 'D3',
      );
      expect((((res as Ok<DoseLogOutcome>).value) as DoseLogged).feedback.failed, isTrue);
      expect(await j.dosesOn(_day), isEmpty);
      expect((await _stock(j, pid)).values.single, 10);
    });

    test('đã ghi, đọc báo cáo sau lỗi: trả ID đã ghi, đúng một lần uống và một lần trừ kho', () async {
      final j = _FlakyJournal()..failReadAfterWrite = true;
      await j.saveProfile(_profile);
      final app = testApp(repo: j);
      final pid = await _product(j, 'D3', 25, [(10, '2027-06')]);
      final res = await app.supplementDoseRepository.recordDose(
        productId: pid,
        name: 'D3',
        servings: 1,
        at: _at(9),
        lines: const [],
        summaryLabel: 'D3',
      );
      final fb = (((res as Ok<DoseLogOutcome>).value) as DoseLogged).feedback;
      expect(fb.failed, isFalse);
      final doses = await j.dosesOn(_day);
      expect(doses.single.id, fb.savedDoseId);
      expect((await _stock(j, pid)).values.single, 9);
    });

    testWidgets('màn Ghi bổ sung: kết quả "chưa lưu" thì báo và ở lại màn; lưu được thì đóng', (tester) async {
      final (:vm, :doses) = _fakeVm();
      doses.outcomes.add(const Result.ok(DoseLogged(FoodLogFeedback(summary: SaveFailedSummary(), failed: true))));
      await tester.pumpWidget(_app(_Host(SupplementDoseScreen(viewModel: vm))));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa lưu được'), findsOneWidget);
      await tester.tap(find.text('Đóng'));
      await tester.pumpAndSettle();
      expect(find.byType(SupplementDoseScreen), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Lưu'));
      await tester.pumpAndSettle();
      expect(find.byType(SupplementDoseScreen), findsNothing);
    });
  });

  group('Mục 6, 7: ghi cả nhóm trên CSDL thật', () {
    test('lần thứ hai lỗi: cả nhóm quay lui, không phát thay đổi', () async {
      final j = await _drift();
      final app = testApp(repo: j);
      final a = await _product(j, 'A', 10, [(10, '2027-06')]);
      final b = await _product(j, 'B', 10, [(10, '2027-06')]);
      await j.addSchedule(a, 8 * 60, 1, validFrom: '2026-11-01');
      await j.addSchedule(b, 8 * 60, 1, validFrom: '2026-11-01');
      final schedules = await j.schedulesOn(_day);
      final sa = schedules.firstWhere((s) => s.productId == a);
      final sb = schedules.firstWhere((s) => s.productId == b);
      // Lần của B đã đánh dấu ở nơi khác: lần ghi thứ hai trong nhóm lỗi.
      await j.recordDose(
        DoseInput(
          at: _at(8),
          productId: b,
          kind: DoseKind.scheduled,
          servings: 1,
          packVersion: testPack.version,
          lines: const [],
          occurrence: OccurrenceRef(sb.id, _day),
        ),
      );
      final stockA = await _stock(j, a);
      final stockB = await _stock(j, b);
      final events = <JournalChange>[];
      final sub = j.changes.listen(events.add);
      addTearDown(sub.cancel);

      final res = await app.supplementDoseRepository.recordScheduledDoses(
        items: [(schedule: sa, day: _day), (schedule: sb, day: _day)],
        at: _at(8, 5),
      );
      await pumpEventQueue();
      expect((((res as Ok<DoseLogOutcome?>).value) as DoseLogged?)?.feedback.failed, isTrue);
      expect((await j.dosesOn(_day)).length, 1);
      expect(await _stock(j, a), stockA);
      expect(await _stock(j, b), stockB);
      expect([for (final o in await j.occurrencesOn(_day)) o.scheduleId], [sb.id]);
      expect(events, isEmpty);
    });

    test(
      'hai lần cùng sản phẩm, hộp còn hạn chỉ đủ lần đầu: hỏi trước khi ghi; chọn trừ thì trừ đúng như đã hỏi',
      () async {
        final j = await _drift();
        final app = testApp(repo: j);
        final p = await _product(j, 'D3', 25, [(1, '2027-06'), (5, '2026-10')]);
        await j.addSchedule(p, 8 * 60, 1, validFrom: '2026-11-01');
        await j.addSchedule(p, 20 * 60, 1, validFrom: '2026-11-01');
        final items = [for (final s in await j.schedulesOn(_day)) (schedule: s, day: _day)];

        final ask = await app.supplementDoseRepository.recordScheduledDoses(items: items, at: _at(20));
        expect((ask as Ok<DoseLogOutcome?>).value, isA<DoseNeedsExpiredChoice>());
        expect(await j.dosesOn(_day), isEmpty);

        final done = await app.supplementDoseRepository.recordScheduledDoses(
          items: items,
          at: _at(20),
          expiredBoxes: ExpiredBoxChoice.deduct,
        );
        expect((done as Ok<DoseLogOutcome?>).value, isA<DoseLogged>());
        expect((await _stock(j, p)).values.toList()..sort(), [0, 4]);

        // Hộp còn hạn đủ cả hai lần: không hỏi.
        final q = await _product(j, 'Q', 25, [(5, '2027-06'), (5, '2026-10')]);
        await j.addSchedule(q, 9 * 60, 1, validFrom: '2026-11-01');
        await j.addSchedule(q, 21 * 60, 1, validFrom: '2026-11-01');
        final qItems = [
          for (final s in await j.schedulesOn(_day))
            if (s.productId == q) (schedule: s, day: _day),
        ];
        final ok = await app.supplementDoseRepository.recordScheduledDoses(items: qItems, at: _at(21));
        expect((ok as Ok<DoseLogOutcome?>).value, isA<DoseLogged>());
      },
    );
  });
}
