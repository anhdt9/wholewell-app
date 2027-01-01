// Thời gian biểu uống (docs/design/planner.md, đợt 1): màn Thời gian biểu, màn một giờ, bảng tạm dừng, thẻ ở tab Bổ
// sung và mục Lịch của Chi tiết sản phẩm, dùng bản giả repository. Tiêu chí đạt với dữ liệu thật ở
// test/planner_timetable_test.dart.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart'
    show ActivityLevel, Profile, ReferencePack, Sex, UlFlag, UlFlagKind, UlScope;
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:wholewell/data/repositories/schedule_repository.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/supplement_repository.dart';
import 'package:wholewell/routing/app_router.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/common/ul_warning_sheet.dart';
import 'package:wholewell/ui/schedule/view_models/timetable_view_model.dart';
import 'package:wholewell/ui/schedule/widgets/edit_schedule_screen.dart';
import 'package:wholewell/ui/schedule/widgets/timetable_screen.dart';
import 'package:wholewell/ui/supplements/view_models/product_detail_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/supplements_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/product_detail_screen.dart';
import 'package:wholewell/ui/supplements/widgets/supplements_screen.dart';

import '../../../testing/fakes/fake_dsld_repository.dart';
import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

import 'package:go_router/go_router.dart';
import 'package:wholewell/ui/me/view_models/notification_settings_view_model.dart';
import 'package:wholewell/ui/me/widgets/notification_settings_screen.dart';

const _a = Product(4, 'Sản phẩm A', CountUnit.tablet, 1);
const _b = Product(5, 'Sản phẩm B', CountUnit.tablet, 1);
const _c = Product(6, 'Sản phẩm C', CountUnit.sachet, 1);

const _profile = Profile(
  ageYears: 35,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.lowActive,
);

const _settings = SettingsData(profile: _profile, dayTimes: DayTimesSettings(dayTimesConfirmed: true));

ProductSummary _summary(Product p) => ProductSummary(
  product: p,
  validRemaining: 30,
  expiredRemaining: 0,
  nearestExpiryMonth: null,
  estimatedDaysLeft: null,
  isLowStock: false,
);

ProductIngredient _vitD(Product p, double ug) => ProductIngredient(
  id: p.id,
  productId: p.id,
  nutrientId: 'vitD',
  freeName: null,
  form: 'unknown',
  amountPerServing: ug,
  unit: 'ug',
  labelAmount: ug,
  labelUnit: 'ug',
  isCompound: false,
  origin: IngredientOrigin.manual,
  confirmed: true,
);

String get _today => dayKey(clock.now());

String _daysAhead(int days) {
  final t = clock.now();
  return dayKey(DateTime(t.year, t.month, t.day + days));
}

/// [resumes]: lịch từng chạy rồi nghỉ (tạm dừng), như `schedulesFrom` của CSDL đánh dấu.
Schedule _s(
  int id,
  Product p,
  int time, {
  double servings = 1,
  String from = '2026-11-01',
  String? to,
  bool resumes = false,
}) => Schedule(id, p.id, time, servings, from, to, afterBreak: resumes);

class _Fakes {
  _Fakes({
    List<Schedule> schedules = const [],
    List<Product> products = const [_a, _b, _c],
    Map<int, List<ProductIngredient>> ingredients = const {},
    SettingsData settings = _settings,
  }) : supplements = FakeSupplementRepository((
         products: [for (final p in products) _summary(p)],
         ingredients: ingredients,
       )),
       settingsRepo = FakeSettingsRepository(settings) {
    this.schedules
      ..setDay(_today, (
        schedules: [
          for (final s in schedules)
            if (s.validFrom.compareTo(_today) <= 0) s,
        ],
        occurrences: const [],
      ))
      ..setFrom(_today, schedules);
  }

  final schedules = FakeScheduleRepository();
  final FakeSupplementRepository supplements;
  final FakeSettingsRepository settingsRepo;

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

  TimeSlotViewModel slot([int? time, int weekdays = allWeekdays]) {
    final vm = TimeSlotViewModel(
      schedules: schedules,
      supplements: supplements,
      settings: settingsRepo,
      pack: testPack,
      originalTime: time,
      originalWeekdays: weekdays,
    );
    addTearDown(vm.dispose);
    return vm;
  }

  ProductDetailViewModel detail(Product p) {
    supplements.setDetail(ProductDetail(product: p, ingredients: const [], boxes: const []));
    final vm = ProductDetailViewModel(
      productId: p.id,
      supplements: supplements,
      schedules: schedules,
      settings: settingsRepo,
      dsld: FakeDsldRepository(const {}),
      pack: testPack,
    );
    addTearDown(vm.dispose);
    return vm;
  }

  SupplementsViewModel tab() {
    final vm = SupplementsViewModel(
      supplements: supplements,
      schedules: schedules,
      settings: settingsRepo,
      journalDay: FakeJournalDayRepository(),
      pack: testPack,
    );
    addTearDown(vm.dispose);
    return vm;
  }
}

int _row(TimeSlotViewModel vm, Product p) => vm.rows.indexWhere((r) => r.product.id == p.id);

Future<void> _openTimetable(WidgetTester tester, _Fakes f) async {
  usePhoneViewport(tester, size: const Size(400, 1400));
  await _pumpTimetable(tester, f);
}

/// Màn Thời gian biểu trong GoRouter, kèm route Thêm giờ thật của app (đọc bản giả của [f] qua provider).
Future<void> _pumpTimetable(
  WidgetTester tester,
  _Fakes f, {
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  GoRoute? reminders,
}) => pumpRoutedScreen(
  tester,
  path: AppRoutes.timetable,
  home: TimetableScreen(viewModel: f.timetable()),
  children: [timeSlotRoute()],
  // Lưu giờ mà chưa bật nhắc giờ thì mời bật: chọn "Để sau".
  otherRoutes: [reminders ?? autoCloseRoute(Uri.parse(AppRoutes.remindersFirstSetup).path, result: false)],
  providers: [
    Provider<ScheduleRepository>.value(value: f.schedules),
    Provider<SupplementRepository>.value(value: f.supplements),
    Provider<SettingsRepository>.value(value: f.settingsRepo),
    Provider<ReferencePack>.value(value: testPack),
  ],
  brightness: brightness,
  textScale: textScale,
);

Finder _tile(String title) => find.widgetWithText(CheckboxRow, title);

bool _saveEnabled(WidgetTester tester) =>
    tester.widget<TextButton>(find.widgetWithText(TextButton, 'Lưu')).onPressed != null;

