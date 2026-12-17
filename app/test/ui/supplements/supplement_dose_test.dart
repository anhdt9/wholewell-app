// Ghi bổ sung và Sửa lần uống (PR 6.7d): ViewModel và màn, dùng bản giả repository. Luồng thật (ghi, phản hồi giới hạn
// an toàn, hộp hết hạn) nằm ở test/label_scan_inventory_test.dart, test/schedule_reminders_test.dart.
import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/supplements/view_models/supplement_dose_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/supplement_dose_screen.dart';

import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../helpers/pump_app.dart';

const _zinc = Product(4, 'Kẽm 15', CountUnit.tablet, 1);

const _ingredient = ProductIngredient(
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

final _now = DateTime(2026, 11, 29, 9, 30);

({SupplementDoseViewModel vm, FakeSupplementDoseRepository doses, FakeJournalDayRepository journal}) _make({
  int? productId,
  DoseEntry? existing,
  bool withIngredients = false,
  DateTime? viewedDay,
}) {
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
    ingredients: withIngredients
        ? const {
            4: [_ingredient],
          }
        : const {},
  ))..setDetail(const ProductDetail(product: _zinc, ingredients: [_ingredient], boxes: []));
  final doses = FakeSupplementDoseRepository();
  final journal = FakeJournalDayRepository();
  final vm = SupplementDoseViewModel(
    supplements: supplements,
    doses: doses,
    journalDay: journal,
    viewedDay: InMemoryViewedDayRepository(initialDay: viewedDay ?? DateTime(2026, 11, 28)),
    schedules: FakeScheduleRepository(),
    settings: FakeSettingsRepository(),
    pack: testPack,
    initialProductId: productId,
    existing: existing,
  );
  addTearDown(vm.dispose);
  return (vm: vm, doses: doses, journal: journal);
}

DoseEntry _oneOffDose() => DoseEntry(
  id: 9,
  at: DateTime(2026, 11, 27, 21, 15),
  day: '2026-11-27',
  productId: null,
  name: 'Vitamin D giọt',
  kind: DoseKind.oneOff,
  servings: 1,
  packVersion: 'test',
  lines: const [
    IntakeLine(
      nutrientId: 'vitD',
      source: IntakeSource.supplement,
      labelAmount: 1000,
      labelUnit: 'iu',
      amounts: {'vitD': 25},
    ),
  ],
  deductions: const [],
);

