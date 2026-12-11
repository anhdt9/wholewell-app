// Xuất báo cáo CSV (đặc tả report-export, thiết kế report-export): ViewModel (khoảng ngày, tối đa 30 ngày, xuất),
// màn (hộp thoại mỗi lần xuất, hủy không lưu, thanh báo), repository thật đọc nhật ký và lưu qua bộ chọn tệp.
import 'dart:convert';
import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/report_export_repository.dart';
import 'package:wholewell/domain/csv.dart';
import 'package:wholewell/ui/report_export/view_models/report_export_view_model.dart';
import 'package:wholewell/l10n/app_localizations.dart';
import 'package:wholewell/ui/report_export/widgets/report_export_screen.dart';
import 'package:wholewell/ui/report_export/widgets/report_labels.dart';

import '../../../testing/fakes/fake_report_export_repository.dart';
import '../../helpers/pump_app.dart';

final _labels = reportLabels(lookupAppLocalizations(const Locale('vi')));
const _profile = Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65);

ReportJournal _journal({bool hideCalories = false, List<WaterRecord> water = const []}) => (
  profile: _profile,
  caution: false,
  hideCalories: hideCalories,
  foods: const <FoodEntry>[],
  doses: const <DoseEntry>[],
  workouts: const <WorkoutRecord>[],
  water: water,
);

ReportExportViewModel _vm(FakeReportExportRepository repo) {
  final vm = ReportExportViewModel(repository: repo, pack: testPack);
  addTearDown(vm.dispose);
  return vm;
}

