/// Đọc to khi đến giờ uống (đặc tả doc-to-nhac-uong): câu đọc kèm lịch nhắc, màn Nhắc giờ, bảng "Cách đọc tên".
library;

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

NotificationSettingsViewModel _vm(FakeSettingsRepository settings, FakeSpeechOutputService speech) {
  final vm = NotificationSettingsViewModel(
    settings: settings,
    notifications: FakeNotificationService(),
    speech: speech,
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

    test('tên ngắn: đọc "Canxi" bằng giọng Việt, thông báo vẫn là tên trên nhãn', () {
      final entry = ReminderSyncUseCase.slots(
        schedules: schedules,
        products: [
          _summary(
            const Product(
              1,
              'Life Extension Calcium Citrate with Vitamin D',
              CountUnit.capsule,
              1,
              speechName: 'Canxi',
            ),
          ),
        ],
        unitLabel: _unit,
        speech: true,
      ).first.entries.first;
      expect(entry.speech, [(lang: 'vi', text: 'Canxi'), (lang: 'vi', text: '2 viên nang.')]);
      expect(entry.name, 'Life Extension Calcium Citrate with Vitamin D');
    });
  });

  group('màn Nhắc giờ', () {
    testWidgets('mặc định tắt; bật, tắt thì ghi lại; màn không có dòng Nghe thử', (tester) async {
      final settings = FakeSettingsRepository(_settings());
      await pumpScreen(
        tester,
        NotificationSettingsScreen(viewModel: _vm(settings, FakeSpeechOutputService(available: {'vi', 'en'}))),
      );
      bool on() => tester.widget<DsSwitch>(_switch('Đọc to khi đến giờ uống')).value;
      expect(on(), isFalse);
      await tester.tap(find.text('Đọc to khi đến giờ uống'));
      await tester.pumpAndSettle();
      expect(on(), isTrue);
      // Chủ dự án bỏ dòng này sau khi thử trên S24 (02/01/2027).
      expect(find.text('Nghe thử'), findsNothing);
      await tester.tap(find.text('Đọc to khi đến giờ uống'));
      await tester.pumpAndSettle();
      expect(settings.writes, ['reminderSpeech:on', 'reminderSpeech:off']);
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

    testWidgets('thiếu giọng Anh: thẻ báo kèm nút tải; đã bật mà mất giọng Việt thì báo, công tắc vẫn bật', (
      tester,
    ) async {
      final speech = FakeSpeechOutputService(available: {'vi'});
      final vm = _vm(FakeSettingsRepository(_settings(speech: true)), speech);
      await pumpScreen(tester, NotificationSettingsScreen(viewModel: vm));
      expect(find.textContaining('Máy chưa có giọng tiếng Anh.'), findsOneWidget);
      await tester.tap(find.text('Tải giọng đọc'));
      expect(speech.openSettingsCalls, 1);

      speech.available = {'en'};
      await vm.refreshPermissions();
      await tester.pumpAndSettle();
      expect(find.text('Máy chưa có giọng tiếng Việt nên chưa đọc được.'), findsOneWidget);
      expect(tester.widget<DsSwitch>(_switch('Đọc to khi đến giờ uống')).value, isTrue);
    });
  });

  group('Cách đọc tên', () {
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
      expect(find.text('Cách đọc tên'), findsNothing);
    });

    testWidgets('chạm một tiếng là đọc thử luôn; Lưu mới ghi; tiếng máy chưa có thì không chọn được', (tester) async {
      final (supplements, speech) = await open(tester);
      await tester.tap(find.text('Cách đọc tên'));
      await tester.pumpAndSettle();
      expect(find.text('Đang đọc bằng tiếng Anh'), findsOneWidget);
      expect(find.text('Máy chưa có giọng này'), findsNWidgets(5));

      await tester.tap(find.text('Tiếng Nhật'));
      await tester.pump();
      expect(speech.spoken, isEmpty);

      await tester.tap(find.text('Tiếng Pháp'));
      await tester.pump();
      expect(speech.spoken.single.single.lang, 'fr');
      expect(find.text('Dừng đọc'), findsOneWidget);
      speech.finish();
      await tester.pumpAndSettle();
      expect(supplements.calls, isEmpty);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(supplements.calls, ['speech:1:fr:']);
      expect(find.text('Lưu'), findsNothing, reason: 'bảng đóng');
    });

    testWidgets('đóng bảng khi đang đọc thì dừng, không đổi gì', (tester) async {
      final (supplements, speech) = await open(
        tester,
        product: const Product(1, 'Viên uống Magnesium', CountUnit.tablet, 1, speechLang: NameLanguage.fr),
      );
      expect(find.text('Tiếng Pháp'), findsOneWidget, reason: 'dòng phụ ở Chi tiết');
      await tester.tap(find.text('Cách đọc tên'));
      await tester.pumpAndSettle();
      expect(find.text('Đang đọc bằng tiếng Việt và tiếng Anh'), findsOneWidget);
      await tester.tap(find.text('Nghe thử'));
      await tester.pump();
      expect(speech.speaking, isTrue);
      await tester.tap(find.byIcon(AppIcons.close));
      await tester.pumpAndSettle();
      expect(speech.speaking, isFalse);
      expect(supplements.calls, isEmpty);
      expect(find.text('Bỏ thay đổi?'), findsNothing, reason: 'chưa sửa gì');
      expect(find.text('Nghe thử'), findsNothing, reason: 'bảng đóng');
    });

    testWidgets('gõ tên ngắn: nghe thử đọc chữ đang gõ, gõ tiếp thì dừng, Lưu ghi cả tên và giọng', (tester) async {
      final (supplements, speech) = await open(tester);
      await tester.tap(find.text('Cách đọc tên'));
      await tester.pumpAndSettle();
      expect(find.text('Để trống thì đọc tên đầy đủ.'), findsOneWidget);
      expect(find.byTooltip('Xóa tên khi đọc'), findsNothing);

      await tester.enterText(find.byType(TextField), ' Canxi ');
      await tester.pumpAndSettle();
      expect(find.text('Đang đọc bằng tiếng Việt'), findsOneWidget);
      await tester.tap(find.text('Nghe thử'));
      await tester.pump();
      expect(speech.spoken.last, [(lang: 'vi', text: 'Canxi')]);
      await tester.enterText(find.byType(TextField), 'Canxi D3');
      await tester.pumpAndSettle();
      expect(speech.speaking, isFalse);

      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(supplements.calls, ['speech:1:auto:Canxi D3']);
      expect(find.text('Lưu'), findsNothing, reason: 'bảng đóng');
    });

    testWidgets('xóa tên ngắn: đọc lại tên đầy đủ; ô không cho quá 60 ký tự', (tester) async {
      final (supplements, speech) = await open(
        tester,
        product: const Product(1, 'Nature Zinc', CountUnit.tablet, 1, speechName: 'Kẽm'),
      );
      expect(find.text('Kẽm · Tự động'), findsOneWidget, reason: 'dòng phụ ở Chi tiết');
      await tester.tap(find.text('Cách đọc tên'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'a' * 80);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'a' * 60);
      await tester.pump();
      await tester.tap(find.byTooltip('Xóa tên khi đọc'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nghe thử'));
      await tester.pump();
      expect(speech.spoken.last, [(lang: 'en', text: 'Nature Zinc')]);
      speech.finish();
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(supplements.calls, ['speech:1:auto:']);
    });

    testWidgets('tên chỉ có dấu: báo lỗi ở ô, không đọc, không lưu; gõ lại thì hết lỗi', (tester) async {
      final (supplements, speech) = await open(tester);
      await tester.tap(find.text('Cách đọc tên'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '---');
      await tester.pump();
      expect(find.text('Nhập ít nhất một chữ hoặc số.'), findsNothing, reason: 'chưa bấm gì');
      await tester.tap(find.text('Nghe thử'));
      await tester.pumpAndSettle();
      expect(find.text('Nhập ít nhất một chữ hoặc số.'), findsOneWidget);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(speech.spoken, isEmpty);
      expect(supplements.calls, isEmpty);
      await tester.enterText(find.byType(TextField), 'B1');
      await tester.pumpAndSettle();
      expect(find.text('Nhập ít nhất một chữ hoặc số.'), findsNothing);
    });

    testWidgets('đã sửa mà đóng: hỏi "Bỏ thay đổi?"; vuốt bảng xuống không làm mất chữ đang gõ', (tester) async {
      final (supplements, _) = await open(tester);
      await tester.tap(find.text('Cách đọc tên'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Canxi');
      await tester.pumpAndSettle();
      await tester.fling(find.text('Cách đọc tên').last, const Offset(0, 600), 2000);
      await tester.pumpAndSettle();
      expect(find.text('Canxi'), findsOneWidget);

      // ✕ của bảng; ô tên cũng có một nút ✕.
      final close = find.byTooltip('Đóng');
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(find.text('Bỏ thay đổi?'), findsOneWidget);
      await tester.tap(find.text('Ở lại'));
      await tester.pumpAndSettle();
      expect(find.text('Canxi'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bỏ thay đổi'));
      await tester.pumpAndSettle();
      expect(find.text('Tên khi đọc'), findsNothing);
      expect(supplements.calls, isEmpty);
    });

    testWidgets('chữ 200%, màn 360 × 640, bàn phím mở: không tràn, bấm Lưu được', (tester) async {
      final (supplements, _) = await open(tester);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.tap(find.text('Cách đọc tên'));
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(360, 640) * tester.view.devicePixelRatio;
      tester.view.viewInsets = FakeViewPadding(bottom: 250 * tester.view.devicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Canxi');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Lưu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(supplements.calls, ['speech:1:auto:Canxi']);
    });
  });
}
