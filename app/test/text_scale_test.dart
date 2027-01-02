/// Cỡ chữ riêng của app (đặc tả co-chu-rieng): các mức, cách phóng, bảng Cỡ chữ ở tab Tôi và áp vào cả app.
library;

import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart' show OnboardingStep, memoryJournalRepository;
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/ui_state_keys.dart';
import 'package:wholewell/data/services/text_scale_service.dart';
import 'package:wholewell/domain/text_scale.dart';
import 'package:wholewell/platform/messages.g.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/core/floating_tab_bar.dart';
import 'package:wholewell/ui/me/view_models/me_view_model.dart';
import 'package:wholewell/ui/me/widgets/me_screen.dart';

import '../testing/fakes/fake_schedule_repositories.dart';
import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/golden.dart';
import 'helpers/pump_app.dart';

/// Bảng 200% của Android 14 (`FontScaleConverterFactory`), điền đủ cỡ 1 tới 100 bằng nội suy như Android.
TextScaleLevel _android14At200() {
  const from = [0.0, 8.0, 10.0, 12.0, 14.0, 18.0, 20.0, 24.0, 30.0, 100.0];
  const to = [0.0, 16.0, 20.0, 24.0, 26.0, 30.0, 34.0, 36.0, 38.0, 100.0];
  double at(double sp) {
    final i = from.indexWhere((f) => f >= sp);
    return to[i - 1] + (to[i] - to[i - 1]) * (sp - from[i - 1]) / (from[i] - from[i - 1]);
  }

  return TextScaleLevel(2, [for (var sp = 1; sp <= 100; sp++) at(sp.toDouble())]);
}

class _Api implements TextScaleHostApi {
  _Api(this.answer);

  final List<PbTextScaleLevel> Function() answer;

  @override
  Future<List<PbTextScaleLevel>> levels() async => answer();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MeViewModel _vm(FakeSettingsRepository settings, {TextScales? scales}) {
  final vm = MeViewModel(
    settings: settings,
    schedules: FakeScheduleRepository(),
    notifications: FakeNotificationService(),
    textScales: scales == null ? null : ValueNotifier(scales),
  );
  addTearDown(vm.dispose);
  return vm..activate();
}

/// Số phần trăm ghi ở dòng Cỡ chữ.
Finder _percent(String text) => find.descendant(of: find.byType(StepSliderRow), matching: find.text(text));

double _step(WidgetTester tester) => tester.widget<Slider>(find.byType(Slider)).value;

/// Nấc [index] của thanh trên màn; rãnh thụt vào mỗi bên 22.
Offset _stepAt(WidgetTester tester, int index, int count) {
  final rect = tester.getRect(find.byType(Slider));
  return Offset(rect.left + 22 + (rect.width - 44) * index / (count - 1), rect.center.dy);
}

Future<void> _tapStep(WidgetTester tester, int index, int count) async {
  await tester.tapAt(_stepAt(tester, index, count));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  group('mức và cách phóng', () {
    test('phóng đều: mọi cỡ cùng hệ số', () {
      final l = TextScaleLevel.linear(1.3);
      for (final size in [0.0, 0.5, 1.0, 11.5, 14.0, 200.0]) {
        expect(l.apply(size), closeTo(size * 1.3, 1e-9));
      }
    });

    test('bảng của Android 14 ở 200%: chữ 14 thành 26, chữ 30 thành 38, nội suy ở giữa, ngoài bảng giữ tỷ lệ cuối', () {
      final l = _android14At200();
      expect([l.apply(14), l.apply(30), l.apply(100), l.apply(150)], [26, 38, 100, 150]);
      expect(l.apply(11.5), closeTo(23, 1e-9));
      expect(l.apply(1), closeTo(2, 1e-9), reason: 'scale(1) vẫn dùng được làm hệ số');
    });

    test('mức không có trên máy: nội suy giữa hai mức, ngoài khoảng thì phóng đều', () {
      final scales = TextScales([_android14At200(), TextScaleLevel.linear(1)]);
      expect(scales.levels.map((l) => l.scale), [1, 2], reason: 'xếp từ nhỏ tới lớn');
      expect(scales.at(2), same(scales.levels.last));
      expect(scales.at(1.5).apply(14), closeTo(20, 1e-9));
      expect(scales.at(1.5).apply(30), closeTo(34, 1e-9));
      expect(scales.at(0.8).apply(20), closeTo(16, 1e-9));
      expect([scales.nearestIndex(0.8), scales.nearestIndex(1.4), scales.nearestIndex(1.6)], [0, 0, 1]);
    });

    test('giá trị đã lưu: thiếu, lạ hay ngoài khoảng thì dùng cỡ chữ của máy', () {
      expect(TextScales.fromStored('1.15'), 1.15);
      for (final bad in [null, '', 'x', 'NaN', '0', '9']) {
        expect(TextScales.fromStored(bad), isNull, reason: '$bad');
      }
    });

    test('hỏi máy: dùng mức máy trả; thiếu hay lỗi thì bảy mức Android gốc', () async {
      final two = [
        PbTextScaleLevel(scale: 1.1, sizes: [1.1]),
        PbTextScaleLevel(scale: 0.8, sizes: [0.8]),
      ];
      Future<List<double>> load(List<PbTextScaleLevel> Function() answer) async => [
        for (final l in (await PigeonTextScaleService(api: _Api(answer)).load()).levels) l.scale,
      ];
      const standard = [0.85, 1.0, 1.15, 1.3, 1.5, 1.8, 2.0];
      expect(await load(() => two), [0.8, 1.1]);
      expect(await load(() => []), standard);
      expect(await load(() => throw PlatformException(code: 'x')), standard);
      expect([for (final l in (await FakeTextScaleService().load()).levels) l.scale], standard);
    });
  });

  testWidgets('tab Tôi: thanh cùng hàng với tên, ở mức của máy khi chưa chọn; chạm nấc thì lưu ngay, không mở bảng', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(360, 1600));
    final settings = FakeSettingsRepository();
    await pumpScreen(tester, Scaffold(body: MeScreen(viewModel: _vm(settings))));
    expect(_percent('100%'), findsOneWidget);
    expect(_step(tester), 1, reason: 'đứng ở mức của máy');
    await tester.tap(find.text('Cỡ chữ'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);

    await _tapStep(tester, 4, 7);
    expect(settings.writes, ['textScale:1.5']);
    expect(_percent('150%'), findsOneWidget);
    expect(_step(tester), 4);
    await expectA11yGuidelines(tester);
  });