void main() {
  final now = DateTime(2026, 12, 10, 9);

  group('ViewModel', () {
    test('mặc định 7 ngày tới hôm nay; 14, 30 ngày; đọc lại khi đổi khoảng', () {
      return withClock(Clock.fixed(now), () async {
        final repo = FakeReportExportRepository(_journal());
        final vm = _vm(repo);
        await pumpEventQueue();
        expect(
          (vm.range, vm.from, vm.to, vm.dayCount),
          (ReportRange.days7, DateTime(2026, 12, 4), DateTime(2026, 12, 10), 7),
        );
        expect(repo.reads, [(DateTime(2026, 12, 4), DateTime(2026, 12, 10))]);

        vm.selectRange(ReportRange.days14);
        await pumpEventQueue();
        expect((vm.from, vm.dayCount), (DateTime(2026, 11, 27), 14));
        vm.selectRange(ReportRange.days30);
        await pumpEventQueue();
        expect((vm.from, vm.dayCount), (DateTime(2026, 11, 11), 30));
        expect(repo.reads.last, (DateTime(2026, 11, 11), DateTime(2026, 12, 10)));
      });
    });

    test('tự chọn: quá 30 ngày thì đầu kia tự dời và báo; ngày cuối không quá hôm nay', () {
      return withClock(Clock.fixed(now), () async {
        final vm = _vm(FakeReportExportRepository(_journal()));
        vm.setFrom(DateTime(2026, 10, 1));
        expect(
          (vm.range, vm.from, vm.to, vm.dayCount, vm.clamped),
          (ReportRange.custom, DateTime(2026, 10, 1), DateTime(2026, 10, 30), 30, true),
        );
        vm.setTo(DateTime(2026, 12, 25));
        expect((vm.to, vm.from, vm.dayCount, vm.clamped), (DateTime(2026, 12, 10), DateTime(2026, 11, 11), 30, true));
        vm.setFrom(DateTime(2026, 12, 1));
        expect((vm.from, vm.to, vm.dayCount, vm.clamped), (DateTime(2026, 12, 1), DateTime(2026, 12, 10), 10, false));
        // Ngày đầu sau ngày cuối: ngày cuối theo ngày đầu.
        vm.setTo(DateTime(2026, 11, 20));
        expect((vm.from, vm.to), (DateTime(2026, 11, 20), DateTime(2026, 11, 20)));
      });
    });

    test('đổi khoảng trong lúc đang đọc: đọc lại theo khoảng mới', () {
      return withClock(Clock.fixed(now), () async {
        final repo = FakeReportExportRepository(_journal());
        final vm = _vm(repo);
        vm.selectRange(ReportRange.days30);
        await pumpEventQueue();
        expect(repo.reads.last, (DateTime(2026, 11, 11), DateTime(2026, 12, 10)));
        expect(vm.loggedDays, 0);
      });
    });

    test('xuất: đọc lại, tên tệp theo khoảng, có BOM; hủy bộ chọn thì không lưu', () {
      return withClock(Clock.fixed(now), () async {
        final repo = FakeReportExportRepository(_journal())..cancelSave = true;
        final vm = _vm(repo);
        await pumpEventQueue();
        await vm.export.execute(_labels);
        expect(vm.export.result, isA<Ok<String?>>().having((r) => r.value, 'value', isNull));
        expect(repo.saved, isEmpty);

        repo.cancelSave = false;
        final reads = repo.reads.length;
        await vm.export.execute(_labels);
        expect(repo.reads.length, reads + 1);
        final (name, csv) = repo.saved.single;
        expect(name, 'wholewell-bao-cao-2026-12-04-2026-12-10.csv');
        expect(csv.startsWith(csvBom), isTrue);
      });
    });
  });

  group('màn', () {
    testWidgets('nội dung tệp, ghi chú; không có ngày được ghi thì báo', (tester) async {
      final vm = _vm(FakeReportExportRepository(_journal()));
      await pumpScreen(tester, ReportExportScreen(viewModel: vm));
      for (final t in [
        'Khoảng ngày',
        '7 ngày',
        '14 ngày',
        '30 ngày',
        'Tự chọn',
        '• Năng lượng, đạm, béo, carb',
        'Không có tên bạn trong tệp.',
        'Không có ngày nào được ghi trong khoảng này.',
        'Xuất CSV',
      ]) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.textContaining('(7 ngày)'), findsOneWidget);
      expect(find.text('Từ ngày'), findsNothing);

      await tester.tap(find.text('Tự chọn'));
      await tester.pumpAndSettle();
      expect(find.text('Từ ngày'), findsOneWidget);
      expect(find.text('Tới ngày'), findsOneWidget);
    });

    testWidgets('ẩn số calo: tệp gồm "Đạm, béo, carb"', (tester) async {
      final vm = _vm(FakeReportExportRepository(_journal(hideCalories: true)));
      await pumpScreen(tester, ReportExportScreen(viewModel: vm));
      expect(find.text('• Đạm, béo, carb'), findsOneWidget);
      expect(find.textContaining('Năng lượng'), findsNothing);
    });

    testWidgets('hộp thoại tệp không mã hóa mỗi lần; Hủy thì không lưu; Xuất thì lưu và báo', (tester) async {
      final repo = FakeReportExportRepository(_journal());
      final vm = _vm(repo);
      await pumpScreen(tester, ReportExportScreen(viewModel: vm));

      await tester.tap(find.text('Xuất CSV'));
      await tester.pumpAndSettle();
      expect(find.text('Xuất báo cáo?'), findsOneWidget);
      expect(find.text('Tệp này không được mã hóa. Ai có tệp đều đọc được.'), findsOneWidget);
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      expect(repo.saved, isEmpty);

      await tester.tap(find.text('Xuất CSV'));
      await tester.pumpAndSettle();
      expect(find.text('Xuất báo cáo?'), findsOneWidget);
      await tester.tap(find.text('Xuất'));
      await tester.pumpAndSettle();
      expect(repo.saved, hasLength(1));
      expect(find.text('Đã lưu báo cáo.'), findsOneWidget);
    });

    testWidgets('hủy bộ chọn tệp: không báo gì; lỗi ghi: báo lỗi', (tester) async {
      final repo = FakeReportExportRepository(_journal())..cancelSave = true;
      final vm = _vm(repo);
      await pumpScreen(tester, ReportExportScreen(viewModel: vm));
      await tester.tap(find.text('Xuất CSV'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xuất'));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);

      repo
        ..cancelSave = false
        ..saveError = const StorageException('lỗi');
      await tester.tap(find.text('Xuất CSV'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xuất'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa lưu được báo cáo. Thử lại, hoặc chọn chỗ lưu khác.'), findsOneWidget);
    });

    testWidgets('đọc nhật ký lỗi: báo và Thử lại', (tester) async {
      final repo = FakeReportExportRepository(_journal())..readError = const StorageException('lỗi');
      final vm = _vm(repo);
      await pumpScreen(tester, ReportExportScreen(viewModel: vm));
      expect(find.text('Chưa đọc được nhật ký. Thử lại.'), findsOneWidget);

      repo.readError = null;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.text('Xuất CSV'), findsOneWidget);
    });
  });

  group('repository', () {
    test('đọc hồ sơ, ẩn calo, nhật ký từ 6 ngày trước; lưu CSV UTF-8 có BOM', () async {
      final files = FakeBackupFileService();
      final app = testApp(backupFiles: files);
      await app.completeFirstConsent(ageYears: 35, sex: Sex.male, caution: false);
      await app.saveProfile(_profile);
      await app.setHideCalories(true);
      await app.journal.addWater(DateTime(2026, 12, 5, 9), 250);
      await app.journal.recordDose(
        DoseInput(
          name: 'Kẽm',
          at: DateTime(2026, 11, 29, 8),
          kind: DoseKind.oneOff,
          servings: 1,
          packVersion: 'test',
          lines: const [
            IntakeLine(nutrientId: 'zinc', source: IntakeSource.supplement, amounts: {'zinc': 10}),
          ],
        ),
      );
      final repo = app.reportExportRepository;

      final read = await repo.read(DateTime(2026, 12, 4), DateTime(2026, 12, 10));
      final j = (read as Ok<ReportJournal>).value;
      expect((j.profile.ageYears, j.hideCalories, j.caution), (35, true, false));
      expect(j.doses.map((d) => d.day), ['2026-11-29']);
      expect(j.water.map((w) => w.ml), [250]);

      final saved = await repo.save('a.csv', '${csvBom}x,y\r\n');
      expect(saved, isA<Ok<String?>>());
      final f = files.savedFiles.single;
      expect((f.suggestedName, f.mimeType), ('a.csv', 'text/csv'));
      expect(f.bytes.take(3), [0xEF, 0xBB, 0xBF]);
      expect(utf8.decode(f.bytes.skip(3).toList()), 'x,y\r\n');
    });

    test('chưa có hồ sơ: đọc lỗi', () async {
      final app = testApp();
      final read = await app.reportExportRepository.read(DateTime(2026, 12, 4), DateTime(2026, 12, 10));
      expect(read, isA<Err<ReportJournal>>());
    });
  });

  test('chữ mới của Xuất báo cáo không có lời khuyên', () {
    final arb = jsonDecode(File('lib/l10n/app_vi.arb').readAsStringSync()) as Map<String, dynamic>;
    final texts = [
      for (final e in arb.entries)
        if (e.key.startsWith('report') && e.value is String) (e.value as String).toLowerCase(),
    ];
    expect(texts, isNotEmpty);
    for (final t in texts) {
      for (final w in ['nên ', 'hãy', 'cần ', 'thiếu', 'đủ ', 'tốt', 'xấu']) {
        expect(t, isNot(contains(w)), reason: '"$t" có "$w"');
      }
    }
  });
}