void main() {
  test(
    'ghi theo sản phẩm: ngày đang xem, giờ đã chọn, dòng chất theo số khẩu phần; số khẩu phần ≤ 0 báo lỗi',
    () async {
      await withClock(Clock.fixed(_now), () async {
        final (:vm, :doses, journal: _) = _make(productId: 4);
        expect(vm.choosing, isFalse);
        expect(vm.product?.product.name, 'Kẽm 15');
        expect(vm.minutes, 9 * 60 + 30);
        expect(vm.validate('0'), DoseInputError.amountInvalid);

        vm.setMinutes(8 * 60);
        await vm.save.execute((amountText: '2', name: '', expired: ExpiredBoxChoice.ask));
        final call = doses.manual.single;
        expect((call.doseId, call.productId, call.name, call.servings), (null, 4, 'Kẽm 15', 2.0));
        expect(call.at, DateTime(2026, 11, 28, 8));
        expect(call.lines.single.amounts['zinc'], 30);
      });
    },
  );

  test('mở từ nút Ghi: chọn sản phẩm hoặc ghi một lần; ghi một lần cần ít nhất một chất', () async {
    await withClock(Clock.fixed(_now), () async {
      final (:vm, :doses, journal: _) = _make();
      expect(vm.choosing, isTrue);
      expect(vm.products.single.product.name, 'Kẽm 15');

      vm.startOneOff();
      expect(vm.choosing, isFalse);
      expect(vm.validate(''), DoseInputError.noLines);
      vm.addLine('vitC');
      expect(vm.validate(''), DoseInputError.noLines, reason: 'ô trống là bỏ chất đó');
      vm.updateLine(vm.lines.single, (l) => l.amountText = '500');
      expect(vm.validate(''), isNull);
      // Dòng thứ hai gõ lượng sai: báo lỗi dòng đó thay vì lặng lẽ chỉ lưu dòng đầu.
      vm.addLine('zinc');
      for (final bad in ['0', '-1', 'abc']) {
        vm.updateLine(vm.lines.last, (l) => l.amountText = bad);
        expect(vm.validate(''), DoseInputError.lineAmountInvalid, reason: bad);
        expect([for (final l in vm.lines) vm.lineAmountInvalid(l)], [false, true], reason: bad);
      }
      vm.updateLine(vm.lines.last, (l) => l.amountText = ' ');
      expect(vm.validate(''), isNull, reason: 'xóa trắng ô thì bỏ dòng đó, lưu dòng còn lại');
      vm.updateLine(vm.lines.last, (l) => l.amountText = '');

      await vm.save.execute((amountText: '', name: ' ', expired: ExpiredBoxChoice.ask));
      final call = doses.manual.single;
      expect((call.productId, call.name, call.lines.single.nutrientId), (null, 'Bổ sung', 'vitC'));
    });
  });

  test('sửa lần ghi một lần: dòng chất, IU, giờ cũ; lưu giữ ngày cũ; xóa lần uống', () async {
    final (:vm, :doses, :journal) = _make(existing: _oneOffDose());
    expect(vm.isEditing, isTrue);
    expect(vm.oneOff, isTrue);
    expect(vm.minutes, 21 * 60 + 15);
    final line = vm.lines.single;
    expect((line.nutrientId, line.amountText, line.iu), ('vitD', '1000', true));

    await vm.save.execute((amountText: '', name: 'Vitamin D giọt', expired: ExpiredBoxChoice.ask));
    expect(doses.manual.single.doseId, 9);
    expect(doses.manual.single.at, DateTime(2026, 11, 27, 21, 15));

    await vm.delete.execute();
    expect(journal.deleted, ['dose:9']);
    await vm.undoFor(2)();
    await pumpEventQueue();
    expect(journal.deleted, ['dose:9', 'dose:2']);
  });

  testWidgets('màn: bước chọn sản phẩm, ghi một lần chưa có chất báo; hộp hết hạn hỏi rồi ghi lại với lựa chọn', (
    tester,
  ) async {
    final (:vm, :doses, journal: _) = _make();
    await pumpScreen(tester, SupplementDoseScreen(viewModel: vm));
    expect(find.text('Chọn sản phẩm'), findsOneWidget);
    expect(find.text('Còn 30\u00a0viên'), findsOneWidget);

    await tester.tap(find.text('Ghi một lần (không lưu vào Kho)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu').last);
    await tester.pumpAndSettle();
    expect(find.text('Nhập ít nhất một chất.'), findsOneWidget);

    final picked = _make(productId: 4);
    picked.doses.outcomes.add(const Result.ok(DoseNeedsExpiredChoice()));
    await pumpScreen(tester, SupplementDoseScreen(viewModel: picked.vm));
    expect(find.text('Kẽm 15'), findsOneWidget);
    await tester.tap(find.text('Lưu').last);
    await tester.pumpAndSettle();
    expect(find.text('Trừ vào hộp đã hết hạn?'), findsOneWidget);
    await tester.tap(find.text('Không trừ'));
    await tester.pumpAndSettle();
    expect(picked.doses.manual.map((c) => c.expiredBoxes), [ExpiredBoxChoice.ask, ExpiredBoxChoice.skip]);
    expect(doses.manual, isEmpty);
  });

  testWidgets('màn ghi một lần: dòng chất gõ lượng sai thì báo dưới ô đó, không lưu; sửa đúng thì lỗi hết và lưu đủ '
      'hai chất', (tester) async {
    final (:vm, :doses, journal: _) = _make();
    await pumpScreen(tester, SupplementDoseScreen(viewModel: vm));
    await tester.tap(find.text('Ghi một lần (không lưu vào Kho)'));
    await tester.pumpAndSettle();
    expect(
      find.text('Nhập đúng lượng trong một lần dùng, theo nhãn. Để trống ô lượng thì bỏ chất đó.'),
      findsOneWidget,
    );
    vm
      ..addLine('vitC')
      ..addLine('zinc');
    await tester.pumpAndSettle();
    final fields = find.widgetWithText(TextFormField, 'Lượng');
    await tester.enterText(fields.first, '500');
    await tester.enterText(fields.last, '0');
    await tester.tap(find.text('Lưu').last);
    await tester.pumpAndSettle();
    expect(find.text('Nhập lượng lớn hơn 0.'), findsOneWidget);
    expect(doses.manual, isEmpty, reason: 'không lặng lẽ lưu mỗi vitamin C');

    await tester.enterText(fields.last, '15');
    await tester.pumpAndSettle();
    expect(find.text('Nhập lượng lớn hơn 0.'), findsNothing);
    await tester.tap(find.text('Lưu').last);
    await tester.pumpAndSettle();
    expect([for (final l in doses.manual.single.lines) l.nutrientId], ['vitC', 'zinc']);
  });

  testWidgets('màn: ghi cho ngày khác hôm nay thì cả bước chọn và biểu mẫu ghi rõ ngày; hôm nay và sửa thì không', (
    tester,
  ) async {
    await withClock(Clock.fixed(_now), () async {
      const line = 'Ghi cho hôm qua, thứ bảy 28/11';

      await pumpScreen(tester, SupplementDoseScreen(viewModel: _make().vm));
      expect(find.text(line), findsOneWidget, reason: 'bước chọn sản phẩm: ghi nhanh cũng vào ngày đó');

      await pumpScreen(tester, SupplementDoseScreen(viewModel: _make(productId: 4).vm));
      expect(find.text(line), findsOneWidget);

      await pumpScreen(tester, SupplementDoseScreen(viewModel: _make(productId: 4, viewedDay: _now).vm));
      expect(find.textContaining('Ghi cho'), findsNothing);

      expect(_make(existing: _oneOffDose()).vm.loggingDay, isNull, reason: 'sửa lần uống: giữ ngày của lần đó');
    });
  });

  testWidgets(
    'màn: ghi cho ngày chưa tới, đổi sang giờ chưa tới thì báo dưới ô Giờ uống và không ghi (rà soát UX 04/12, mục 5)',
    (tester) async {
      // Hôm nay thì giờ chưa tới là đặt nhắc một lần (đặc tả planner, đợt 2); ngày khác thì vẫn là lỗi.
      await withClock(Clock.fixed(DateTime(2026, 11, 28, 9)), () async {
        final (:vm, :doses, journal: _) = _make(productId: 4, viewedDay: DateTime(2026, 11, 29));
        await pumpScreen(tester, SupplementDoseScreen(viewModel: vm));

        await tester.tap(find.text('Giờ uống'));
        await tester.pumpAndSettle();
        await typePickedTime(tester, 23, 0);
        expect(find.text('Giờ này chưa tới.'), findsOneWidget);
        await tester.tap(find.text('Lưu').last);
        await tester.pumpAndSettle();
        expect(doses.manual, isEmpty);
      });
    },
  );

  testWidgets('màn: Kho trống thì bước chọn có Thêm sản phẩm (rà soát UX 04/12, mục 14)', (tester) async {
    final vm = SupplementDoseViewModel(
      supplements: FakeSupplementRepository((products: const [], ingredients: const {})),
      doses: FakeSupplementDoseRepository(),
      journalDay: FakeJournalDayRepository(),
      viewedDay: InMemoryViewedDayRepository(initialDay: _now),
      schedules: FakeScheduleRepository(),
      settings: FakeSettingsRepository(),
      pack: testPack,
    );
    addTearDown(vm.dispose);
    await pumpScreen(tester, SupplementDoseScreen(viewModel: vm));
    expect(find.text('Chưa có sản phẩm nào trong Kho.'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Thêm sản phẩm'), findsOneWidget);
    expect(find.text('Ghi một lần (không lưu vào Kho)'), findsOneWidget);
  });

  test('ô chọn chất ghi một lần có Chất xơ (đặc tả fiber), không có đạm, béo, carb', () {
    final ids = [for (final d in _make().vm.oneOffOptions) d.id];
    expect(ids, contains('fiber'));
    expect(ids, isNot(anyOf(contains('protein'), contains('fat'), contains('carbohydrate'))));
  });
  group('ghi nhanh (đặc tả supplement-quick-log)', () {
    test(
      'không có thành phần thì không ghi nhanh được; có thì ghi 1 khẩu phần, giờ hiện tại của ngày đang xem',
      () async {
        await withClock(Clock.fixed(_now), () async {
          expect(_make().vm.canQuickLog(4), isFalse);
          final (:vm, :doses, journal: _) = _make(withIngredients: true);
          expect(vm.canQuickLog(4), isTrue);

          await vm.quickLog.execute((productId: 4, expired: ExpiredBoxChoice.ask));
          final call = doses.manual.single;
          expect((call.doseId, call.productId, call.name, call.servings), (null, 4, 'Kẽm 15', 1.0));
          expect(call.at, DateTime(2026, 11, 28, 9, 30), reason: 'ngày đang xem 28/11, giờ hiện tại 9:30');
          expect(call.lines.single.amounts['zinc'], 15);
          expect(call.expiredBoxes, ExpiredBoxChoice.ask);
          expect(vm.quickLog.result, isA<Ok<DoseLogOutcome>>());

          vm.quickLog.clearResult();
          await vm.quickLog.execute((productId: 4, expired: ExpiredBoxChoice.deduct));
          expect(doses.manual.last.expiredBoxes, ExpiredBoxChoice.deduct);
        });
      },
    );

    test('sản phẩm không còn trong danh sách: lỗi, không ghi', () async {
      final (:vm, :doses, journal: _) = _make(withIngredients: true);
      await vm.quickLog.execute((productId: 99, expired: ExpiredBoxChoice.ask));
      expect(vm.quickLog.result, isA<Err<DoseLogOutcome>>());
      expect(doses.manual, isEmpty);
    });

    testWidgets('màn: nút Ghi thay mũi tên; chạm hai lần nhanh chỉ ghi một lần, nút có vòng xoay khi đang ghi', (
      tester,
    ) async {
      final (:vm, :doses, journal: _) = _make(withIngredients: true);
      final gate = Completer<void>();
      doses.gate = gate.future;
      await pumpScreen(tester, SupplementDoseScreen(viewModel: vm));
      expect(find.byIcon(AppIcons.chevronRight), findsOneWidget, reason: 'chỉ còn ở lối Ghi một lần');
      final button = find.widgetWithText(FilledButton, 'Ghi');
      expect(tester.getSize(button).height, greaterThanOrEqualTo(AppSize.minTarget));

      await tester.tap(button);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      await tester.tap(button, warnIfMissed: false);
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();
      expect(doses.manual, hasLength(1));
    });

    testWidgets('màn: lỗi ghi báo "Chưa lưu được", ở lại màn chọn', (tester) async {
      final (:vm, :doses, journal: _) = _make(withIngredients: true);
      doses.outcomes.add(const Result.error(FormatException('lỗi')));
      await pumpScreen(tester, SupplementDoseScreen(viewModel: vm));
      await tester.tap(find.widgetWithText(FilledButton, 'Ghi'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa lưu được. Thử lại'), findsOneWidget);
      expect(find.text('Chọn sản phẩm'), findsOneWidget);
    });

    testWidgets('màn: chạm tên sản phẩm có nút Ghi vẫn mở màn nhập', (tester) async {
      final (:vm, :doses, journal: _) = _make(withIngredients: true);
      await pumpScreen(tester, SupplementDoseScreen(viewModel: vm));
      await tester.tap(find.text('Kẽm 15'));
      await tester.pumpAndSettle();
      expect(vm.choosing, isFalse);
      expect(doses.manual, isEmpty);
    });
  });
}
