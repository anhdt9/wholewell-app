// Tương phản chữ nhỏ, chữ 200%, màn thấp, vùng chạm trên các màn và hộp thoại.
// (Đổi tên từ `ui_audit_2026_12_03_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
// Kiểm giao diện 03/12/2026 (docs/audit-ui-2026-12-03.md): chữ 200%, màn thấp, xoay ngang, tương phản chế độ tối.
// Sheet Đến giờ uống và dòng lần uống ở test/ui/schedule/today_doses_test.dart.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/backup/widgets/backup_secret_dialog.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/common/wipe_confirm_dialog.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/onboarding/widgets/consent_view.dart';
import 'package:wholewell/ui/status/view_models/data_status_view_model.dart';
import 'package:wholewell/ui/status/widgets/data_status_screen.dart';
import 'package:wholewell/ui/supplements/view_models/product_boxes_view_model.dart';
import 'package:wholewell/ui/supplements/view_models/product_info_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/product_boxes_screen.dart';
import 'package:wholewell/ui/supplements/widgets/product_info_screen.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;

import '../../testing/fakes/fake_backup_repository.dart';
import '../../testing/fakes/fake_onboarding_repository.dart';
import '../../testing/fakes/fake_schedule_repositories.dart';
import '../helpers/contrast.dart';
import '../helpers/pump_app.dart';

