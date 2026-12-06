// Nhiều thời gian biểu uống (docs/specs/timetables.md, docs/design/timetables.md): bản dựng theo thời gian biểu,
// ViewModel (tên, thời gian biểu đang chạy, phạm vi màn một giờ), màn Thời gian biểu uống (tạo, đổi tên, bật tắt, xóa và
// Hoàn tác) và ô chọn thời gian biểu ở màn Đặt lịch khi không cái nào chạy, dùng bản giả repository. Tại một thời điểm
// chỉ một thời gian biểu chạy. Dữ liệu thật ở packages/journal_db/test.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart' show ActivityLevel, Profile, Sex;
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/ui/schedule/view_models/edit_schedule_view_model.dart';
import 'package:wholewell/ui/schedule/view_models/timetable_view_model.dart';
import 'package:wholewell/ui/schedule/widgets/edit_schedule_screen.dart';
import 'package:wholewell/ui/schedule/widgets/timetable_screen.dart';

import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

const _a = Product(4, 'Sản phẩm A', CountUnit.tablet, 1);
const _b = Product(5, 'Sản phẩm B', CountUnit.tablet, 1);

const _settings = SettingsData(
  profile: Profile(ageYears: 35, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.lowActive),
  dayTimes: DayTimesSettings(dayTimesConfirmed: true),
);

const _old = ScheduleSet(1, 'Bộ cũ');
const _new = ScheduleSet(2, 'Bộ mới');
const _oldOff = ScheduleSet(1, 'Bộ cũ', enabled: false);
const _newOff = ScheduleSet(2, 'Bộ mới', enabled: false);

ProductSummary _summary(Product p) => ProductSummary(
  product: p,
  validRemaining: 30,
  expiredRemaining: 0,
  nearestExpiryMonth: null,
  estimatedDaysLeft: null,
  isLowStock: false,
);

String get _today => dayKey(clock.now());

Schedule _s(int id, Product p, int time, {int setId = 1, bool anytime = false}) =>
    Schedule(id, p.id, time, 1, '2026-11-01', null, setId: setId, anytime: anytime);

class _Fakes {
  _Fakes({
    List<Schedule> schedules = const [],
    List<ScheduleSet> sets = const [_old, _newOff],
    List<Schedule> suspended = const [],
  }) {
    this.schedules
      ..setDay(_today, (schedules: schedules, occurrences: const []))
      ..setFrom(_today, schedules)
      ..setSets(sets, suspended: suspended);
  }

  final schedules = FakeScheduleRepository();
  final supplements = FakeSupplementRepository((products: [_summary(_a), _summary(_b)], ingredients: const {}));
  final settingsRepo = FakeSettingsRepository(_settings);

  TimetableViewModel timetable() {
    final vm = TimetableViewModel(
      schedules: schedules,
      supplements: supplements,
      settings: settingsRepo,
      pack: testPack,
    );
    addTearDown(vm.dispose);
    return vm;
  }
}

Future<void> _open(WidgetTester tester, _Fakes f) async {
  usePhoneViewport(tester, size: const Size(400, 1800));
  await pumpScreen(tester, TimetableScreen(viewModel: f.timetable()));
}

