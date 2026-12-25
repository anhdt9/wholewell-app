// Sửa lần uống giữ lượng đã lưu; Hoàn tác sau khi sửa.
// (Tách từ `audit_logic_2026_12_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/day_journal_data.dart';
import 'package:wholewell/domain/dose_lines.dart';
import 'package:wholewell/domain/number_format.dart';
import 'package:wholewell/domain/supplement_ingredient_helper.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/ui/supplements/view_models/supplement_dose_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/supplement_dose_screen.dart';

import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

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

  // Rà soát luồng màn hình 17/12/2026, mục 2.6.
  test('mở ghi cho sản phẩm không còn: báo lỗi, không rơi sang "Ghi một lần"', () async {
    final app = testApp(repo: await _drift());
    final vm = SupplementDoseViewModel(
      supplements: app.supplementRepository,
      doses: app.supplementDoseRepository,
      journalDay: app.journalDayRepository,
      viewedDay: app.viewedDay,
      schedules: app.scheduleRepository,
      settings: app.settingsRepository,
      pack: app.pack,
      initialProductId: 999,
    );
    addTearDown(vm.dispose);
    expect(vm.productMissing, isFalse, reason: 'đang đọc');
    await _untilLoaded(vm);
    expect((vm.productMissing, vm.oneOff, vm.choosing), (true, false, false));
  });

  // Rà soát logic các luồng 17/12/2026, mục 2: đi đúng đường xóa sản phẩm thật.
  group('sửa lần uống của sản phẩm đã xóa hẳn giữ đơn vị, dạng và lượng tính giới hạn', () {
    /// Sản phẩm một thành phần, uống 1 khẩu phần, lưu trữ rồi xóa hẳn; mở lần uống để sửa.
    Future<(DriftJournalRepository, SupplementDoseViewModel, DoseEntry)> deleted(
      String nutrientId, {
      required double amount,
      required LabelUnit unit,
      String form = NutrientForm.unknown,
      bool isCompound = false,
      double? folicAcidUg,
    }) async {
      final j = await _drift();
      await j.saveProfile(_profile);
      final app = testApp(repo: j);
      final pid = await j.addProduct('Thử', CountUnit.tablet, 1);
      await j.saveProductIngredients(pid, [
        SupplementIngredientHelper.toDraft(
          testPack,
          nutrientId: nutrientId,
          freeName: null,
          form: form,
          labelAmount: amount,
          labelUnit: unit,
          isCompound: isCompound,
          origin: IngredientOrigin.manual,
          confirmed: true,
          folicAcidUg: folicAcidUg,
        ),
      ]);
      final detail = await j.productDetail(pid);
      await j.recordDose(
        DoseInput(
          at: _at(8),
          productId: pid,
          name: 'Thử',
          kind: DoseKind.extra,
          servings: 1,
          packVersion: testPack.version,
          lines: doseLinesFromIngredients(testPack, detail.ingredients, 1),
        ),
      );
      await j.archiveProduct(pid);
      await j.deleteProduct(pid);
      final dose = (await j.dosesOn(_day)).single;
      expect(dose.productId, isNull);
      final vm = _vm(app, dose);
      await _untilLoaded(vm);
      return (j, vm, dose);
    }

    Future<IntakeLine> retype(
      (DriftJournalRepository, SupplementDoseViewModel, DoseEntry) t,
      String amount, [
      void Function(OneOffLine)? also,
    ]) async {
      final (j, vm, dose) = t;
      vm.updateLine(vm.lines.single, (l) {
        l.amountText = amount;
        also?.call(l);
      });
      expect(await _save(vm, dose), isA<DoseLogged>());
      return (await j.dosesOn(_day)).single.lines.single;
    }

    test('đồng 2 mg: ô hiện 2 mg; sửa thành 1 là 1.000 µg, thành 12 thì vượt giới hạn', () async {
      final t = await deleted('copper', amount: 2, unit: LabelUnit.mg);
      final (j, vm, dose) = t;
      expect((vm.lines.single.amountText, vm.lines.single.unit), ('2', LabelUnit.mg));
      expect(vm.countedAmount(vm.lines.single), 2000);
      final line = await retype(t, '1');
      expect((line.labelAmount, line.labelUnit, line.amounts['copper']), (1, 'mg', 1000));
      expect((await readDayReport(j, testPack, _at(0)))!.ulFlags, isEmpty);
      await retype((j, vm, dose), '12');
      expect((await readDayReport(j, testPack, _at(0)))!.ulFlags.map((f) => f.nutrientId).toSet(), {'copper'});
    });

    testWidgets('màn Sửa: ô đồng ghi 2 mg, dòng dưới ghi lượng tính theo µg và đổi theo số đang gõ', (tester) async {
      final line = doseLinesFromIngredients(testPack, [
        const ProductIngredient(
          id: 1,
          productId: 1,
          nutrientId: 'copper',
          freeName: null,
          form: NutrientForm.unknown,
          amountPerServing: 2000,
          unit: 'ug',
          labelAmount: 2,
          labelUnit: 'mg',
          isCompound: false,
          origin: IngredientOrigin.manual,
          confirmed: true,
        ),
      ], 1);
      final vm = SupplementDoseViewModel(
        supplements: FakeSupplementRepository(),
        doses: FakeSupplementDoseRepository(),
        journalDay: FakeJournalDayRepository(),
        viewedDay: InMemoryViewedDayRepository(initialDay: _at(0)),
        schedules: FakeScheduleRepository(),
        settings: FakeSettingsRepository(),
        pack: testPack,
        existing: DoseEntry(
          id: 1,
          at: _at(8),
          day: _day,
          productId: null,
          name: 'Đã xóa',
          kind: DoseKind.oneOff,
          servings: 1,
          packVersion: testPack.version,
          lines: line,
          deductions: const [],
        ),
      );
      await pumpApp(tester, testApp(), SupplementDoseScreen(viewModel: vm));
      await tester.pumpAndSettle();
      expect(find.text('mg'), findsOneWidget);
      expect(find.textContaining('Tính vào ngày: 2.000\u00a0µg'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextFormField, '2'), '1');
      await tester.pumpAndSettle();
      expect(find.textContaining('Tính vào ngày: 1.000\u00a0µg'), findsOneWidget);
    });

    test('canxi carbonat 1.000 mg (400 mg canxi): sửa thành 500 là 200 mg canxi, giữ dạng', () async {
      final t = await deleted('calcium', amount: 1000, unit: LabelUnit.mg, form: 'calcium_carbonate', isCompound: true);
      expect(t.$2.countedAmount(t.$2.lines.single), closeTo(400, 1));
      final before = t.$3.lines.single.amounts['calcium']!;
      final line = await retype(t, '500');
      expect(line.amounts['calcium'], closeTo(before / 2, 1e-9));
      expect((line.labelAmount, line.labelUnit, line.form), (500, 'mg', 'calcium_carbonate'));
    });

    test('folate 680 µg DFE có 400 µg axit folic: sửa một nửa thì cả hai còn một nửa', () async {
      final t = await deleted('folate', amount: 680, unit: LabelUnit.ugDfe, folicAcidUg: 400);
      final line = await retype(t, '340');
      expect(line.amounts, {'folate': 340, 'folicAcid': 200});
      expect((line.labelAmount, line.labelUnit), (340, 'ugDfe'));
    });

    test('folate 400 µg dạng axit folic: giữ dạng, không thành "chưa rõ"', () async {
      final t = await deleted('folate', amount: 400, unit: LabelUnit.ug, form: NutrientForm.folicAcid);
      final line = await retype(t, '200');
      expect((line.amounts['folicAcid'], line.form, line.uncertain), (200, NutrientForm.folicAcid, false));
      expect(line.amounts['folate'], closeTo(340, 1e-9));
    });

    test('beta-caroten 6 mg (3.000 µg vitamin A): đổi lượng giữ cách tính; đổi sang IU hay dạng có sẵn', () async {
      Future<(DriftJournalRepository, SupplementDoseViewModel, DoseEntry)> open() =>
          deleted('vitA', amount: 6, unit: LabelUnit.mg, form: NutrientForm.betaCaroteneMass);
      final t = await open();
      final l = t.$2.lines.single;
      expect((l.amountText, l.unit, l.iu, l.vitAPreformed), ('6', LabelUnit.mg, false, false));
      expect(t.$2.countedAmount(l), 3000);
      final half = await retype(t, '3');
      expect((half.labelAmount, half.labelUnit, half.form), (3, 'mg', NutrientForm.betaCaroteneMass));
      expect(half.amounts, {'vitA': 1500});

      // IU không phải khối lượng: 5.000 IU beta-caroten bổ sung là 1.500 µg vitamin A.
      final iu = await retype(await open(), '5000', (l) => l.iu = true);
      expect((iu.labelUnit, iu.form, iu.amounts['vitA']), ('iu', NutrientForm.betaCarotene, 1500));

      final retinol = await retype(await open(), '1', (l) => l.vitAPreformed = true);
      expect((retinol.form, retinol.amounts['retinol']), (NutrientForm.retinol, 1000));
    });

    test('vitamin D 2.000 IU: đổi lượng giữ IU; chuyển sang µg thì tính theo µg', () async {
      final t = await deleted('vitD', amount: 2000, unit: LabelUnit.iu);
      expect(t.$2.lines.single.iu, isTrue);
      final line = await retype(t, '1000');
      expect((line.labelAmount, line.labelUnit, line.amounts['vitD']), (1000, 'iu', 25));

      final u = await deleted('vitD', amount: 2000, unit: LabelUnit.iu);
      final mass = await retype(u, '50', (l) => l.iu = false);
      expect((mass.labelUnit, mass.amounts['vitD']), ('ug', 50));
    });

    for (final (form, isCompound) in [
      (NutrientForm.natural2r, false),
      (NutrientForm.synthetic2r, false),
      (NutrientForm.dlAlphaTocopherylAcetate, true),
      (NutrientForm.dAlphaTocopherylSuccinate, true),
      (NutrientForm.unknown, false),
    ]) {
      test('vitamin E 400 IU dạng $form: nửa lượng thì nửa cả lượng tính giới hạn', () async {
        final t = await deleted('vitE', amount: 400, unit: LabelUnit.iu, form: form, isCompound: isCompound);
        final before = t.$3.lines.single;
        final line = await retype(t, '200');
        expect(line.form, form);
        expect(line.uncertain, before.uncertain);
        expect(line.amounts['vitE'], closeTo(before.amounts['vitE']! / 2, 1e-9));
        final ulBefore = before.ulAmounts?['vitE'];
        expect(line.ulAmounts?['vitE'], ulBefore == null ? isNull : closeTo(ulBefore / 2, 1e-9));
      });
    }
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

      await vm.undoEdit()!();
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
      await vm.undoFor(id)();
      for (var i = 0; i < 20; i++) {
        await pumpEventQueue();
      }
      expect(await j.dosesOn(_day), isEmpty);
      expect((await _stock(j, pid)).values.single, 10);
    });
  });
}
