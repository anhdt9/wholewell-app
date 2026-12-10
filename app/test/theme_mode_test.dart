/// Giao diện sáng, tối hay theo máy (Tôi → Hiển thị, 06/12/2026): lưu, đọc, màn chọn và áp vào cả app.
library;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/ui_state_keys.dart';
import 'package:wholewell/domain/models/app_theme_mode.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/me/view_models/me_view_model.dart';
import 'package:wholewell/ui/me/widgets/display_settings_screen.dart';
import 'package:wholewell/ui/me/widgets/me_screen.dart';

import '../testing/fakes/fake_schedule_repositories.dart';
import '../testing/fakes/fake_settings_repository.dart';
import 'helpers/golden.dart';
import 'helpers/pump_app.dart';

MeViewModel _vm(FakeSettingsRepository settings) {
  final vm = MeViewModel(
    settings: settings,
    schedules: FakeScheduleRepository(),
    notifications: FakeNotificationService(),
  );
  addTearDown(vm.dispose);
  return vm;
}

Finder get _picker => find.byType(PillSegmented<AppThemeMode>);

void main() {
  // Dòng Giao diện chọn bố cục theo bề rộng chữ: đo bằng phông thật của app.
  setUpAll(loadAppFonts);

  test('AppThemeMode: đọc giá trị lưu; thiếu hay lạ thì theo máy; theo máy thì xóa khóa', () {
    expect(AppThemeMode.fromStored(null), AppThemeMode.system);
    expect(AppThemeMode.fromStored('light'), AppThemeMode.light);
    expect(AppThemeMode.fromStored('dark'), AppThemeMode.dark);
    expect(AppThemeMode.fromStored('xyz'), AppThemeMode.system);
    expect([for (final m in AppThemeMode.values) m.stored], [null, 'light', 'dark']);
  });

  test('ViewModel: mặc định theo máy; chọn tối rồi sáng rồi theo máy thì lưu và đọc lại đúng', () async {
    final settings = FakeSettingsRepository();
    final vm = _vm(settings)..activate();
    await pumpEventQueue();
    expect(vm.themeMode, AppThemeMode.system);

    await vm.setThemeMode.execute(AppThemeMode.dark);
    expect((vm.themeMode, settings.data.uiState[UiStateKeys.themeMode]), (AppThemeMode.dark, 'dark'));
    await vm.setThemeMode.execute(AppThemeMode.light);
    expect((vm.themeMode, settings.data.uiState[UiStateKeys.themeMode]), (AppThemeMode.light, 'light'));
    await vm.setThemeMode.execute(AppThemeMode.system);
    expect((vm.themeMode, settings.data.uiState.containsKey(UiStateKeys.themeMode)), (AppThemeMode.system, false));
    expect(settings.writes, ['theme:dark', 'theme:light', 'theme:system']);
  });

  testWidgets(
    'tab Tôi: dòng Giao diện ngay ngoài, ba nút biểu tượng, chọn một chạm thì lưu; Hiển thị không còn nhóm này',
    (tester) async {
      usePhoneViewport(tester, size: const Size(400, 1400));
      final settings = FakeSettingsRepository();
      final vm = _vm(settings)..activate();
      await pumpScreen(tester, Scaffold(body: MeScreen(viewModel: vm)));
      expect(find.text('Giao diện'), findsOneWidget);
      // Đủ chỗ: ba nút cùng dòng với tên, sát lề phải; nút đang chọn tô nền nên không có dòng phụ (chủ dự án 10/12/2026).
      expect(find.text('Theo hệ thống'), findsNothing, reason: 'không có dòng phụ khi ba nút cùng dòng');
      // Ô chỉ có biểu tượng: tên đọc cho trình đọc màn hình.
      final semantics = tester.ensureSemantics();
      for (final name in ['Theo hệ thống', 'Sáng', 'Tối']) {
        expect(find.bySemanticsLabel(name), findsOneWidget, reason: name);
      }
      semantics.dispose();
      expect(tester.widget<PillSegmented<AppThemeMode>>(_picker).selected, AppThemeMode.system);

      await tester.tap(find.byIcon(AppIcons.themeDark));
      await tester.pumpAndSettle();
      expect(settings.writes, ['theme:dark']);
      expect(vm.themeMode, AppThemeMode.dark);
      expect(tester.widget<PillSegmented<AppThemeMode>>(_picker).selected, AppThemeMode.dark);

      // Màn Hiển thị chỉ còn các tùy chọn về số liệu và thẻ ở Hôm nay.
      await pumpScreen(tester, DisplaySettingsScreen(viewModel: vm));
      expect(find.text('Giao diện'), findsNothing);
      expect(find.byType(RadioListTile<AppThemeMode>), findsNothing);
      expect(find.text('Hiện số calo'), findsOneWidget);
    },
  );

  for (final width in [320.0, 400.0]) {
    testWidgets('tab Tôi, ${width.round()} dp, chữ 100%: Giao diện một dòng, nút chọn sát mép phải thẻ', (
      tester,
    ) async {
      usePhoneViewport(tester, size: Size(width, 1400));
      final vm = _vm(FakeSettingsRepository())..activate();
      await pumpScreen(tester, Scaffold(body: MeScreen(viewModel: vm)));
      final title = tester.getRect(find.text('Giao diện'));
      final picker = tester.getRect(_picker);
      expect(picker.height, AppSize.segmented);
      // Thẻ cách lề màn 16, dòng đệm 12 (thiết kế dai-tu-giao-dien).
      expect(picker.right, width - 16 - 12, reason: 'sát mép phải như mũi tên của các dòng khác');
      expect(picker.left, greaterThan(title.right));
      expect(picker.center.dy, moreOrLessEquals(title.center.dy, epsilon: 1), reason: 'cùng một dòng');
      final paragraph = tester.renderObject<RenderParagraph>(find.text('Giao diện'));
      expect(
        paragraph.size.height,
        moreOrLessEquals(paragraph.getMaxIntrinsicHeight(double.infinity)),
        reason: 'tên một dòng',
      );
      await expectA11yGuidelines(tester);
    });
  }

  // 360 dp chữ 200% nay vừa một dòng (khoảng đầu dòng 12, chữ 15 sp; thiết kế dai-tu-giao-dien), nên thử ở 320 dp.
  testWidgets('tab Tôi, 320 dp, chữ 200%: tên không đủ chỗ cạnh ba nút thì như trước, ba nút hết bề ngang bên dưới', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(320, 2400));
    final vm = _vm(FakeSettingsRepository())..activate();
    await pumpScreen(
      tester,
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
          child: Scaffold(body: MeScreen(viewModel: vm)),
        ),
      ),
    );
    final title = tester.getRect(find.text('Giao diện'));
    final picker = tester.getRect(_picker);
    expect(find.text('Theo hệ thống'), findsOneWidget, reason: 'giá trị đang chọn ở dòng phụ');
    expect(picker.top, greaterThan(title.bottom));
    expect(picker.width, 320 - 32 - 24, reason: 'hết bề ngang trong thẻ (lề 16, đệm 12)');
    expect(tester.takeException(), isNull);
  });

  testWidgets('cả app: chọn tối hay sáng thắng cài đặt của máy; theo máy thì đi theo máy', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final state = testApp();
    addTearDown(state.dispose);
    await state.start();
    await state.completeFirstConsent(ageYears: 30, caution: true);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    Brightness shown() => Theme.of(tester.element(find.byType(Scaffold).first)).brightness;
    expect(shown(), Brightness.light);

    await state.settingsRepository.setThemeMode(AppThemeMode.dark);
    await tester.pumpAndSettle();
    expect(shown(), Brightness.dark, reason: 'máy sáng nhưng chọn tối');

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await state.settingsRepository.setThemeMode(AppThemeMode.light);
    await tester.pumpAndSettle();
    expect(shown(), Brightness.light, reason: 'máy tối nhưng chọn sáng');

    await state.settingsRepository.setThemeMode(AppThemeMode.system);
    await tester.pumpAndSettle();
    expect(shown(), Brightness.dark, reason: 'theo máy: máy đang tối');
  });
}
