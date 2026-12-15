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
import 'package:wholewell/ui/supplements/view_models/supplement_dose_view_model.dart';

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
}
