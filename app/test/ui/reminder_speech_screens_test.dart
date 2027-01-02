/// Đọc to khi đến giờ uống (đặc tả doc-to-nhac-uong): câu đọc kèm lịch nhắc, màn Nhắc giờ, bảng "Giọng đọc tên".
library;

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/services/speech_output_service.dart';
import 'package:wholewell/domain/use_cases/reminder_sync_use_case.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/me/view_models/notification_settings_view_model.dart';
import 'package:wholewell/ui/me/widgets/notification_settings_screen.dart';
import 'package:wholewell/ui/supplements/view_models/product_detail_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/product_detail_screen.dart';

import '../../testing/fakes/fake_dsld_repository.dart';
import '../../testing/fakes/fake_schedule_repositories.dart';
import '../../testing/fakes/fake_settings_repository.dart';
import '../helpers/pump_app.dart';

final _now = DateTime(2027, 1, 2, 7); // thứ bảy
const _today = '2027-01-02';
const _calcium = Product(1, 'Life Extension Calcium Citrate with Vitamin D', CountUnit.capsule, 1);
const _magnesium = Product(2, 'Magie', CountUnit.tablet, 2);

final _consent = HealthConsentStatus('notif-4', DateTime(2027));

SettingsData _settings({bool speech = false}) =>
    SettingsData(notificationConsent: _consent, uiState: {if (speech) UiStateKeys.reminderSpeech: '1'});

ProductSummary _summary(Product p) => ProductSummary(
  product: p,
  validRemaining: 0,
  expiredRemaining: 0,
  isLowStock: false,
  nearestExpiryMonth: null,
  estimatedDaysLeft: null,
);

String _unit(CountUnit u) => u == CountUnit.capsule ? 'viên nang' : 'viên';

NotificationSettingsViewModel _vm(
  FakeSettingsRepository settings,
  FakeSpeechOutputService speech, {
  List<Schedule> schedules = const [],
}) {
  final vm = NotificationSettingsViewModel(
    settings: settings,
    notifications: FakeNotificationService(),
    speech: speech,
    schedules: FakeScheduleRepository()..setFrom(dayKey(clock.now()), schedules),
    supplements: FakeSupplementRepository()
      ..catalog = (products: [_summary(_calcium), _summary(_magnesium)], ingredients: const {}),
  );
  addTearDown(vm.dispose);
  return vm;
}

Finder _switch(String title) =>
    find.descendant(of: find.widgetWithText(SwitchRow, title), matching: find.byType(DsSwitch));