void main() {
  group('bản dựng theo thời gian biểu', () {
    test('mỗi thời gian biểu dựng từ lịch của nó; cái đang tắt đếm giờ và sản phẩm từ lịch bị tắt', () {
      final sections = buildScheduleSetSections(
        sets: const [_old, _newOff],
        upcoming: [
          _s(1, _a, 480),
          _s(2, _b, 480),
          _s(3, _a, 720),
          _s(4, _a, 900, anytime: true),
          _s(5, _b, 600, setId: 2),
        ],
        suspended: [_s(6, _a, 600, setId: 2), _s(7, _b, 600, setId: 2), _s(8, _a, 1260, setId: 2)],
        today: _today,
      );
      expect([for (final s in sections) (s.set.name, s.enabled)], [('Bộ cũ', true), ('Bộ mới', false)]);
      // Bộ cũ: các giờ 08:00, 12:00 và một mục Trong ngày; hai sản phẩm. Lịch của bộ mới (mã 5) không lẫn vào.
      expect((sections[0].hourCount, sections[0].productCount), (3, 2));
      expect(sections[0].timetable.slots.map((s) => s.timeOfDay), [480, 720]);
      // Bộ mới đang tắt: đếm theo lịch bị tắt (hai giờ, hai sản phẩm), không dựng giờ.
      expect((sections[1].hourCount, sections[1].productCount), (2, 2));
      expect(sections[1].timetable.rows, isEmpty);
    });

    test('thời gian biểu đang chạy đứng đầu, kể cả khi mã lớn hơn', () {
      final sections = buildScheduleSetSections(
        sets: const [_oldOff, _new],
        upcoming: [_s(5, _b, 600, setId: 2)],
        suspended: const [],
        today: _today,
      );
      expect([for (final s in sections) (s.set.name, s.enabled)], [('Bộ mới', true), ('Bộ cũ', false)]);
    });
  });

  group('ViewModel', () {
    test('tên thời gian biểu: trống, quá dài, trùng (không phân biệt hoa thường), đổi sang chính tên cũ thì được', () {
      final vm = _Fakes().timetable();
      expect(vm.checkSetName('   '), SetNameProblem.empty);
      expect(vm.checkSetName('x' * 41), SetNameProblem.tooLong);
      expect(vm.checkSetName('x' * 40), isNull);
      expect(vm.checkSetName('  bộ CŨ '), SetNameProblem.taken);
      expect(vm.checkSetName('Bộ cũ', exceptId: 1), isNull);
      expect(vm.checkSetName('Bộ cũ', exceptId: 2), SetNameProblem.taken);
      expect(vm.checkSetName('Bộ khác'), isNull);
    });

    test('thời gian biểu đang chạy: cái đang bật, hoặc null khi tắt hết', () {
      final f = _Fakes(sets: const [_oldOff, _new]);
      final vm = f.timetable();
      expect(vm.runningSet?.name, 'Bộ mới');
      f.schedules.setSets(const [_oldOff, _newOff]);
      expect(vm.runningSet, isNull);
    });

    test('màn một giờ của một thời gian biểu: chỉ lịch của nó; lưu thì lịch mới vào đúng thời gian biểu', () async {
      final f = _Fakes(schedules: [_s(1, _a, 480), _s(2, _b, 480, setId: 2)], sets: const [_oldOff, _new]);
      final vm = f.timetable().createSlot(480, 2);
      addTearDown(vm.dispose);
      expect([for (final r in vm.rows) (r.product.id, r.existing?.id)], [(5, 2), (4, null)]);
      final row = vm.rows.indexWhere((r) => r.product.id == 4);
      vm.setTicked(row, true);
      await vm.save.execute();
      expect(f.schedules.calls, ['apply:start:4:480:1.0:$_today:set2']);
    });
  });

  group('màn Thời gian biểu uống', () {
    testWidgets('mỗi thời gian biểu một mục: tên, số giờ và sản phẩm, công tắc; cái đang tắt ghi "Đang tắt"', (
      tester,
    ) async {
      final f = _Fakes(
        schedules: [_s(1, _a, 480), _s(2, _b, 480), _s(3, _a, 720)],
        sets: const [_old, _newOff],
        suspended: [_s(4, _a, 600, setId: 2), _s(5, _b, 900, setId: 2)],
      );
      await _open(tester, f);
      expect(find.text('Bộ cũ'), findsOneWidget);
      expect(find.text('2 giờ · 2 sản phẩm'), findsOneWidget);
      expect(find.text('Bộ mới'), findsOneWidget);
      expect(find.text('Đang tắt · 2 giờ · 2 sản phẩm'), findsOneWidget);
      expect(find.text('Thêm thời gian biểu'), findsOneWidget);
      // Chỉ thẻ đang bật có nút Thêm giờ.
      expect(find.text('Thêm giờ'), findsOneWidget);
      final switches = tester.widgetList<Switch>(find.byType(Switch)).map((s) => s.value).toList();
      expect(switches, [true, false]);
    });

    testWidgets('chạm công tắc: tắt rồi bật; báo bằng thông báo nhỏ', (tester) async {
      final f = _Fakes(schedules: [_s(1, _a, 480)]);
      await _open(tester, f);
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(f.schedules.calls, ['disableSet:1']);
      expect(find.text('Đã tắt thời gian biểu "Bộ cũ"'), findsOneWidget);
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(f.schedules.calls, ['disableSet:1', 'enableSet:1']);
      expect(find.text('Đã bật thời gian biểu "Bộ cũ"'), findsOneWidget);
    });

    testWidgets('bật một thời gian biểu khi cái khác đang chạy: cái kia tắt, thông báo nói rõ, cái chạy lên đầu', (
      tester,
    ) async {
      final f = _Fakes(schedules: [_s(1, _a, 480)]);
      await _open(tester, f);
      expect(tester.widgetList<Switch>(find.byType(Switch)).map((s) => s.value), [true, false]);
      await tester.tap(find.byType(Switch).last);
      await tester.pumpAndSettle();
      expect(f.schedules.calls, ['enableSet:2']);
      expect(find.text('Đã bật "Bộ mới", tắt "Bộ cũ"'), findsOneWidget);
      // Chỉ một cái bật; cái đang chạy đứng đầu.
      expect(tester.widgetList<Switch>(find.byType(Switch)).map((s) => s.value), [true, false]);
      final titles = [for (final t in tester.widgetList<ListTile>(find.byType(ListTile))) t.title].whereType<Text>();
      expect(titles.map((t) => t.data).where((d) => d == 'Bộ cũ' || d == 'Bộ mới'), ['Bộ mới', 'Bộ cũ']);
    });

    testWidgets('mỗi thời gian biểu một phân đoạn: lịch tạm dừng và nút Tạm dừng nằm trên thời gian biểu đang tắt', (
      tester,
    ) async {
      final resume = dayKey(DateTime.parse(_today).add(const Duration(days: 7)));
      final f = _Fakes(
        schedules: [_s(1, _a, 480), Schedule(2, _b.id, 720, 1, resume, null)],
        sets: const [_old, _newOff],
      );
      await _open(tester, f);
      final paused = tester.getTopLeft(find.text('Đang tạm dừng')).dy;
      final pauseEntry = tester.getTopLeft(find.text('Tạm dừng…')).dy;
      final off = tester.getTopLeft(find.text('Bộ mới')).dy;
      final running = tester.getTopLeft(find.text('Bộ cũ')).dy;
      expect(running, lessThan(paused), reason: 'phần tạm dừng thuộc thời gian biểu đang chạy, nằm dưới tên của nó');
      expect(paused, lessThan(off), reason: 'và nằm trên thời gian biểu đang tắt');
      expect(pauseEntry, lessThan(off));
    });

    testWidgets('Thêm thời gian biểu: tên trống và trùng báo lỗi dưới ô; tên hợp lệ thì tạo', (tester) async {
      final f = _Fakes(schedules: [_s(1, _a, 480)]);
      await _open(tester, f);
      await tester.tap(find.text('Thêm thời gian biểu'));
      await tester.pumpAndSettle();
      expect(find.text('Thời gian biểu mới'), findsOneWidget);
      expect(find.text('Thời gian biểu "Bộ cũ" đang chạy sẽ tắt.'), findsOneWidget);
      await tester.tap(find.text('Tạo'));
      await tester.pumpAndSettle();
      expect(find.text('Nhập tên.'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'bộ cũ');
      await tester.tap(find.text('Tạo'));
      await tester.pumpAndSettle();
      expect(find.text('Tên này đã có.'), findsOneWidget);
      expect(f.schedules.calls, isEmpty);

      await tester.enterText(find.byType(TextField).first, '  Bộ vi chất mới  ');
      await tester.tap(find.text('Tạo'));
      await tester.pumpAndSettle();
      expect(f.schedules.calls, ['createSet:Bộ vi chất mới']);
      expect(find.text('Đã tạo thời gian biểu "Bộ vi chất mới"'), findsOneWidget);
      expect(find.text('Bộ vi chất mới'), findsOneWidget, reason: 'thẻ mới hiện ngay');
      // Chỉ một chạy: cái mới bật, cái cũ tắt.
      expect(tester.widgetList<Switch>(find.byType(Switch)).map((s) => s.value), [true, false, false]);
    });

    testWidgets('Thêm thời gian biểu khi không cái nào chạy: không có dòng báo cái đang chạy sẽ tắt', (tester) async {
      final f = _Fakes(sets: const [_oldOff, _newOff]);
      await _open(tester, f);
      await tester.tap(find.text('Thêm thời gian biểu'));
      await tester.pumpAndSettle();
      expect(find.text('Thời gian biểu mới'), findsOneWidget);
      expect(find.textContaining('đang chạy sẽ tắt'), findsNothing);
    });

    testWidgets('menu Sao chép: mở hộp thoại chọn sẵn thời gian biểu nguồn; tạo thì ghi cùng mã nguồn', (tester) async {
      final f = _Fakes(schedules: [_s(1, _a, 480)], sets: const [_old]);
      await _open(tester, f);
      await tester.tap(find.byTooltip('Tùy chọn thời gian biểu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sao chép'));
      await tester.pumpAndSettle();
      expect(find.text('Giờ và lượng được chép từ hôm nay; sửa thoải mái sau đó.'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Bộ mới của tôi');
      await tester.tap(find.text('Tạo'));
      await tester.pumpAndSettle();
      expect(f.schedules.calls, ['createSet:Bộ mới của tôi:copy1']);
    });

    testWidgets('menu Đổi tên: tên hiện sẵn; trùng báo lỗi; tên mới thì lưu', (tester) async {
      final f = _Fakes(schedules: [_s(1, _a, 480)]);
      await _open(tester, f);
      await tester.tap(find.byTooltip('Tùy chọn thời gian biểu').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đổi tên'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Bộ mới'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Bộ cũ');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Tên này đã có.'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Bộ mùa đông');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(f.schedules.calls, ['renameSet:2:Bộ mùa đông']);
    });

    testWidgets('menu Xóa: hỏi xác nhận; xóa rồi Hoàn tác từ thông báo nhỏ', (tester) async {
      final f = _Fakes(schedules: [_s(1, _a, 480), _s(2, _b, 900, setId: 2)]);
      await _open(tester, f);
      await tester.tap(find.byTooltip('Tùy chọn thời gian biểu').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xóa'));
      await tester.pumpAndSettle();
      expect(find.text('Xóa thời gian biểu "Bộ mới"?'), findsOneWidget);
      expect(find.text('Các giờ của nó kết thúc từ hôm nay. Lần uống đã ghi vẫn giữ.'), findsOneWidget);
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      expect(f.schedules.calls, isEmpty);

      await tester.tap(find.byTooltip('Tùy chọn thời gian biểu').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xóa'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Xóa'));
      await tester.pumpAndSettle();
      expect(f.schedules.calls, ['deleteSet:2']);
      expect(find.text('Đã xóa thời gian biểu "Bộ mới"'), findsOneWidget);
      expect(find.text('Bộ mới'), findsNothing, reason: 'thẻ biến khỏi danh sách');
      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect(f.schedules.calls, ['deleteSet:2', 'undoDeleteSet:2']);
    });

    testWidgets('Thêm giờ trong thẻ của thời gian biểu đang chạy: giờ mới vào đúng thời gian biểu đó', (tester) async {
      final f = _Fakes(schedules: [_s(1, _a, 480, setId: 2)], sets: const [_oldOff, _new]);
      await _open(tester, f);
      // Chỉ thẻ đang chạy có nút Thêm giờ; thẻ đang tắt thì không.
      expect(find.text('Thêm giờ'), findsOneWidget);
      await tester.tap(find.text('Thêm giờ'));
      await tester.pumpAndSettle();
      expect(find.text('Thêm giờ uống'), findsOneWidget);
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Sản phẩm B'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(f.schedules.calls.single, startsWith('apply:start:5:'));
      expect(f.schedules.calls.single, endsWith(':set2'));
    });

    testWidgets('chưa có thời gian biểu nào: màn trống mời Thêm thời gian biểu', (tester) async {
      final f = _Fakes(sets: const []);
      await _open(tester, f);
      expect(find.text('Chưa có thời gian biểu. Lập giờ uống cho cả ngày.'), findsOneWidget);
      await tester.tap(find.text('Thêm thời gian biểu').first);
      await tester.pumpAndSettle();
      expect(find.text('Thời gian biểu mới'), findsOneWidget);
    });
  });

  group('Đặt lịch (Chi tiết sản phẩm)', () {
    EditScheduleViewModel editVm(_Fakes f, {Schedule? existing}) {
      final vm = EditScheduleViewModel(
        schedules: f.schedules,
        supplements: f.supplements,
        settings: f.settingsRepo,
        pack: testPack,
        product: _a,
        existing: existing,
      );
      addTearDown(vm.dispose);
      return vm;
    }

    test('có một thời gian biểu đang chạy: không có ô chọn, lịch mới vào cái đang chạy', () async {
      final f = _Fakes(sets: const [_oldOff, _new]);
      final vm = editVm(f);
      expect(vm.needsSetChoice, isFalse);
      await vm.save.execute(1);
      expect(f.schedules.calls.single, endsWith(':set2'));
    });

    test(
      'không cái nào chạy mà có thời gian biểu: hỏi, mặc định tạo mới (kho dữ liệu tạo thời gian biểu mặc định)',
      () async {
        final f = _Fakes(sets: const [_oldOff, _newOff]);
        final vm = editVm(f);
        expect(vm.needsSetChoice, isTrue);
        expect(vm.chosenSetId, isNull);
        expect([for (final s in vm.choiceSets) s.id], [1, 2]);
        await vm.save.execute(1);
        expect(f.schedules.calls.single, isNot(contains(':set')), reason: 'không chỉ định thời gian biểu');
      },
    );

    test('không cái nào chạy, chọn một cái có sẵn: bật nó rồi đặt lịch vào đó', () async {
      final f = _Fakes(sets: const [_oldOff, _newOff]);
      final vm = editVm(f);
      vm.chooseSet(2);
      expect(vm.chosenSetId, 2);
      await vm.save.execute(1);
      expect(f.schedules.calls, ['enableSet:2', startsWith('add:4:')]);
      expect(f.schedules.calls.last, endsWith(':set2'));
    });

    test('chưa có thời gian biểu nào, hay đang sửa lịch có sẵn: không hỏi', () {
      expect(editVm(_Fakes(sets: const [])).needsSetChoice, isFalse);
      final off = _Fakes(sets: const [_oldOff, _newOff]);
      expect(editVm(off, existing: _s(1, _a, 480)).needsSetChoice, isFalse);
    });

    testWidgets('màn Đặt lịch hiện ô Thời gian biểu và lời giải thích khi không cái nào chạy', (tester) async {
      final f = _Fakes(sets: const [_oldOff, _newOff]);
      usePhoneViewport(tester, size: const Size(400, 1400));
      await pumpScreen(tester, EditScheduleScreen(viewModel: editVm(f)));
      expect(find.text('Thời gian biểu'), findsOneWidget);
      expect(find.textContaining('Chưa có thời gian biểu nào đang chạy'), findsOneWidget);
    });

    testWidgets('màn Đặt lịch không hiện ô chọn khi có thời gian biểu đang chạy', (tester) async {
      final f = _Fakes();
      usePhoneViewport(tester, size: const Size(400, 1400));
      await pumpScreen(tester, EditScheduleScreen(viewModel: editVm(f)));
      expect(find.text('Thời gian biểu'), findsNothing);
    });
  });
}
