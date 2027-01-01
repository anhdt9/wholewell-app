// Tổng các chất theo lịch (đặc tả tong-chat-theo-lich) của chủ máy: màn, dòng mở màn ở Thời gian biểu, câu chữ. Bản của
// người nhà: `test/ui/household/household_totals_test.dart`.
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/common/schedule_totals_screen.dart';
import 'package:wholewell/ui/schedule/view_models/own_schedule_totals_view_model.dart';
import 'package:wholewell/ui/schedule/view_models/timetable_view_model.dart';
import 'package:wholewell/ui/schedule/widgets/timetable_screen.dart';

import '../../helpers/pump_app.dart';

/// Thứ hai 14/12/2026 07:00.
final _now = DateTime(2026, 12, 14, 7);
const _today = '2026-12-14';

const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.active,
);

IngredientDraft _line(
  String? nutrient,
  double amount, {
  String unit = 'mg',
  String form = NutrientForm.unknown,
  bool isCompound = false,
  String? freeName,
}) => IngredientDraft(
  nutrientId: nutrient,
  freeName: freeName,
  form: form,
  amountPerServing: amount,
  unit: unit,
  labelAmount: amount,
  labelUnit: unit,
  isCompound: isCompound,
  origin: IngredientOrigin.manual,
  confirmed: true,
);

typedef _Plan = ({String name, List<IngredientDraft> lines, int weekdays});

/// Mỗi sản phẩm một lịch 08:00, một khẩu phần; trả mã các sản phẩm.
Future<({AppBootstrap app, List<int> ids})> _setup(List<_Plan> plans, {bool schedules = true}) async {
  final app = testApp();
  await app.saveProfile(_profile);
  final ids = <int>[];
  for (final p in plans) {
    final id = await app.createProductWithIngredientsAndBox(
      name: p.name,
      countUnit: CountUnit.tablet,
      unitsPerServing: 1,
      ingredients: p.lines,
      initialBoxRemaining: 30,
    );
    if (schedules) await app.journal.addSchedule(id, 8 * 60, 1, validFrom: _today, weekdays: p.weekdays);
    ids.add(id);
  }
  return (app: app, ids: ids);
}

_Plan _plan(String name, List<IngredientDraft> lines, {int weekdays = allWeekdays}) =>
    (name: name, lines: lines, weekdays: weekdays);

final _zincPlans = [
  _plan('Viên kẽm', [_line('zinc', 25)]),
  _plan('Viên tổng hợp', [_line('zinc', 15), _line('vitB12', 25, unit: 'ug'), _line('magnesium', 200)]),
  _plan('B-complex', [_line('zinc', 5), _line('vitB12', 500, unit: 'ug')]),
  _plan('Creatine', [_line(null, 5, unit: 'g', freeName: 'Creatine')]),
];

OwnScheduleTotalsViewModel _vm(AppBootstrap app) {
  final vm = OwnScheduleTotalsViewModel(
    schedules: app.scheduleRepository,
    supplements: app.supplementRepository,
    settings: app.settingsRepository,
    pack: app.pack,
  );
  addTearDown(vm.dispose);
  return vm;
}

/// Dòng của một chất, và dòng một sản phẩm trong chất đó.
Finder _in(String key, String text) =>
    find.descendant(of: find.byKey(ValueKey('total-$key')), matching: find.text(text, findRichText: true));
Finder _product(String key, int id, String text) =>
    find.descendant(of: find.byKey(ValueKey('total-$key-$id')), matching: find.text(text));

const _newKeys = [
  'totalsTitle',
  'totalsTitleOf',
  'totalsRow',
  'totalsNote',
  'totalsNoteVaries',
  'totalsNoLimits',
  'totalsSection',
  'totalsAtLeast',
  'totalsUnknown',
  'totalsMaxDay',
  'totalsCounted',
  'totalsUnitFolicAcid',
  'totalsUnitRetinol',
  'totalsNoIngredients',
  'totalsLoadFailed',
];