  testWidgets('đang kéo: số phần trăm đổi, chưa ghi; thả tay mới ghi một lần', (tester) async {
    usePhoneViewport(tester, size: const Size(360, 1600));
    final settings = FakeSettingsRepository();
    await pumpScreen(tester, Scaffold(body: MeScreen(viewModel: _vm(settings))));
    final from = _stepAt(tester, 1, 7);
    final step = Offset(_stepAt(tester, 2, 7).dx - from.dx, 0);
    final gesture = await tester.startGesture(from);
    for (var i = 0; i < 5; i++) {
      await gesture.moveBy(step);
      await tester.pump();
    }
    expect(_percent('200%'), findsOneWidget);
    expect(settings.writes, isEmpty);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(settings.writes, ['textScale:2.0']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('đặt tay lên thanh rồi cuộn trang: không đổi cỡ chữ', (tester) async {
    usePhoneViewport(tester, size: const Size(360, 500));
    final settings = FakeSettingsRepository();
    await pumpScreen(tester, Scaffold(body: MeScreen(viewModel: _vm(settings))));
    await tester.ensureVisible(find.byType(Slider));
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(_stepAt(tester, 5, 7));
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.moveBy(const Offset(0, 30));
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(settings.writes, isEmpty);
    expect(_percent('100%'), findsOneWidget);
    expect(_step(tester), 1);
  });

  testWidgets('ghi lỗi: báo, thanh về mức cũ', (tester) async {
    usePhoneViewport(tester, size: const Size(360, 1600));
    final settings = FakeSettingsRepository()..nextWriteError = Exception('hỏng');
    await pumpScreen(tester, Scaffold(body: MeScreen(viewModel: _vm(settings))));
    await _tapStep(tester, 6, 7);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(_step(tester), 1);
    expect(_percent('100%'), findsOneWidget);
  });

  testWidgets('mức đã lưu không có trên máy này: ghi đúng mức đang dùng, thanh ở nấc gần nhất', (tester) async {
    usePhoneViewport(tester, size: const Size(360, 1600));
    final handle = tester.ensureSemantics();
    final settings = FakeSettingsRepository();
    await settings.setTextScale(1.7);
    await pumpScreen(tester, Scaffold(body: MeScreen(viewModel: _vm(settings))));
    expect(_percent('170%'), findsOneWidget);
    expect(_step(tester), 5);
    expect(find.semantics.byValue('170 phần trăm'), findsOne);
    handle.dispose();
  });

  testWidgets('trình đọc màn hình: thanh đọc phần trăm, tăng giảm từng nấc thì ghi', (tester) async {
    usePhoneViewport(tester, size: const Size(360, 1600));
    final handle = tester.ensureSemantics();
    final settings = FakeSettingsRepository();
    await pumpScreen(tester, Scaffold(body: MeScreen(viewModel: _vm(settings))));
    final node = find.semantics.byValue('100 phần trăm');
    expect(node, findsOne);
    tester.semantics.increase(node);
    await tester.pumpAndSettle();
    expect(settings.writes, ['textScale:1.15']);
    handle.dispose();
  });

  testWidgets('cả app: chưa chọn thì theo máy; đã chọn thì giữ mức riêng khi cỡ chữ máy đổi, kể cả bảng và hộp thoại', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(392, 1600));
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final repo = memoryJournalRepository();
    await repo.saveProfile(const Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65));
    await repo.saveOnboardingStep(OnboardingStep.done);
    final state = testApp(repo: repo);
    addTearDown(state.dispose);
    await state.start();
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    double scaleOf(Finder f) => MediaQuery.textScalerOf(tester.element(f)).scale(10) / 10;
    final title = find.text('Hôm nay').first;
    expect(scaleOf(title), 1);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    await tester.pumpAndSettle();
    expect(scaleOf(title), closeTo(1.3, 1e-6));

    await state.settingsRepository.setTextScale(0.85);
    await tester.pumpAndSettle();
    expect(scaleOf(title), closeTo(0.85, 1e-6));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await tester.pumpAndSettle();
    expect(scaleOf(title), closeTo(0.85, 1e-6));
    // Máy trả bảng phóng sau khi app đã mở: dùng bảng đó.
    state.textScales.value = TextScales([
      const TextScaleLevel(0.85, [0.9]),
      TextScaleLevel.linear(1),
    ]);
    await tester.pumpAndSettle();
    expect(scaleOf(title), closeTo(0.9, 1e-6));
    state.textScales.value = TextScales.standard;
    await tester.pumpAndSettle();
    expect((await state.settingsRepository.read()).uiState[UiStateKeys.textScale], '0.85');

    // Chỉnh ở tab Tôi: thanh đứng yên dưới ngón tay khi cả trang đổi cỡ.
    await tester.tap(find.descendant(of: find.byType(FloatingTabBar), matching: find.bySemanticsLabel('Tôi')).first);
    await tester.pumpAndSettle();
    usePhoneViewport(tester, size: const Size(392, 800));
    await tester.pumpAndSettle();
    for (final (i, scale) in [(6, 2.0), (1, 1.0), (6, 2.0), (0, 0.85)]) {
      final before = tester.getCenter(find.byType(Slider)).dy;
      await _tapStep(tester, i, 7);
      expect(scaleOf(find.text('Cỡ chữ')), closeTo(scale, 1e-6));
      expect(tester.getCenter(find.byType(Slider)).dy, closeTo(before, 24), reason: 'mức $scale');
    }
    usePhoneViewport(tester, size: const Size(392, 1600));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(of: find.byType(FloatingTabBar), matching: find.bySemanticsLabel('Hôm nay')).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingTabAction));
    await tester.pumpAndSettle();
    expect(scaleOf(find.byType(BottomSheet)), closeTo(0.85, 1e-6));
    expect(tester.takeException(), isNull, reason: 'thanh tab không tràn khi đổi cỡ chữ');
  });
}