void main() {
  group('màn một giờ (ViewModel)', () {
    test('giờ mới: bữa đầu tiên chưa có lịch; chưa tích thì chưa lưu được; tích nhiều sản phẩm lưu một lần', () async {
      final f = _Fakes(schedules: [_s(1, _a, 420)]);
      final vm = f.slot();
      expect(vm.timeOfDay, const DayTimesSettings().lunch);
      expect(vm.canSave, isFalse);
      expect(vm.hasChanges, isFalse);

      vm.setTimeOfDay(480);
      vm.setTicked(_row(vm, _a), true);
      vm.setTicked(_row(vm, _b), true);
      vm.setServings(_row(vm, _b), 2);
      expect(vm.canSave, isTrue);
      await vm.save.execute();
      expect(f.schedules.calls, ['apply:start:4:480:1.0:$_today|start:5:480:2.0:$_today']);
    });

    test('sửa giờ: sản phẩm đang uống đứng trước và đã tích; bỏ, sửa lượng, đổi giờ cả nhóm', () {
      final vm = _Fakes(schedules: [_s(1, _b, 420), _s(2, _c, 420)]).slot(420);
      expect([for (final r in vm.rows) r.product.id], [5, 6, 4]);
      expect([vm.isTicked(0), vm.isTicked(1), vm.isTicked(2)], [true, true, false]);
      expect(vm.hasChanges, isFalse);
      expect(vm.edits(), isEmpty);

      vm.setTicked(1, false);
      vm.setServings(0, 3);
      expect([for (final e in vm.edits()) '$e'], ['revise:1:420:3.0', 'stop:2']);

      vm.setTicked(1, true);
      vm.setServings(0, 1);
      vm.setTimeOfDay(540);
      expect([for (final e in vm.edits()) '$e'], ['revise:1:540:1.0', 'revise:2:540:1.0']);

      vm.setTicked(0, false);
      vm.setTicked(1, false);
      expect(vm.removesAll, isTrue);
      expect(vm.canSave, isTrue);
      expect(vm.existingCount, 2);
    });

    test('báo gộp giờ, uống hai lần và sản phẩm đang tạm dừng', () {
      final vm = _Fakes(
        schedules: [
          _s(1, _a, 420),
          _s(2, _a, 480),
          _s(3, _b, 480, from: _daysAhead(7), resumes: true),
        ],
      ).slot(420);
      expect(vm.mergesIntoSlot, isFalse);
      expect(vm.duplicateAt(0), isNull);

      vm.setTimeOfDay(480);
      expect(vm.mergesIntoSlot, isTrue);
      expect(vm.duplicateAt(0)!.id, 2);

      final b = _row(vm, _b);
      expect(vm.pausedResumeDay(b), isNull, reason: 'chưa tích');
      vm.setTicked(b, true);
      expect(vm.pausedResumeDay(b), _daysAhead(7));
      expect(vm.duplicateAt(b), isNull, reason: 'lịch tạm dừng không tính là uống hai lần');
    });

    test('giới hạn an toàn: chỉ chất của sản phẩm đang tích; xét cả ngày sản phẩm tạm dừng uống lại', () {
      final f = _Fakes(
        schedules: [_s(1, _b, 480, from: _daysAhead(7), resumes: true)],
        ingredients: {
          _a.id: [_vitD(_a, 60)],
          _b.id: [_vitD(_b, 60)],
        },
      );
      final vm = f.slot();
      vm.setTicked(_row(vm, _c), true);
      expect(vm.ulFlags(), isEmpty, reason: 'sản phẩm không chứa chất nào vượt');
      vm.setTicked(_row(vm, _a), true);
      expect(vm.ulFlags().single.nutrientId, 'vitD', reason: '60 µg hôm nay, 120 µg khi sản phẩm B uống lại');
    });
  });

  group('màn một giờ theo thứ (ViewModel, đặc tả slot-weekly)', () {
    /// Thứ 2, 4, 6 (bit 0, 2, 4).
    const mwf = 1 | 4 | 16;
    Schedule weekly(int id, Product p, int time, int mask) =>
        Schedule(id, p.id, time, 1, '2026-11-01', null, weekdays: mask);

    test('Theo thứ: chưa chọn thứ thì chưa lưu được; lưu ghi đúng thứ; đủ 7 thứ là mỗi ngày', () async {
      final f = _Fakes();
      final vm = f.slot();
      vm.setTicked(_row(vm, _a), true);
      vm.setTicked(_row(vm, _b), true);
      vm.setTimeOfDay(480);
      expect((vm.weekly, vm.canSave, vm.effectiveWeekdays), (false, true, allWeekdays));

      vm.setWeekly(true);
      expect((vm.weekdaysMissing, vm.canSave, vm.hasChanges), (true, false, true));
      for (final i in [0, 2, 4]) {
        vm.toggleWeekday(i);
      }
      expect((vm.weekdaysMissing, vm.canSave, vm.effectiveWeekdays), (false, true, mwf));
      await vm.save.execute();
      expect(f.schedules.calls, ['apply:start:4:480:1.0:$_today:w$mwf|start:5:480:1.0:$_today:w$mwf']);

      for (final i in [1, 3, 5, 6]) {
        vm.toggleWeekday(i);
      }
      expect(vm.effectiveWeekdays, allWeekdays);
    });

    test('sửa giờ theo thứ: chỉ lịch đúng giờ và đúng thứ; đổi lượng giữ thứ; đổi thứ ghi thứ mới', () {
      final vm = _Fakes(
        schedules: [
          _s(1, _a, 420), // cùng giờ nhưng mỗi ngày
          weekly(2, _b, 420, mwf),
          weekly(3, _c, 420, mwf),
          weekly(4, _a, 420, 2 | 8), // cùng giờ, thứ khác
        ],
      ).slot(420, mwf);
      expect([for (final r in vm.rows.where((r) => r.existing != null)) r.product.id], [5, 6]);
      expect((vm.weekly, vm.weekdays, vm.effectiveWeekdays, vm.isEdit), (true, mwf, mwf, true));
      expect(vm.hasChanges, isFalse);
      expect(vm.edits(), isEmpty);

      vm.setServings(0, 3);
      expect([for (final e in vm.edits()) '$e'], ['revise:2:420:3.0']);
      vm.setServings(0, 1);

      vm.toggleWeekday(1); // thêm thứ 3
      expect(vm.hasChanges, isTrue);
      expect([for (final e in vm.edits()) '$e'], ['revise:2:420:1.0:w${mwf | 2}', 'revise:3:420:1.0:w${mwf | 2}']);

      vm
        ..setWeekly(false)
        ..toggleWeekday(3);
      expect(vm.effectiveWeekdays, allWeekdays);
      expect([for (final e in vm.edits()) '$e'], ['revise:2:420:1.0:w127', 'revise:3:420:1.0:w127']);
    });

    test('báo gộp giờ theo đúng thứ; uống hai lần khi các thứ trùng nhau', () {
      final vm = _Fakes(schedules: [weekly(1, _a, 480, mwf), _s(2, _b, 480)]).slot();
      vm.setTimeOfDay(480);
      final a = _row(vm, _a);
      vm.setTicked(a, true);
      expect(vm.mergesIntoSlot, isTrue, reason: 'mỗi ngày lúc 08:00 đã có lịch của sản phẩm B');
      expect(vm.duplicateAt(a)!.id, 1, reason: 'thứ 2, 4, 6 trùng với mỗi ngày');

      vm
        ..setWeekly(true)
        ..toggleWeekday(1); // chỉ thứ 3
      expect(vm.mergesIntoSlot, isFalse, reason: 'chưa có giờ 08:00 vào thứ 3');
      expect(vm.duplicateAt(a), isNull, reason: 'thứ 3 không trùng thứ 2, 4, 6');

      vm.toggleWeekday(0); // thứ 2 và thứ 3
      expect(vm.duplicateAt(a)!.id, 1);
      vm
        ..toggleWeekday(1)
        ..toggleWeekday(2)
        ..toggleWeekday(4); // đúng thứ 2, 4, 6
      expect(vm.mergesIntoSlot, isTrue);
    });

    test('giới hạn an toàn theo thứ: ghi đúng thứ bị vượt', () {
      withClock(Clock.fixed(DateTime(2026, 12, 7, 10)), () {
        // Sản phẩm B (60 µg vitamin D) uống thứ 3, 5. Thêm A (60 µg) vào thứ 2, 3: thứ 3 cộng 120 µg, vượt 100 µg.
        final f = _Fakes(
          schedules: [weekly(1, _b, 480, 2 | 8)],
          ingredients: {
            _a.id: [_vitD(_a, 60)],
            _b.id: [_vitD(_b, 60)],
          },
        );
        final vm = f.slot()
          ..setTimeOfDay(540)
          ..setWeekly(true)
          ..toggleWeekday(0)
          ..toggleWeekday(1);
        vm.setTicked(_row(vm, _a), true);
        final report = vm.ulReport();
        expect(report, hasLength(1));
        expect((report.single.flag.nutrientId, report.single.weekdays), ('vitD', 2), reason: 'chỉ thứ 3 (bit 1)');
        expect(vm.ulFlags().single.nutrientId, 'vitD');

        vm.toggleWeekday(1); // chỉ thứ 2
        expect(vm.ulReport(), isEmpty);
      });
    });
  });

  group('màn Thời gian biểu', () {
    testWidgets('nhóm theo giờ, ghi chú trạng thái, mục tạm dừng; giờ chỉ còn đến hết hôm nay không mở được', (
      tester,
    ) async {
      final tomorrow = _daysAhead(1);
      await _openTimetable(
        tester,
        _Fakes(
          schedules: [
            _s(1, _a, 420),
            _s(2, _c, 1320, to: tomorrow),
            _s(3, _c, 1380, from: tomorrow),
            _s(4, _b, 1380, from: _daysAhead(7), resumes: true),
          ],
        ),
      );
      expect(find.text('Mỗi ngày'), findsOneWidget);
      expect(find.text('Sản phẩm A · 1 viên'), findsOneWidget);
      expect(find.text('Sản phẩm C · 1 gói'), findsNWidgets(2));
      expect(find.text('Còn đến hết hôm nay'), findsOneWidget);
      expect(find.text('Từ ngày mai'), findsOneWidget);
      expect(find.text('Đang tạm dừng'), findsOneWidget);
      expect(find.text('23:00 · 1 viên'), findsOneWidget);
      expect(find.textContaining('Uống lại từ '), findsOneWidget);
      expect(find.text('Tạm dừng…'), findsOneWidget);
      expect(find.text('Thêm giờ'), findsOneWidget);

      final ending = find.widgetWithText(ListTile, '22:00');
      expect(find.descendant(of: ending, matching: find.byIcon(AppIcons.chevronRight)), findsNothing);
      await tester.tap(find.text('22:00'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Sửa giờ'), findsNothing);
    });

    testWidgets('lịch mới chưa tới ngày bắt đầu: ghi "Bắt đầu từ…", không phải tạm dừng, chạm mở Sửa giờ', (
      tester,
    ) async {
      final f = _Fakes(
        schedules: [
          _s(1, _a, 420, from: _daysAhead(7)),
          _s(2, _b, 480, from: _daysAhead(7), to: _daysAhead(10)),
        ],
      );
      await _openTimetable(tester, f);
      expect(find.textContaining('Bắt đầu từ '), findsNWidgets(2));
      expect(find.textContaining('Đến hết '), findsOneWidget);
      expect(find.text('Đang tạm dừng'), findsNothing);
      expect(find.text('Từ ngày mai'), findsNothing);
      await tester.tap(find.text('07:00'));
      await tester.pumpAndSettle();
      expect(find.text('Sửa giờ 07:00'), findsOneWidget);
    });

    testWidgets('kho trống mời thêm sản phẩm', (tester) async {
      await _openTimetable(tester, _Fakes(products: const []));
      expect(find.text('Chưa có sản phẩm nào trong kho.'), findsOneWidget);
      expect(find.text('Thêm sản phẩm'), findsOneWidget);
      expect(find.text('Thêm giờ'), findsNothing);
    });

    testWidgets('chưa có lịch: Thêm giờ, tích hai sản phẩm, Lưu một lần', (tester) async {
      final f = _Fakes();
      await _openTimetable(tester, f);
      // Thời gian biểu mặc định còn trống: lời mời và nút Thêm giờ nằm trong thẻ của nó.
      expect(find.textContaining('Chưa có giờ nào'), findsOneWidget);
      await tester.tap(find.text('Thêm giờ'));
      await tester.pumpAndSettle();
      expect(find.text('Thêm giờ uống'), findsOneWidget);
      expect(find.text('Uống vào giờ này'), findsOneWidget);
      expect(_saveEnabled(tester), isFalse);

      await tester.tap(_tile('Sản phẩm A'));
      await tester.tap(_tile('Sản phẩm C'));
      await tester.pumpAndSettle();
      expect(_saveEnabled(tester), isTrue);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(f.schedules.calls, ['apply:start:4:420:1.0:$_today|start:6:420:1.0:$_today']);
      expect(find.textContaining('Đã lưu giờ 07:00'), findsOneWidget);
    });

    testWidgets('mời bật nhắc giờ một lần: "Để sau" rồi thì lần sau không mời, thông báo nhỏ nói nhắc giờ đang tắt', (
      tester,
    ) async {
      usePhoneViewport(tester, size: const Size(400, 1400));
      final f = _Fakes();
      expect(f.settingsRepo.data.inviteReminders, isTrue);
      await _pumpTimetable(
        tester,
        f,
        reminders: GoRoute(
          path: Uri.parse(AppRoutes.remindersFirstSetup).path,
          builder: (_, state) => ChangeNotifierProvider(
            create: (_) =>
                NotificationSettingsViewModel(settings: f.settingsRepo, notifications: FakeNotificationService()),
            builder: (context, _) => NotificationSettingsScreen(
              viewModel: context.read<NotificationSettingsViewModel>(),
              firstSetupFlow: state.uri.queryParameters['first'] == '1',
            ),
          ),
        ),
      );
      Future<void> addSlot() async {
        await tester.tap(find.text('Thêm giờ'));
        await tester.pumpAndSettle();
        await tester.tap(_tile('Sản phẩm A'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lưu'));
        await tester.pumpAndSettle();
      }

      await addSlot();
      expect(find.byType(NotificationSettingsScreen), findsOneWidget);
      await tester.tap(find.text('Để sau'));
      await tester.pumpAndSettle();
      const off = 'Đã lưu giờ 07:00. Nhắc giờ đang tắt nên sẽ không có thông báo.';
      expect(find.text(off), findsOneWidget);
      expect(f.settingsRepo.data.inviteReminders, isFalse);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await addSlot();
      expect(find.byType(NotificationSettingsScreen), findsNothing);
      expect(find.text(off), findsOneWidget);
    });

    testWidgets('sửa giờ: lượng sai báo dưới ô; Bỏ cả giờ này hỏi lại rồi kết thúc mọi lịch của giờ', (tester) async {
      final f = _Fakes(schedules: [_s(1, _a, 420), _s(2, _b, 420)]);
      await _openTimetable(tester, f);
      await tester.tap(find.text('07:00'));
      await tester.pumpAndSettle();
      expect(find.text('Sửa giờ 07:00'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '0');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Lượng phải lớn hơn 0.'), findsOneWidget);
      expect(f.schedules.calls, isEmpty);

      await tester.tap(find.text('Bỏ cả giờ này'));
      await tester.pumpAndSettle();
      expect(find.text('Bỏ cả giờ 07:00?'), findsOneWidget);
      expect(find.text('2 lịch uống kết thúc. Lần uống đã ghi vẫn giữ.'), findsOneWidget);
      await tester.tap(find.text('Bỏ cả giờ'));
      await tester.pumpAndSettle();
      expect(f.schedules.calls, ['apply:stop:1|stop:2']);
      expect(find.text('Đã bỏ giờ 07:00'), findsOneWidget);
    });

    testWidgets('vượt giới hạn: Thời gian biểu không có thẻ cảnh báo; lưu thì cảnh báo trước và vẫn lưu được', (
      tester,
    ) async {
      final f = _Fakes(
        schedules: [_s(1, _a, 420, servings: 2)],
        ingredients: {
          _a.id: [_vitD(_a, 75)],
        },
      );
      await _openTimetable(tester, f);
      // Chi tiết vượt giới hạn chỉ ở màn Lần uống hôm nay (chủ dự án 06/12/2026); Thời gian biểu không có thẻ.
      expect(find.text('Lịch hôm nay vượt giới hạn an toàn'), findsNothing);
      expect(find.textContaining('theo lịch:'), findsNothing);

      await tester.tap(find.text('07:00'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '3');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(f.schedules.calls, isEmpty);
      await tester.tap(find.text('Vẫn lưu'));
      await tester.pumpAndSettle();
      expect(f.schedules.calls, ['apply:revise:1:420:3.0']);
    });

    testWidgets('Tạm dừng…: chưa tích thì nút tắt; Cả lịch uống, mặc định uống lại sau 7 ngày', (tester) async {
      final f = _Fakes(schedules: [_s(1, _a, 420), _s(2, _b, 480)]);
      await _openTimetable(tester, f);
      await tester.tap(find.text('Tạm dừng…'));
      await tester.pumpAndSettle();
      expect(find.text('Tạm dừng lịch uống'), findsOneWidget);
      expect(find.text('Lần hôm nay đã đánh dấu giữ nguyên.'), findsOneWidget);
      final button = find.widgetWithText(FilledButton, 'Tạm dừng');
      expect(tester.widget<FilledButton>(button).onPressed, isNull);

      await tester.tap(_tile('Cả lịch uống'));
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      final resume = _daysAhead(7);
      expect(f.schedules.calls, ['apply:stop:1|start:4:420:1.0:$resume|stop:2|start:5:480:1.0:$resume']);
      expect(find.textContaining('Đã tạm dừng, uống lại từ '), findsOneWidget);
    });

    testWidgets('Tạm dừng…: danh sách dài vẫn thấy dòng Uống lại từ, nằm trên nút Tạm dừng', (tester) async {
      // Ngày cố định: chữ ngày uống lại dài ngắn theo thứ, phông thử của Flutter lại rộng hơn phông thật.
      await withClock(Clock.fixed(DateTime(2026, 12, 5, 12)), () async {
        usePhoneViewport(tester);
        final products = [for (var i = 0; i < 9; i++) Product(10 + i, 'Sản phẩm ${i + 1}', CountUnit.tablet, 1)];
        final f = _Fakes(products: products, schedules: [for (final p in products) _s(p.id, p, 420)]);
        await pumpScreen(tester, TimetableScreen(viewModel: f.timetable()));
        await tester.tap(find.text('Tạm dừng…'));
        await tester.pumpAndSettle();
        // Từ 4 sản phẩm trở lên bảng mở sẵn dạng hết màn (có ✕): vài sản phẩm đầu thấy ngay, không phải kéo lên.
        expect(find.byIcon(AppIcons.close), findsOneWidget);
        for (final p in products.take(5)) {
          expect(find.text(p.name).hitTestable(), findsOneWidget, reason: p.name);
        }
        final date = tester.getRect(find.text('Uống lại từ'));
        final button = tester.getRect(find.widgetWithText(FilledButton, 'Tạm dừng'));
        expect(date.bottom, lessThanOrEqualTo(button.top));
        expect(find.text('Uống lại từ').hitTestable(), findsOneWidget);
        // Dòng nằm trong vùng nhìn thấy của bảng: chạm được mà không cuộn.
        await tester.tap(find.text('Uống lại từ'));
        await tester.pumpAndSettle();
        expect(find.text('Chọn ngày'), findsOneWidget);
      });
    });

    testWidgets('sản phẩm đang tạm dừng: uống lại từ hôm nay; xóa lịch hỏi lại', (tester) async {
      final f = _Fakes(schedules: [_s(1, _a, 420, from: _daysAhead(7), resumes: true)]);
      await _openTimetable(tester, f);
      await tester.tap(find.widgetWithText(ListTile, 'Sản phẩm A'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Tạm dừng, uống lại từ '), findsOneWidget);
      await tester.tap(find.text('Uống lại từ hôm nay'));
      await tester.pumpAndSettle();
      expect(f.schedules.calls, ['apply:stop:1|start:4:420:1.0:$_today']);
      expect(find.text('Đã cho uống lại từ hôm nay'), findsOneWidget);

      await tester.tap(find.widgetWithText(ListTile, 'Sản phẩm A'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xóa lịch'));
      await tester.pumpAndSettle();
      expect(find.text('Xóa lịch của Sản phẩm A?'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Xóa lịch'));
      await tester.pumpAndSettle();
      expect(f.schedules.calls.last, 'apply:stop:1');
    });

    testWidgets('Tạm dừng…: tích Chưa biết ngày uống lại thì ô ngày thành Chưa rõ; lịch hẹn lại vào ngày chưa rõ', (
      tester,
    ) async {
      final f = _Fakes(schedules: [_s(1, _a, 420)]);
      await _openTimetable(tester, f);
      await tester.tap(find.text('Tạm dừng…'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa biết ngày uống lại'), findsOneWidget);
      expect(find.text('Chưa rõ'), findsNothing);

      await tester.tap(_tile('Sản phẩm A'));
      await tester.tap(find.text('Chưa biết ngày uống lại'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa rõ'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Tạm dừng'));
      await tester.pumpAndSettle();
      expect(f.schedules.calls, ['apply:stop:1|start:4:420:1.0:$indefiniteResumeDay']);
      expect(find.text('Đã tạm dừng, chưa rõ ngày uống lại'), findsOneWidget);
      expect(find.textContaining('2999'), findsNothing);
    });

    testWidgets('Tạm dừng…: chạm dòng ngày khi đang tích Chưa biết thì bỏ tích và mở ô chọn ngày', (tester) async {
      final f = _Fakes(schedules: [_s(1, _a, 420)]);
      await _openTimetable(tester, f);
      await tester.tap(find.text('Tạm dừng…'));
      await tester.pumpAndSettle();
      final unknown = find.widgetWithText(CheckboxRow, 'Chưa biết ngày uống lại');
      await tester.tap(unknown);
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxRow>(unknown).value, isTrue);

      await tester.tap(find.text('Uống lại từ'));
      await tester.pumpAndSettle();
      expect(find.text('Chọn ngày'), findsOneWidget);
      expect(tester.widget<CheckboxRow>(unknown).value, isFalse, reason: 'ngày thật thắng, bỏ tích');
    });

    testWidgets('Tạm dừng…: bố cục căn lề: ô tích danh sách thẳng cột biểu tượng lịch, ô Chưa biết thẳng cột cây bút', (
      tester,
    ) async {
      final f = _Fakes(schedules: [_s(1, _a, 420), _s(2, _b, 480)]);
      await _openTimetable(tester, f);
      await tester.tap(find.text('Tạm dừng…'));
      await tester.pumpAndSettle();

      final calendar = tester.getRect(find.byIcon(AppDuotone.calendar.secondary));
      final pencil = tester.getRect(find.byIcon(AppIcons.edit));
      final label = tester.getRect(find.text('Uống lại từ'));
      final unknownTile = find.widgetWithText(CheckboxRow, 'Chưa biết ngày uống lại');
      final unknownBox = tester.getRect(find.descendant(of: unknownTile, matching: find.byType(Checkbox)));
      final unknownText = tester.getRect(find.text('Chưa biết ngày uống lại'));
      Rect box(String name) => tester.getRect(find.descendant(of: _tile(name), matching: find.byType(Checkbox)));

      // Tâm ô tích trùng tâm biểu tượng lịch ở đầu dòng, trùng tâm cây bút ở đuôi dòng.
      for (final name in ['Cả lịch uống', 'Sản phẩm A', 'Sản phẩm B']) {
        expect(box(name).center.dx, closeTo(calendar.center.dx, 0.5), reason: '$name: ô tích cùng cột biểu tượng lịch');
        expect(
          tester.getRect(find.text(name)).left,
          closeTo(label.left, 0.5),
          reason: '$name: chữ cùng cột "Uống lại từ"',
        );
      }
      expect(unknownBox.center.dx, closeTo(pencil.center.dx, 0.5), reason: 'ô tích thẳng cột cây bút');
      expect(unknownText.right, lessThan(unknownBox.left + 1), reason: 'chữ đứng trước ô tích');

      // Thứ tự dọc: dòng ngày, rồi Chưa biết ngày uống lại, rồi danh sách sản phẩm (tách khỏi danh sách).
      expect(tester.getRect(find.text('Uống lại từ')).top, lessThan(unknownText.top));
      expect(unknownText.top, lessThan(tester.getRect(find.text('Cả lịch uống')).top));
    });

    testWidgets('sản phẩm đang tạm dừng chưa rõ ngày: ghi chưa rõ, Đặt ngày uống lại, uống lại từ hôm nay', (
      tester,
    ) async {
      final f = _Fakes(schedules: [_s(1, _a, 420, from: indefiniteResumeDay)]);
      await _openTimetable(tester, f);
      expect(find.text('Chưa rõ ngày uống lại'), findsOneWidget);
      expect(find.textContaining('2999'), findsNothing);

      await tester.tap(find.widgetWithText(ListTile, 'Sản phẩm A'));
      await tester.pumpAndSettle();
      expect(find.text('Tạm dừng, chưa rõ ngày uống lại'), findsOneWidget);
      expect(find.text('Đặt ngày uống lại'), findsOneWidget);
      expect(find.text('Đổi ngày uống lại'), findsNothing);
      await tester.tap(find.text('Uống lại từ hôm nay'));
      await tester.pumpAndSettle();
      expect(f.schedules.calls, ['apply:stop:1|start:4:420:1.0:$_today']);
    });

    testWidgets('Thêm giờ: sản phẩm đang tạm dừng chưa rõ ngày có ghi chú riêng', (tester) async {
      final f = _Fakes(schedules: [_s(1, _a, 420, from: indefiniteResumeDay)]);
      await _openTimetable(tester, f);
      await tester.tap(find.text('Thêm giờ'));
      await tester.pumpAndSettle();
      await tester.tap(_tile('Sản phẩm A'));
      await tester.pumpAndSettle();
      expect(find.text('Đang tạm dừng, chưa rõ ngày uống lại. Lịch thêm ở đây uống từ hôm nay.'), findsOneWidget);
    });

    testWidgets('uống lại mà vượt giới hạn thì cảnh báo trước, nút Vẫn uống lại', (tester) async {
      final f = _Fakes(
        schedules: [_s(1, _a, 420, servings: 2, from: _daysAhead(7), resumes: true)],
        ingredients: {
          _a.id: [_vitD(_a, 75)],
        },
      );
      await _openTimetable(tester, f);
      await tester.tap(find.widgetWithText(ListTile, 'Sản phẩm A'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Uống lại từ hôm nay'));
      await tester.pumpAndSettle();
      expect(f.schedules.calls, isEmpty);
      await tester.tap(find.text('Vẫn uống lại'));
      await tester.pumpAndSettle();
      expect(f.schedules.calls, ['apply:stop:1|start:4:420:2.0:$_today']);
    });
  });

  testWidgets('chữ 200% ở 360 dp không tràn: thời gian biểu, màn một giờ, hai bảng tạm dừng', (tester) async {
    usePhoneViewport(tester);
    final f = _Fakes(
      schedules: [
        _s(1, _a, 420, servings: 2),
        _s(2, _b, 420),
        _s(3, _c, 1380, from: _daysAhead(7), resumes: true),
      ],
      ingredients: {
        _a.id: [_vitD(_a, 75)],
      },
    );
    await _pumpTimetable(tester, f, brightness: Brightness.dark, textScale: 2);
    expect(tester.takeException(), isNull);
    final list = find.byType(Scrollable).first;

    Future<void> openAndCheck(Finder target) async {
      await tester.scrollUntilVisible(target, 100, scrollable: list);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectA11yGuidelines(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    await openAndCheck(find.text('07:00'));
    await openAndCheck(find.text('Tạm dừng…'));
    await openAndCheck(find.widgetWithText(ListTile, 'Sản phẩm C'));
  });

  testWidgets('chữ 200% ở 360 dp không tràn: thẻ Theo thứ chạm được và màn Sửa giờ với 7 ô thứ', (tester) async {
    usePhoneViewport(tester);
    final f = _Fakes(schedules: [Schedule(2, _b.id, 420, 1, '2026-11-01', null, weekdays: 1 | 4 | 16)]);
    await _pumpTimetable(tester, f, brightness: Brightness.dark, textScale: 2);
    expect(tester.takeException(), isNull);
    await expectA11yGuidelines(tester);

    final header = find.text('07:00 · Thứ 2, 4, 6');
    await tester.scrollUntilVisible(header, 100, scrollable: find.byType(Scrollable).first);
    await tester.tap(header);
    await tester.pumpAndSettle();
    expect(find.text('Sửa giờ 07:00 · Thứ 2, 4, 6'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await expectA11yGuidelines(tester);
  });

  group('lịch một lần (đặc tả planner, đợt 2)', () {
    final once = Schedule(9, _a.id, 21 * 60 + 30, 1, _today, _daysAhead(1));

    testWidgets('Thời gian biểu: nhóm "Chỉ hôm nay", không nằm trong "Mỗi ngày", không bấm sửa được', (tester) async {
      await _openTimetable(tester, _Fakes(schedules: [_s(1, _a, 420), once]));
      expect(find.text('Mỗi ngày'), findsOneWidget);
      expect(find.text('Chỉ hôm nay'), findsOneWidget);
      final card = find.widgetWithText(ListTile, '21:30');
      expect(card, findsOneWidget);
      expect(find.descendant(of: card, matching: find.byIcon(AppIcons.chevronRight)), findsNothing);
      expect(find.descendant(of: card, matching: find.text('Còn đến hết hôm nay')), findsNothing);
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.textContaining('Sửa giờ'), findsNothing);
    });

    testWidgets('Thời gian biểu chỉ có lịch một lần: không có nhóm "Mỗi ngày", vẫn có nút Thêm giờ', (tester) async {
      await _openTimetable(tester, _Fakes(schedules: [once]));
      expect(find.text('Mỗi ngày'), findsNothing);
      expect(find.text('Chỉ hôm nay'), findsOneWidget);
      expect(find.text('Thêm giờ'), findsOneWidget);
      expect(find.text('Tạm dừng…'), findsNothing, reason: 'không có lịch lặp để tạm dừng');
    });

    testWidgets('Chi tiết sản phẩm: dòng "Chỉ hôm nay: 1 viên lúc 21:30", không bấm sửa được', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 1600));
      await pumpScreen(tester, ProductDetailScreen(viewModel: _Fakes(schedules: [_s(1, _a, 420), once]).detail(_a)));
      final row = find.widgetWithText(ListTile, 'Chỉ hôm nay: 1 viên lúc 21:30');
      expect(row, findsOneWidget);
      expect(find.descendant(of: row, matching: find.byIcon(AppIcons.chevronRight)), findsNothing);
    });
  });

  group('Chi tiết sản phẩm và tab Bổ sung', () {
    testWidgets('lịch mới chưa tới ngày bắt đầu: ghi "Bắt đầu từ…", chạm mở Sửa lịch, không có mục tạm dừng', (
      tester,
    ) async {
      final f = _Fakes(schedules: [_s(1, _a, 420, from: _daysAhead(7))]);
      await pumpScreen(tester, ProductDetailScreen(viewModel: f.detail(_a)));
      expect(find.textContaining('Bắt đầu từ '), findsOneWidget);
      expect(find.textContaining('Tạm dừng'), findsNothing);
    });

    testWidgets('mục Lịch: lịch tạm dừng mở bảng của nó; lịch đang chạy thì có Tạm dừng sản phẩm này', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 1600));
      final f = _Fakes(
        schedules: [
          _s(1, _a, 420),
          _s(2, _a, 1380, from: _daysAhead(7), resumes: true),
          _s(3, _b, 480),
        ],
      );
      await pumpScreen(tester, ProductDetailScreen(viewModel: f.detail(_a)));
      final paused = find.widgetWithText(ListTile, 'Mỗi ngày 1 viên lúc 23:00');
      expect(find.descendant(of: paused, matching: find.textContaining('Tạm dừng, uống lại từ ')), findsOneWidget);

      await tester.tap(find.text('Tạm dừng sản phẩm này'));
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxRow>(_tile('Sản phẩm A')).value, isTrue);
      expect(tester.widget<CheckboxRow>(_tile('Sản phẩm B')).value, isFalse);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tester.tap(paused);
      await tester.pumpAndSettle();
      expect(find.text('Đổi ngày uống lại'), findsOneWidget);
    });

    testWidgets('Chi tiết sản phẩm: lịch tạm dừng chưa rõ ngày ghi chưa rõ ngày uống lại', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 1600));
      final f = _Fakes(
        schedules: [
          _s(1, _a, 420),
          _s(2, _a, 1380, from: indefiniteResumeDay),
        ],
      );
      await pumpScreen(tester, ProductDetailScreen(viewModel: f.detail(_a)));
      final paused = find.widgetWithText(ListTile, 'Mỗi ngày 1 viên lúc 23:00');
      expect(find.descendant(of: paused, matching: find.text('Tạm dừng, chưa rõ ngày uống lại')), findsOneWidget);
      expect(find.textContaining('2999'), findsNothing);
    });

    testWidgets('chỉ còn lịch tạm dừng thì không có Tạm dừng sản phẩm này', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 1600));
      final f = _Fakes(schedules: [_s(1, _a, 420, from: _daysAhead(7), resumes: true)]);
      await pumpScreen(tester, ProductDetailScreen(viewModel: f.detail(_a)));
      expect(find.text('Tạm dừng sản phẩm này'), findsNothing);
    });

    Future<void> openTab(WidgetTester tester, _Fakes f) async {
      usePhoneViewport(tester, size: const Size(400, 1200));
      await pumpScreen(tester, Scaffold(body: SupplementsScreen(viewModel: f.tab())));
    }

    testWidgets(
      'thẻ Thời gian biểu: hàng trên chỉ ghi tên, không dòng phụ; hàng Lần uống hôm nay xem trước giờ kế tiếp',
      (tester) async {
        await openTab(
          tester,
          _Fakes(
            schedules: [
              _s(1, _a, 420),
              _s(2, _b, 1380),
              _s(3, _c, 480, from: _daysAhead(7), resumes: true),
            ],
          ),
        );
        // Hàng trên là thời gian biểu đang chạy; hàng dưới Lần uống hôm nay.
        expect(find.text('Thời gian biểu của tôi'), findsOneWidget);
        expect(find.text('Thời gian biểu đang chạy'), findsNothing);
        // Hàng Lần uống hôm nay chỉ xem trước giờ chưa uống kế tiếp kèm tên (giờ chưa bắt đầu không có); số sản phẩm tạm
        // dừng xem ở màn Thời gian biểu uống, không ở thẻ.
        expect(find.text('07:00 Sản phẩm A'), findsOneWidget);
        expect(find.textContaining('23:00'), findsNothing, reason: 'chỉ giờ kế tiếp');
        expect(find.textContaining('08:00'), findsNothing);
        expect(find.textContaining('đang tạm dừng'), findsNothing);
      },
    );

    testWidgets('thẻ Thời gian biểu: cả lịch tạm dừng hay chưa có lịch nào vẫn chỉ ghi tên', (tester) async {
      await openTab(tester, _Fakes(schedules: [_s(1, _a, 420, from: _daysAhead(7), resumes: true)]));
      final card = find.widgetWithText(ListTile, 'Thời gian biểu của tôi');
      expect(card, findsOneWidget);
      expect(find.descendant(of: card, matching: find.textContaining('Tạm dừng')), findsNothing);
      expect(tester.widget<ListTile>(card).subtitle, isNull);

      await openTab(tester, _Fakes());
      expect(find.text('Thời gian biểu của tôi'), findsOneWidget);
      expect(find.text('Chưa có lịch. Lập giờ uống cho cả ngày.'), findsNothing);
    });

    testWidgets('thẻ lịch uống: hàng trên ghi tên thời gian biểu đang chạy', (tester) async {
      final f = _Fakes(schedules: [_s(1, _a, 420)]);
      f.schedules.setSets(const [ScheduleSet(1, 'Bộ cũ', enabled: false), ScheduleSet(2, 'Bộ vi chất mới')]);
      await openTab(tester, f);
      expect(find.text('Bộ vi chất mới'), findsOneWidget);
      final card = find.widgetWithText(ListTile, 'Bộ vi chất mới');
      expect(tester.widget<ListTile>(card).subtitle, isNull, reason: 'không dòng phụ');
      expect(find.text('Bộ cũ'), findsNothing, reason: 'chỉ ghi cái đang chạy');
    });

    testWidgets('thẻ lịch uống: tắt hết thì ghi chưa có thời gian biểu nào đang chạy và không còn lịch hôm nay', (
      tester,
    ) async {
      final f = _Fakes();
      f.schedules.setSets(const [ScheduleSet(1, 'Bộ cũ', enabled: false)]);
      await openTab(tester, f);
      expect(find.text('Chưa có thời gian biểu nào đang chạy'), findsOneWidget);
      expect(
        tester.widget<ListTile>(find.widgetWithText(ListTile, 'Chưa có thời gian biểu nào đang chạy')).subtitle,
        isNull,
      );
      expect(find.text('Không có lịch uống hôm nay.'), findsOneWidget);
      expect(find.text('Chưa có lịch uống. Mở một sản phẩm để đặt lịch.'), findsNothing);
    });

    testWidgets('thẻ lịch uống: chưa có thời gian biểu nào thì hàng trên ghi chưa có thời gian biểu nào đang chạy', (
      tester,
    ) async {
      final f = _Fakes();
      f.schedules.setSets(const []);
      await openTab(tester, f);
      expect(find.text('Chưa có thời gian biểu nào đang chạy'), findsOneWidget);
      expect(find.text('Chưa có lịch. Lập giờ uống cho cả ngày.'), findsNothing);
      expect(find.text('Chưa có lịch uống. Mở một sản phẩm để đặt lịch.'), findsOneWidget);
    });
  });

  group('lịch theo thứ và không giờ (đặc tả planner, đợt 3)', () {
    Schedule weekly(int id, Product p, int time, int mask, {String? to}) =>
        Schedule(id, p.id, time, 1, '2026-11-01', to, weekdays: mask);
    Schedule anytime(int id, Product p, {int mask = 127, bool remind = false, int time = 1200}) =>
        Schedule(id, p.id, time, 1, '2026-11-01', null, weekdays: mask, anytime: true, remind: remind);

    testWidgets('Thời gian biểu: nhóm Theo thứ và Không giờ cố định; lịch không giờ chạm một dòng mở Sửa lịch', (
      tester,
    ) async {
      await _openTimetable(
        tester,
        _Fakes(
          schedules: [
            _s(1, _a, 480),
            weekly(2, _b, 420, 1 | 4 | 16, to: _daysAhead(14)),
            anytime(3, _c, mask: 1 | 4 | 16, remind: true),
          ],
        ),
      );
      expect(find.text('Mỗi ngày'), findsOneWidget);
      expect(find.text('Theo thứ'), findsOneWidget);
      expect(find.text('Không giờ cố định'), findsOneWidget);
      expect(find.text('07:00 · Thứ 2, 4, 6'), findsOneWidget);
      expect(find.text('Trong ngày · Thứ 2, 4, 6'), findsOneWidget);
      expect(find.textContaining('Đến hết '), findsOneWidget);
      expect(find.text('Nhắc lúc 20:00 nếu chưa uống'), findsOneWidget);
      // Thẻ theo thứ chỉ gồm lịch có ngày kết thúc: không sửa được ở đây, như thẻ Mỗi ngày (không mũi tên).
      final ending = find.widgetWithText(ListTile, '07:00 · Thứ 2, 4, 6');
      expect(tester.widget<ListTile>(ending).onTap, isNull);
      expect(find.descendant(of: ending, matching: find.byIcon(AppIcons.chevronRight)), findsNothing);

      await tester.tap(find.widgetWithText(ListTile, 'Sản phẩm C · 1 gói'));
      await tester.pumpAndSettle();
      expect(find.byType(EditScheduleScreen), findsOneWidget);
      expect(find.text('Sửa lịch'), findsWidgets);
      expect(tester.widget<PillChip>(find.widgetWithText(PillChip, 'T2')).selected, isTrue);
      expect(tester.widget<PillChip>(find.widgetWithText(PillChip, 'T3')).selected, isFalse);
    });

    testWidgets('Chi tiết sản phẩm: dòng lịch ghi kiểu lặp; Sửa thành phần nằm trong Quản lý (mục 118A)', (
      tester,
    ) async {
      usePhoneViewport(tester, size: const Size(400, 2400));
      final f = _Fakes(
        schedules: [
          _s(1, _a, 420),
          weekly(2, _a, 480, 1 | 4 | 16, to: _daysAhead(14)),
          anytime(3, _a, mask: 2 | 8, remind: true),
        ],
      );
      await pumpScreen(tester, ProductDetailScreen(viewModel: f.detail(_a)));
      expect(find.text('Mỗi ngày 1 viên lúc 07:00'), findsOneWidget);
      expect(find.text('Thứ 2, 4, 6: 1 viên lúc 08:00'), findsOneWidget);
      expect(find.text('Thứ 3, 5: 1 viên, không giờ cố định'), findsOneWidget);
      expect(find.textContaining('Đến hết '), findsOneWidget);
      expect(find.text('Nhắc lúc 20:00 nếu chưa uống'), findsOneWidget);

      double top(String text) => tester.getTopLeft(find.text(text).first).dy;
      expect(top('Sửa thành phần'), greaterThan(top('Quản lý')), reason: 'nằm trong mục Quản lý');
      expect(top('Sửa thành phần'), greaterThan(top('Thêm lịch')));
      expect(top('Sửa thành phần'), lessThan(top('Lưu trữ sản phẩm')));
      expect(top('Sửa thành phần'), greaterThan(top('Sửa thông tin sản phẩm')));
    });

    testWidgets('thẻ ở tab Bổ sung chỉ xem trước giờ kế tiếp trong lịch hôm nay (hằng ngày, theo thứ, Trong ngày)', (
      tester,
    ) async {
      usePhoneViewport(tester, size: const Size(400, 1200));
      final f = _Fakes(schedules: [_s(1, _a, 480), weekly(2, _b, 420, 2), anytime(3, _c)]);
      await pumpScreen(tester, Scaffold(body: SupplementsScreen(viewModel: f.tab())));
      // Cả ba là lịch hôm nay: chỉ giờ sớm nhất chưa uống (07:00) được xem trước; 08:00 và Trong ngày không liệt kê.
      expect(find.text('07:00 Sản phẩm B'), findsOneWidget);
      expect(find.textContaining('08:00'), findsNothing);
      expect(find.textContaining('Trong ngày'), findsNothing, reason: 'chỉ giờ kế tiếp');
    });

    testWidgets('Thêm giờ: Theo thứ hiện 7 ô, báo chưa chọn và tắt Lưu; chọn thứ rồi lưu ghi đúng thứ', (tester) async {
      final f = _Fakes();
      await _openTimetable(tester, f);
      await tester.tap(find.text('Thêm giờ'));
      await tester.pumpAndSettle();
      expect(find.text('Lặp lại'), findsOneWidget);
      expect(find.text('T2'), findsNothing);

      await tester.tap(_tile('Sản phẩm A'));
      await tester.tap(find.text('Theo thứ'));
      await tester.pumpAndSettle();
      for (final label in ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('Chọn ít nhất một thứ.'), findsOneWidget);
      expect(_saveEnabled(tester), isFalse);

      for (final label in ['T2', 'T4', 'T6']) {
        await tester.tap(find.text(label));
      }
      await tester.pumpAndSettle();
      expect(find.text('Chọn ít nhất một thứ.'), findsNothing);
      expect(_saveEnabled(tester), isTrue);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(f.schedules.calls, ['apply:start:4:420:1.0:$_today:w21']);
    });

    testWidgets('Thời gian biểu: chạm thẻ Theo thứ mở Sửa giờ đúng giờ và thứ', (tester) async {
      final f = _Fakes(schedules: [_s(1, _a, 420), weekly(2, _b, 420, 1 | 4 | 16), weekly(3, _c, 420, 2 | 8)]);
      await _openTimetable(tester, f);
      expect(find.text('07:00 · Thứ 2, 4, 6'), findsOneWidget);
      expect(find.text('07:00 · Thứ 3, 5'), findsOneWidget);

      await tester.tap(find.text('07:00 · Thứ 2, 4, 6'));
      await tester.pumpAndSettle();
      expect(find.text('Sửa giờ 07:00 · Thứ 2, 4, 6'), findsOneWidget);
      expect(find.byType(EditScheduleScreen), findsNothing);
      expect(tester.widget<PillChip>(find.widgetWithText(PillChip, 'T2')).selected, isTrue);
      expect(tester.widget<PillChip>(find.widgetWithText(PillChip, 'T3')).selected, isFalse);
      // Chỉ sản phẩm B của đúng giờ và thứ này đã tích; A (mỗi ngày) và C (thứ 3, 5) không.
      expect(tester.widget<CheckboxRow>(_tile('Sản phẩm B')).value, isTrue);
      expect(tester.widget<CheckboxRow>(_tile('Sản phẩm A')).value, isFalse);
      expect(tester.widget<CheckboxRow>(_tile('Sản phẩm C')).value, isFalse);

      await tester.tap(find.text('T3'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(f.schedules.calls, ['apply:revise:2:420:1.0:w${1 | 2 | 4 | 16}']);
    });

    testWidgets('Thời gian biểu: thẻ Theo thứ cùng bố cục thẻ Mỗi ngày, một mũi tên, chạm dòng sản phẩm mở Sửa giờ', (
      tester,
    ) async {
      final f = _Fakes(schedules: [_s(1, _a, 480), weekly(2, _b, 420, 1 | 4 | 16), weekly(3, _c, 420, 1 | 4 | 16)]);
      await _openTimetable(tester, f);
      final daily = find.widgetWithText(ListTile, '08:00');
      final weeklyCard = find.widgetWithText(ListTile, '07:00 · Thứ 2, 4, 6');
      expect(daily, findsOneWidget);
      expect(weeklyCard, findsOneWidget);
      // Cùng bố cục: giờ ở tiêu đề, các dòng sản phẩm ở dòng phụ, đúng một mũi tên cho cả thẻ (không mũi tên từng dòng).
      for (final card in [daily, weeklyCard]) {
        expect(tester.widget<ListTile>(card).subtitle, isNotNull);
        expect(find.descendant(of: card, matching: find.byIcon(AppIcons.chevronRight)), findsOneWidget);
      }
      expect(find.descendant(of: weeklyCard, matching: find.text('Sản phẩm B · 1 viên')), findsOneWidget);
      expect(find.descendant(of: weeklyCard, matching: find.text('Sản phẩm C · 1 gói')), findsOneWidget);

      await tester.tap(find.text('Sản phẩm B · 1 viên'));
      await tester.pumpAndSettle();
      expect(find.text('Sửa giờ 07:00 · Thứ 2, 4, 6'), findsOneWidget);
      expect(find.byType(EditScheduleScreen), findsNothing);
    });

    testWidgets('Thời gian biểu: nút ba chấm của thời gian biểu thẳng cột mũi tên gập nhóm và mũi tên của dòng giờ', (
      tester,
    ) async {
      await _openTimetable(tester, _Fakes(schedules: [_s(1, _a, 420)]));
      final dots = tester.getRect(find.byIcon(AppIcons.more).first);
      final fold = tester.getRect(find.byIcon(AppIcons.chevronUp).first);
      final row = tester.getRect(find.byIcon(AppIcons.chevronRight).first);
      expect(dots.center.dx, closeTo(fold.center.dx, 0.5), reason: 'ba chấm thẳng cột mũi tên gập nhóm');
      expect(dots.center.dx, closeTo(row.center.dx, 0.5), reason: 'ba chấm thẳng cột mũi tên dòng giờ');
    });

    testWidgets('Thời gian biểu: gập và mở từng nhóm Mỗi ngày, Theo thứ bằng tiêu đề nhóm', (tester) async {
      await _openTimetable(tester, _Fakes(schedules: [_s(1, _a, 480), weekly(2, _b, 420, 1 | 4 | 16)]));
      expect(find.text('08:00'), findsOneWidget);
      expect(find.text('07:00 · Thứ 2, 4, 6'), findsOneWidget);
      expect(find.byIcon(AppIcons.chevronUp), findsNWidgets(2), reason: 'mặc định mở cả hai nhóm');

      await tester.tap(find.text('Mỗi ngày'));
      await tester.pumpAndSettle();
      expect(find.text('08:00'), findsNothing);
      expect(find.text('07:00 · Thứ 2, 4, 6'), findsOneWidget, reason: 'nhóm kia vẫn mở');
      expect(find.byIcon(AppIcons.chevronDown), findsOneWidget);

      await tester.tap(find.text('Theo thứ'));
      await tester.pumpAndSettle();
      expect(find.text('07:00 · Thứ 2, 4, 6'), findsNothing);
      expect(find.text('Mỗi ngày'), findsOneWidget, reason: 'tiêu đề nhóm vẫn hiện khi gập');
      expect(find.text('Thêm giờ'), findsOneWidget);

      await tester.tap(find.text('Mỗi ngày'));
      await tester.tap(find.text('Theo thứ'));
      await tester.pumpAndSettle();
      expect(find.text('08:00'), findsOneWidget);
      expect(find.text('07:00 · Thứ 2, 4, 6'), findsOneWidget);
    });

    testWidgets('bảng vượt giới hạn ghi các thứ bị vượt, không ghi khi vượt cả tuần', (tester) async {
      const flag = UlFlag('zinc', UlFlagKind.daily, 45, 40, UlScope.supplement);
      await pumpScreen(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showUlWarningSheet(
                context,
                flags: const [flag],
                flagDays: const {'zinc': 1 | 4},
                pack: testPack,
                caution: false,
              ),
              child: const Text('Mở'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở'));
      await tester.pumpAndSettle();
      expect(find.text('Vào: thứ 2, 4'), findsOneWidget);
    });
  });
}