void main() {
  /// Mở màn với [plans]; trả ViewModel và mã sản phẩm.
  Future<({AppBootstrap app, List<int> ids, OwnScheduleTotalsViewModel vm})> open(
    WidgetTester tester,
    List<_Plan> plans, {
    bool schedules = true,
    double textScale = 1,
  }) async {
    usePhoneViewport(tester, size: const Size(412, 1600));
    final s = (await tester.runAsync(() => _setup(plans, schedules: schedules)))!;
    final vm = _vm(s.app);
    await pumpApp(tester, s.app, ScheduleTotalsScreen(viewModel: vm), textScale: textScale);
    return (app: s.app, ids: s.ids, vm: vm);
  }

  testWidgets('chất vượt đứng đầu nhóm Các chất, số đỏ và nhãn Vượt; chạm mới thấy giới hạn và sản phẩm', (
    tester,
  ) async {
    await withClock(Clock.fixed(_now), () async {
      final s = await open(tester, _zincPlans);
      expect(find.text('Tổng các chất theo lịch'), findsOneWidget);
      expect(
        find.text('Theo lịch trong 7 ngày tới, không phải lượng đã uống. Chưa tính thức ăn.'),
        findsOneWidget,
        reason: 'mọi ngày như nhau thì không có câu về ngày nhiều nhất',
      );
      expect(find.textContaining('Vượt giới hạn an toàn'), findsNothing, reason: 'không tách nhóm riêng');
      expect(find.text('Các chất (3)'), findsOneWidget);
      expect(find.text('Không có mức khuyến nghị (1)'), findsOneWidget);

      expect(_in('zinc', '45 mg/ngày'), findsOneWidget);
      expect(_in('zinc', 'Vượt'), findsOneWidget);
      Color? color(String text) => tester.widget<Text>(find.text(text)).style?.color;
      final ds = tester.element(find.byType(ScheduleTotalsScreen)).dsColors;
      expect(color('45 mg/ngày'), ds.danger.text);
      expect(color('200 mg/ngày'), ds.textPrimary);
      for (final other in ['Magie', 'Vitamin B12']) {
        expect(tester.getTopLeft(find.text('Kẽm')).dy, lessThan(tester.getTopLeft(find.text(other)).dy));
      }

      // Chất vượt cũng gập như chất khác: mức vượt, sản phẩm, lời nhắc chỉ hiện khi mở.
      expect(find.textContaining('vượt 5', findRichText: true), findsNothing);
      expect(find.text('Viên kẽm'), findsNothing);
      expect(_in('zinc', 'Hỏi bác sĩ hoặc dược sĩ nếu cần.'), findsNothing);
      await tester.tap(find.text('Kẽm'));
      await tester.pumpAndSettle();
      expect(find.textContaining('vượt 5', findRichText: true), findsOneWidget);
      expect(_product('zinc', s.ids[0], '25\u00a0mg'), findsOneWidget);
      expect(_product('zinc', s.ids[1], '15\u00a0mg'), findsOneWidget);
      expect(_product('zinc', s.ids[2], '5\u00a0mg'), findsOneWidget);
      expect(_in('zinc', 'Hỏi bác sĩ hoặc dược sĩ nếu cần.'), findsOneWidget);
      expect(_in('zinc', 'Xem chi tiết'), findsOneWidget);

      // Đang gập: chỉ tên và tổng.
      expect(_in('magnesium', '200 mg/ngày'), findsOneWidget);
      expect(find.textContaining('Giới hạn 350'), findsNothing);
      await expectA11yGuidelines(tester);
      await tester.tap(find.text('Magie'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Giới hạn 350 mg/ngày · chỉ tính'), findsOneWidget);
      expect(_product('magnesium', s.ids[1], '200\u00a0mg'), findsOneWidget);
      expect(_in('magnesium', 'Hỏi bác sĩ hoặc dược sĩ nếu cần.'), findsNothing);
      await expectA11yGuidelines(tester);

      // Chất ghi theo tên: có sản phẩm, không có Chi tiết chất.
      expect(_in('free:creatine:g', '5 g/ngày'), findsOneWidget);
      await tester.tap(find.text('Creatine'));
      await tester.pumpAndSettle();
      expect(_product('free:creatine:g', s.ids[3], '5\u00a0g'), findsOneWidget);
      expect(_in('free:creatine:g', 'Xem chi tiết'), findsNothing);
    });
  });

  testWidgets('số từ 1000: chất theo tên và EPA + DHA ghi như các chất khác, không dấu ngăn hàng nghìn', (
    tester,
  ) async {
    await withClock(Clock.fixed(_now), () async {
      final s = await open(tester, [
        _plan('Dầu cá', [_line(null, 900, freeName: 'EPA'), _line(null, 600, freeName: 'DHA')]),
        _plan('Viên C', [_line('vitC', 1500), _line(null, 2000, freeName: 'Creatine')]),
      ]);
      expect(find.text('1500 mg/ngày'), findsNWidgets(2), reason: 'vitamin C và EPA + DHA');
      expect(find.text('2000 mg/ngày'), findsOneWidget);
      await tester.tap(find.text('EPA + DHA'));
      await tester.pumpAndSettle();
      expect(find.text('Dầu cá'), findsOneWidget);
      expect(find.text('1500\u00a0mg'), findsOneWidget);
      expect(find.textContaining(RegExp(r'\d\.\d{3}')), findsNothing);
      expect(s.ids, hasLength(2));
    });
  });

  testWidgets('folate: lượng theo µg DFE, phần tính vào giới hạn theo axit folic ở tổng và từng sản phẩm', (
    tester,
  ) async {
    await withClock(Clock.fixed(_now), () async {
      final s = await open(tester, [
        _plan('Viên A', [_line('folicAcid', 400, unit: 'ug')]),
        _plan('Viên B', [
          _line('folicAcid', 200, unit: 'ug'),
          _line('vitA', 1500, unit: 'ugRae', form: NutrientForm.betaCarotene),
        ]),
      ]);
      expect(_in('folate', '1020 µg DFE/ngày'), findsOneWidget);
      await tester.tap(find.text('Folate'));
      await tester.pumpAndSettle();
      expect(find.textContaining('600\u00a0µg axit folic tính vào giới hạn · Giới hạn 1000 µg/ngày'), findsOneWidget);
      expect(_product('folate', s.ids[0], '680\u00a0µg DFE'), findsOneWidget);
      expect(_product('folate', s.ids[0], '400\u00a0µg axit folic'), findsOneWidget);
      expect(_product('folate', s.ids[1], '200\u00a0µg axit folic'), findsOneWidget);
      await tester.tap(find.text('Vitamin A'));
      await tester.pumpAndSettle();
      expect(_product('vitA', s.ids[1], '0\u00a0µg retinol'), findsOneWidget);
      await expectA11yGuidelines(tester);
    });
  });

  testWidgets('lịch theo thứ: có câu về ngày nhiều nhất; hợp chất chưa rõ dạng: "Ít nhất", "Chưa rõ lượng"', (
    tester,
  ) async {
    await withClock(Clock.fixed(_now), () async {
      final s = await open(tester, [
        _plan('Viên sắt', [_line('iron', 14)], weekdays: 0x15),
        _plan('Magie A', [_line('magnesium', 100)]),
        _plan('Magie B', [_line('magnesium', 200, isCompound: true)]),
      ]);
      expect(find.textContaining('Ngày nào lịch khác nhau thì lấy ngày nhiều nhất.'), findsOneWidget);
      await tester.tap(find.text('Sắt'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ngày nhiều nhất · Giới hạn 45'), findsOneWidget);
      expect(_in('magnesium', 'Ít nhất 100 mg/ngày'), findsOneWidget);
      await tester.tap(find.text('Magie'));
      await tester.pumpAndSettle();
      expect(_product('magnesium', s.ids[2], 'Chưa rõ lượng'), findsOneWidget);
      expect(_product('magnesium', s.ids[2], '200\u00a0mg tính vào giới hạn'), findsOneWidget);
    });
  });

  testWidgets('chữ 200%: không tràn, tổng xuống dưới tên', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      await open(tester, _zincPlans, textScale: 2);
      expect(
        tester.getTopLeft(_in('zinc', '45 mg/ngày')).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(_in('zinc', 'Kẽm')).dy),
      );
      await tester.tap(find.text('Kẽm'));
      await tester.pumpAndSettle();
      expect(find.textContaining('vượt 5', findRichText: true), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('trống: chưa có giờ uống; có giờ nhưng sản phẩm chưa có thành phần', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      await open(tester, _zincPlans, schedules: false);
      expect(find.text('Chưa có giờ uống nào.'), findsOneWidget);
      await open(tester, [_plan('Chưa nhập', const [])]);
      expect(find.text('Các sản phẩm trong lịch chưa có thành phần.'), findsOneWidget);
    });
  });

  testWidgets('sản phẩm lưu trữ, lịch tạm dừng quá 7 ngày, thời gian biểu tắt: chất rời màn', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      final s = await open(tester, _zincPlans);
      expect(s.vm.totals.count, 4);
      // Ghi rồi đọc lại bằng tác vụ thật.
      Future<void> write(Future<void> Function() body) async {
        await tester.runAsync(() async {
          await body();
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await tester.pumpAndSettle();
      }

      await write(() => s.app.journal.archiveProduct(s.ids[3]));
      expect(s.vm.totals.noTarget, isEmpty);

      await write(() async {
        final all = await s.app.journal.schedulesOn(_today);
        final edits = pauseEdits(
          [
            for (final x in all)
              if (x.productId == s.ids[1]) x,
          ],
          resumeDay: '2026-12-30',
          today: _today,
        );
        await s.app.scheduleRepository.applyEdits(edits, today: _today).ok;
      });
      expect(find.text('Magie'), findsNothing);
      expect(find.text('30 mg/ngày'), findsOneWidget, reason: 'kẽm còn hai sản phẩm');

      await write(() => s.app.scheduleRepository.setSetEnabled(defaultScheduleSetId, false, today: _today).ok);
      expect(find.text('Chưa có giờ uống nào.'), findsOneWidget);
    });
  });

  testWidgets('Thời gian biểu: dòng mở màn có số chất; không có lịch thì không có dòng', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      Future<TimetableViewModel> timetable({required bool schedules}) async {
        final s = (await tester.runAsync(() => _setup(_zincPlans, schedules: schedules)))!;
        final vm = TimetableViewModel(
          schedules: s.app.scheduleRepository,
          supplements: s.app.supplementRepository,
          settings: s.app.settingsRepository,
          pack: s.app.pack,
        );
        addTearDown(vm.dispose);
        await pumpApp(tester, s.app, TimetableScreen(viewModel: vm));
        return vm;
      }

      expect((await timetable(schedules: false)).nutrientCount, 0);
      expect(find.textContaining('Tổng các chất theo lịch'), findsNothing);
      expect((await timetable(schedules: true)).nutrientCount, 4);
      await tester.scrollUntilVisible(find.text('Tổng các chất theo lịch (4)'), 200);
      expect(find.text('Tổng các chất theo lịch (4)'), findsOneWidget);
    });
  });

  test('chuỗi mới chỉ liệt kê: không so mức khuyến nghị, không khuyên thêm, bớt hay đổi sản phẩm', () {
    final arb = jsonDecode(File('lib/l10n/app_vi.arb').readAsStringSync()) as Map<String, dynamic>;
    expect(arb.keys.where((k) => k.startsWith('totals')), _newKeys);
    for (final key in _newKeys) {
      final text = (arb[key] as String).toLowerCase();
      for (final word in const ['khuyến nghị', 'ngừng', 'giảm', 'thêm', 'đổi', 'bỏ', 'nên', 'thiếu', 'đủ']) {
        expect(text.contains(word), isFalse, reason: '$key: "$text" có "$word"');
      }
    }
  });
}