Future<AppBootstrap> _makeState(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: memoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

/// Chữ [scale] cho toàn bộ cây (kể cả hộp thoại, bảng mở từ màn).
void _useTextScale(WidgetTester tester, double scale) {
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Bàn phím mở cao [height] dp.
void _useKeyboard(WidgetTester tester, double height) {
  tester.view.viewInsets = FakeViewPadding(bottom: height);
  addTearDown(tester.view.resetViewInsets);
}

/// Màn trống có nút mở [open].
Widget _opener(void Function(BuildContext) open) => Scaffold(
  body: Builder(
    builder: (c) => Center(
      child: TextButton(onPressed: () => open(c), child: const Text('Mở')),
    ),
  ),
);

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  group('tương phản chữ nhỏ ≥ 4,5:1 (sáng và tối)', () {
    for (final brightness in Brightness.values) {
      test('chế độ ${brightness.name}', () {
        final theme = buildWholeWellTheme(brightness);
        final cs = theme.colorScheme;
        final ww = WholeWellColors(cs, theme.extension<DsColors>()!);
        expect(contrastRatio(cs.error, ww.warningContainer), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(cs.onError, cs.error), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(ww.onWarning, ww.warning), greaterThanOrEqualTo(4.5));
      });
    }
  });

  testWidgets('hộp thoại Xóa toàn bộ: chữ 200%, bàn phím mở, màn thấp vẫn tới được ô gõ và nút', (tester) async {
    usePhoneViewport(tester, size: const Size(360, 640));
    _useTextScale(tester, 2);
    _useKeyboard(tester, 290);
    await pumpScreen(tester, _opener((c) => unawaited(showWipeConfirmDialog(c))), settle: false);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mở'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byType(TextField));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'XÓA');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Xóa toàn bộ').hitTestable(), findsOneWidget);
  });

  testWidgets('hộp thoại Bắt đầu lại: chữ 200%, bàn phím mở, màn thấp vẫn gõ và xóa được', (tester) async {
    usePhoneViewport(tester, size: const Size(360, 640));
    _useTextScale(tester, 2);
    final onboarding = FakeOnboardingRepository();
    final vm = DataStatusViewModel(
      status: DataStatus.cannotOpen,
      onboarding: onboarding,
      backup: FakeBackupRepository(),
    );
    addTearDown(vm.dispose);
    await pumpScreen(tester, DataStatusScreen(viewModel: vm), settle: false);
    await tester.pumpAndSettle();
    final open = find.widgetWithText(TextButton, 'Bắt đầu lại');
    await tester.ensureVisible(open);
    await tester.pumpAndSettle();
    await tester.tap(open);
    await tester.pumpAndSettle();
    _useKeyboard(tester, 290);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'XÓA');
    await tester.pumpAndSettle();
    final confirm = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(TextButton, 'Bắt đầu lại'),
    );
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(onboarding.calls, ['wipe']);
  });

  testWidgets('bảng Đọc đầy đủ của màn đồng ý: chữ 200% cuộn tới câu cuối', (tester) async {
    usePhoneViewport(tester, size: const Size(360, 640));
    _useTextScale(tester, 2);
    await pumpScreen(
      tester,
      ConsentView(
        stepLabel: null,
        title: null,
        onBack: () {},
        agreed: false,
        onAgreedChanged: (_) {},
        busy: false,
        errorText: null,
        onAccept: null,
        onDecline: () {},
      ),
      settle: false,
    );
    await tester.pumpAndSettle();
    final readFull = find.text('Đọc đầy đủ');
    await tester.ensureVisible(readFull);
    await tester.pumpAndSettle();
    await tester.tap(readFull);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final body = find.textContaining('rút đồng ý và xóa toàn bộ dữ liệu');
    final scroll = find.ancestor(of: body, matching: find.byType(SingleChildScrollView)).first;
    await tester.drag(scroll, const Offset(0, -2000));
    await tester.pumpAndSettle();
    // Cuối nội dung nằm trong màn.
    expect(tester.getBottomLeft(body).dy, lessThanOrEqualTo(640));
  });

  testWidgets('Nhập theo nhãn: đơn vị ở đuôi ô, lời dẫn đủ dòng, chữ 200% không tràn', (tester) async {
    usePhoneViewport(tester);
    final state = await _makeState(pack);
    addTearDown(state.dispose);
    await pumpApp(tester, state, testLabelFoodScreen(state, initialMeal: Meal.snack), textScale: 2, settle: false);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.widgetWithText(TextFormField, 'Năng lượng'), findsOneWidget);
    expect(find.text('kcal'), findsOneWidget);
    final decorations = tester
        .widgetList<TextField>(find.byType(TextField))
        .map((f) => f.decoration!)
        .where((d) => d.helperText != null);
    for (final d in decorations) {
      expect(d.helperMaxLines, greaterThanOrEqualTo(8));
    }
  });

  testWidgets('Thông tin sản phẩm chữ 200%: "Số còn lại" và "Hạn dùng" xếp dọc, nhãn dài xuống dòng', (tester) async {
    usePhoneViewport(tester);
    _useTextScale(tester, 2);
    final vm = ProductInfoViewModel(supplements: FakeSupplementRepository());
    addTearDown(vm.dispose);
    await pumpScreen(tester, ProductInfoScreen(viewModel: vm), settle: false);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final remaining = find.text('Số còn lại');
    final expiry = find.text('Hạn dùng');
    await tester.ensureVisible(expiry);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(expiry).dy, greaterThan(tester.getBottomLeft(remaining).dy));
    // Câu hỏi dài nằm trên ô số, không đè lên số trong ô.
    final question = find.text('Lượng trên nhãn tính cho mấy viên?');
    final units = find.byKey(const ValueKey('label-units'));
    expect(tester.getTopLeft(units).dy, greaterThanOrEqualTo(tester.getBottomLeft(question).dy));
  });

  testWidgets('hộp thoại toàn màn hình Thêm hộp xoay ngang, chữ 200%: cuộn được, không tràn, lưu được', (tester) async {
    usePhoneViewport(tester, size: const Size(740, 360));
    _useTextScale(tester, 2);
    final repo = FakeSupplementRepository()
      ..setDetail(const ProductDetail(product: Product(4, 'Kẽm 15', CountUnit.tablet, 1), boxes: [], ingredients: []));
    final vm = ProductBoxesViewModel(supplements: repo, productId: 4);
    addTearDown(vm.dispose);
    await pumpScreen(tester, ProductBoxesScreen(viewModel: vm), settle: false);
    await tester.pumpAndSettle();
    final add = find.text('Thêm hộp');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.enterText(find.byType(TextField).first, '30');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(repo.calls, ['addBox:4:30.0:null']);
  });

  testWidgets('mã khôi phục: vùng chọn cao ít nhất 48 dp', (tester) async {
    await pumpScreen(
      tester,
      BackupSecretDialog(
        title: 'Tạo tệp sao lưu',
        confirmLabel: 'Tạo tệp',
        busyMessage: 'Đang tạo',
        recoveryKey: 'S72U-6QAG-ME59-UVK8-ZTEA-8A5K',
        onSubmit: (_) async => null,
      ),
    );
    final area = find.ancestor(of: find.byType(SelectableText), matching: find.byType(ConstrainedBox)).first;
    expect(tester.getSize(area).height, greaterThanOrEqualTo(48));
  });

  testWidgets('Hồ sơ chữ 200% ở 360 dp: bốn mức vận động không tràn, chọn được', (tester) async {
    usePhoneViewport(tester);
    final state = await _makeState(pack);
    addTearDown(state.dispose);
    await pumpApp(tester, state, testProfileScreen(state), textScale: 2, settle: false);
    await tester.pumpAndSettle();
    expect(find.byType(RadioRow<ActivityLevel>), findsNWidgets(4));
    final veryActive = find.widgetWithText(RadioRow<ActivityLevel>, 'Vận động nhiều');
    await tester.ensureVisible(veryActive);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(veryActive);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final group = tester.widget<RadioGroup<ActivityLevel>>(find.byType(RadioGroup<ActivityLevel>));
    expect(group.groupValue, ActivityLevel.veryActive);
  });

  testWidgets('Chi tiết chất 7 ngày chữ 200% ở 360 dp: nhãn ngày đọc đủ (ngày/tháng hai dòng), không có "…"', (
    tester,
  ) async {
    usePhoneViewport(tester);
    final state = await _makeState(pack);
    addTearDown(state.dispose);
    await pumpApp(tester, state, testNutrientDetailScreen(state, 'magnesium'), textScale: 2, settle: false);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('7 ngày'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('7 ngày'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.text('7 ngày qua'), find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final twoLine = find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('\n/'));
    expect(twoLine, findsNWidgets(7));
  });

  testWidgets('thanh chọn ngày chữ 200% ở 360 dp: nhãn ngắn "Hôm nay", trình đọc màn hình vẫn đọc ngày đầy đủ', (
    tester,
  ) async {
    usePhoneViewport(tester);
    final state = await _makeState(pack);
    addTearDown(state.dispose);
    await pumpWholeWellApp(tester, state, textScale: 2);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // "Hôm nay" ở thanh tab; tên ngày trên thanh trên hiện trọn hoặc ẩn hẳn khi không vừa (D2, sửa 10/12/2026), không
    // co "…"; nhãn đầy đủ "Hôm nay, 3/12" không bị cắt; trình đọc màn hình vẫn đọc ngày đầy đủ.
    expect(find.textContaining('Hôm nay,'), findsNothing);
    expect(tabItem('Hôm nay'), findsOneWidget);
    final title = find.descendant(of: find.byType(AppBar), matching: find.text('Hôm nay'));
    if (title.evaluate().isNotEmpty) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: title, matching: find.byType(RichText)),
      );
      expect(paragraph.didExceedMaxLines, isFalse);
    }
    expect(find.bySemanticsLabel(RegExp('^Hôm nay, ')), findsOneWidget);
  });
}