void main() {
  group('câu đọc kèm lịch nhắc', () {
    const schedules = [
      Schedule(1, 1, 450, 2, _today, null),
      Schedule(2, 2, 450, 0.75, _today, null),
      Schedule(3, 2, 480, 1, '2027-01-03', null),
    ];
    final products = [_summary(_calcium), _summary(_magnesium)];

    test('tên và lượng đã đặt lên thông báo cả khi tắt đọc to; tắt thì không có câu đọc', () {
      final slots = ReminderSyncUseCase.slots(schedules: schedules, products: products, unitLabel: _unit);
      expect([for (final e in slots.first.entries) e.amount], ['2 viên nang', '1,5 viên']);
      expect([for (final s in slots) ...s.entries].every((e) => e.speech.isEmpty), isTrue);
    });

    test('07:30, Life Extension…, 2 viên nang: tên giọng Anh, lượng giọng Việt đúng bằng lịch', () {
      final slots = ReminderSyncUseCase.slots(schedules: schedules, products: products, unitLabel: _unit, speech: true);
      expect(slots.first.entries.first.speech, [
        (lang: 'en', text: 'Life Extension Calcium Citrate with Vitamin D'),
        (lang: 'vi', text: '2 viên nang.'),
      ]);
      expect(slots.first.entries.last.speech, [(lang: 'vi', text: 'Magie'), (lang: 'vi', text: '1 phẩy 5 viên.')]);
      // Bật, đổi giọng thì lịch nhắc khác trước nên được gửi lại.
      final off = ReminderSyncUseCase.slots(schedules: schedules, products: products, unitLabel: _unit);
      expect(slots.first.entries.first == off.first.entries.first, isFalse);
      final german = ReminderSyncUseCase.slots(
        schedules: schedules,
        products: [
          _summary(
            const Product(
              1,
              'Life Extension Calcium Citrate with Vitamin D',
              CountUnit.capsule,
              1,
              speechLang: NameLanguage.de,
            ),
          ),
        ],
        unitLabel: _unit,
        speech: true,
      );
      expect(german.first.entries.first.speech.first.lang, 'de');
    });

    test('câu sắp tới: giờ sau bây giờ, đúng thứ và còn hiệu lực; không có thì null', () {
      final slots = ReminderSyncUseCase.slots(schedules: schedules, products: products, unitLabel: _unit, speech: true);
      final next = ReminderSyncUseCase.nextSpeech(slots, _now)!;
      expect((next.minutesOfDay, next.parts.length), (450, 4), reason: '7:30 hôm nay, hai sản phẩm');
      // Sau 7:30 thì tới 7:30 ngày mai (lịch 8:00 cũng chỉ chạy từ mai).
      expect(ReminderSyncUseCase.nextSpeech(slots, DateTime(2027, 1, 2, 9))!.minutesOfDay, 450);
      final ended = ReminderSyncUseCase.slots(
        schedules: const [Schedule(1, 1, 450, 2, '2026-12-01', _today)],
        products: products,
        unitLabel: _unit,
        speech: true,
      );
      expect(ReminderSyncUseCase.nextSpeech(ended, _now), isNull);
      // Chỉ thứ hai (bit 0): lần tới là 04/01.
      final monday = ReminderSyncUseCase.slots(
        schedules: const [Schedule(1, 1, 450, 2, _today, null, weekdays: 1)],
        products: products,
        unitLabel: _unit,
        speech: true,
      );
      expect(ReminderSyncUseCase.nextSpeech(monday, _now), isNotNull);
    });
  });

  group('màn Nhắc giờ', () {
    testWidgets('mặc định tắt; bật thì có Nghe thử đọc đúng câu của giờ sắp tới, chạm nữa là dừng', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        final settings = FakeSettingsRepository(_settings());
        final speech = FakeSpeechOutputService(available: {'vi', 'en'});
        final vm = _vm(settings, speech, schedules: const [Schedule(1, 1, 450, 2, _today, null)]);
        await pumpScreen(tester, NotificationSettingsScreen(viewModel: vm));
        expect(tester.widget<DsSwitch>(_switch('Đọc to khi đến giờ uống')).value, isFalse);
        expect(find.text('Nghe thử'), findsNothing);

        await tester.tap(find.text('Đọc to khi đến giờ uống'));
        await tester.pumpAndSettle();
        expect(settings.writes, ['reminderSpeech:on']);
        await tester.tap(find.text('Nghe thử'));
        await tester.pump();
        expect(speech.spoken.single.minutesOfDay, 450);
        expect(speech.spoken.single.parts.last.text, '2 viên nang.');
        expect(find.byIcon(AppIcons.stop), findsOneWidget);
        await tester.tap(find.text('Nghe thử'));
        await tester.pumpAndSettle();
        expect((speech.speaking, find.byIcon(AppIcons.play).evaluate().length), (false, 1));
        expect(find.byType(SnackBar), findsNothing, reason: 'tự dừng không phải lỗi');

        await tester.tap(find.text('Đọc to khi đến giờ uống'));
        await tester.pumpAndSettle();
        expect(settings.writes.last, 'reminderSpeech:off');
        expect(find.text('Nghe thử'), findsNothing);
      });
    });

    testWidgets('chưa có lịch: đọc câu mẫu; máy không đọc được thì báo', (tester) async {
      final speech = FakeSpeechOutputService(available: {'vi', 'en'});
      await pumpScreen(
        tester,
        NotificationSettingsScreen(viewModel: _vm(FakeSettingsRepository(_settings(speech: true)), speech)),
      );
      await tester.tap(find.text('Nghe thử'));
      await tester.pump();
      expect(speech.spoken.single, (parts: speech.spoken.single.parts, minutesOfDay: 450));
      expect([for (final p in speech.spoken.single.parts) p.text], ['Vitamin C', '1 viên.']);
      speech.finish(ok: false);
      await tester.pumpAndSettle();
      expect(find.text('Máy không đọc được. Thử lại hoặc kiểm tra giọng đọc của máy.'), findsOneWidget);
    });

    testWidgets('máy không có giọng Việt: hỏi mở cài đặt, công tắc vẫn tắt', (tester) async {
      final settings = FakeSettingsRepository(_settings());
      final speech = FakeSpeechOutputService(available: {'en'});
      await pumpScreen(tester, NotificationSettingsScreen(viewModel: _vm(settings, speech)));
      await tester.tap(find.text('Đọc to khi đến giờ uống'));
      await tester.pumpAndSettle();
      expect(find.text('Máy chưa có giọng tiếng Việt'), findsOneWidget);
      await tester.tap(find.text('Mở cài đặt'));
      await tester.pumpAndSettle();
      expect(speech.openSettingsCalls, 1);
      expect(settings.writes, isEmpty);
    });

    testWidgets('thiếu giọng Anh: thẻ báo kèm nút tải; đã bật mà mất giọng Việt thì không có Nghe thử', (tester) async {
      final speech = FakeSpeechOutputService(available: {'vi'});
      final vm = _vm(FakeSettingsRepository(_settings(speech: true)), speech);
      await pumpScreen(tester, NotificationSettingsScreen(viewModel: vm));
      expect(find.textContaining('Máy chưa có giọng tiếng Anh.'), findsOneWidget);
      expect(find.text('Nghe thử'), findsOneWidget);
      await tester.tap(find.text('Tải giọng đọc'));
      expect(speech.openSettingsCalls, 1);

      speech.available = {'en'};
      await vm.refreshPermissions();
      await tester.pumpAndSettle();
      expect(find.text('Máy chưa có giọng tiếng Việt nên chưa đọc được.'), findsOneWidget);
      expect(find.text('Nghe thử'), findsNothing);
      expect(tester.widget<DsSwitch>(_switch('Đọc to khi đến giờ uống')).value, isTrue);
    });
  });

  group('Giọng đọc tên', () {
    Future<(FakeSupplementRepository, FakeSpeechOutputService)> open(
      WidgetTester tester, {
      bool speechOn = true,
      Product product = _calcium,
    }) async {
      usePhoneViewport(tester, size: const Size(400, 1600));
      final supplements = FakeSupplementRepository()
        ..setDetail(ProductDetail(product: product, ingredients: const [], boxes: const []));
      final speech = FakeSpeechOutputService(available: {'vi', 'en', 'fr'});
      final vm = ProductDetailViewModel(
        productId: product.id,
        supplements: supplements,
        schedules: FakeScheduleRepository(),
        settings: FakeSettingsRepository(_settings(speech: speechOn)),
        dsld: FakeDsldRepository(),
        pack: testPack,
        speech: speech,
      );
      addTearDown(vm.dispose);
      await pumpScreen(tester, ProductDetailScreen(viewModel: vm));
      return (supplements, speech);
    }

    testWidgets('chỉ có dòng này khi đã bật đọc to', (tester) async {
      await open(tester, speechOn: false);
      expect(find.text('Giọng đọc tên'), findsNothing);
    });

    testWidgets('chạm một tiếng là đọc thử luôn; Lưu mới ghi; tiếng máy chưa có thì không chọn được', (tester) async {
      final (supplements, speech) = await open(tester);
      await tester.tap(find.text('Giọng đọc tên'));
      await tester.pumpAndSettle();
      expect(find.text('Đang đọc bằng tiếng Anh'), findsOneWidget);
      expect(find.text('Máy chưa có giọng này'), findsNWidgets(5));

      await tester.tap(find.text('Tiếng Nhật'));
      await tester.pump();
      expect(speech.spoken, isEmpty);

      await tester.tap(find.text('Tiếng Pháp'));
      await tester.pump();
      expect(speech.spoken.single.minutesOfDay, isNull, reason: 'chỉ đọc tên');
      expect(speech.spoken.single.parts.single.lang, 'fr');
      expect(find.text('Dừng đọc'), findsOneWidget);
      speech.finish();
      await tester.pumpAndSettle();
      expect(supplements.calls, isEmpty);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(supplements.calls, ['speechLang:1:fr']);
      expect(find.text('Lưu'), findsNothing, reason: 'bảng đóng');
    });

    testWidgets('đóng bảng khi đang đọc thì dừng, không đổi gì', (tester) async {
      final (supplements, speech) = await open(
        tester,
        product: const Product(1, 'Viên uống Magnesium', CountUnit.tablet, 1, speechLang: NameLanguage.fr),
      );
      expect(find.text('Tiếng Pháp'), findsOneWidget, reason: 'dòng phụ ở Chi tiết');
      await tester.tap(find.text('Giọng đọc tên'));
      await tester.pumpAndSettle();
      expect(find.text('Đang đọc bằng tiếng Việt và tiếng Anh'), findsOneWidget);
      await tester.tap(find.text('Nghe thử'));
      await tester.pump();
      expect(speech.speaking, isTrue);
      await tester.tap(find.byIcon(AppIcons.close));
      await tester.pumpAndSettle();
      expect(speech.speaking, isFalse);
      expect(supplements.calls, isEmpty);
    });
  });
}
