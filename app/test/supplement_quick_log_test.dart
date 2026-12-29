// Ghi nhanh lần uống bổ sung (docs/specs/supplement-quick-log.md): luồng thật từ Hôm nay qua bảng Ghi, nút "Ghi" trên
// từng sản phẩm. ViewModel và trường hợp lỗi, chạm hai lần: test/ui/supplements/supplement_dose_test.dart.
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/domain/dose_lines.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/design_system/tokens.dart';

import 'helpers/pump_app.dart';

Future<AppBootstrap> _state(ReferencePack pack) async {
  final state = testApp(pack: pack, repo: memoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active),
  );
  return state;
}

IngredientDraft _ing(String nutrient, double amount) => IngredientDraft(
  nutrientId: nutrient,
  form: 'unknown',
  amountPerServing: amount,
  unit: 'mg',
  labelAmount: amount,
  labelUnit: 'mg',
  origin: IngredientOrigin.manual,
  confirmed: true,
);

Future<int> _product(
  AppBootstrap state,
  String name,
  List<IngredientDraft> ingredients, {
  double? box = 30,
  String? expiry,
}) => state.createProductWithIngredientsAndBox(
  name: name,
  countUnit: CountUnit.tablet,
  unitsPerServing: 1,
  ingredients: ingredients,
  initialBoxRemaining: box,
  initialBoxExpiryMonth: expiry,
);

/// Nút ghi nhanh của sản phẩm [name] (theo nhãn trình đọc màn hình).
Finder _quick(String name) => find.bySemanticsLabel('Ghi 1 khẩu phần $name');

/// Ghi → Bổ sung: tới bước chọn sản phẩm (2 lần chạm).
Future<void> _openChooser(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Ghi'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Bổ sung').last);
  await tester.pumpAndSettle();
  expect(find.text('Chọn sản phẩm'), findsOneWidget);
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  testWidgets('3 lần chạm: 1 khẩu phần, giờ hiện tại, cùng dòng chất như màn nhập; thông báo một nút Hoàn tác', (
    tester,
  ) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await _product(state, 'Kẽm 15', [_ing('zinc', 15)]);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    await _openChooser(tester);
    final semantics = tester.ensureSemantics();
    expect(_quick('Kẽm 15'), findsOneWidget);
    await tester.tap(_quick('Kẽm 15'));
    await tester.pumpAndSettle();
    semantics.dispose();

    expect(find.text('Chọn sản phẩm'), findsNothing, reason: 'màn chọn đóng');
    final dose = (await state.dayData()).doses.single;
    expect(dose.servings, 1);
    expect(dose.name, 'Kẽm 15');
    expect(clock.now().difference(dose.at).inMinutes.abs(), lessThanOrEqualTo(1));
    final ingredients = (await state.journal.allProductIngredients())[dose.productId]!;
    expect(
      [for (final l in dose.lines) l.amounts],
      [for (final l in doseLinesFromIngredients(pack, ingredients, 1)) l.amounts],
    );
    expect((await state.allProducts()).single.validRemaining, 29);

    final snack = find.byType(SnackBar);
    expect(snack, findsOneWidget);
    expect(find.descendant(of: snack, matching: find.text('Hoàn tác')), findsOneWidget);
    expect(
      find.descendant(of: snack, matching: find.byType(SnackBarAction)),
      findsOneWidget,
      reason: 'một nút (C1)',
    );
    expect(find.descendant(of: snack, matching: find.text('Sửa')), findsNothing);
  });

  testWidgets('sản phẩm chưa có hộp: thông báo nhỏ và bảng cảnh báo ghi "Chưa có hộp", không phải "Kho đã hết"', (
    tester,
  ) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await _product(state, 'Magie', [_ing('magnesium', 200)], box: null);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    await _openChooser(tester);
    await tester.tap(find.text('Ghi').last);
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(SnackBar), matching: find.textContaining(' · Chưa có hộp')), findsOneWidget);
    expect(find.textContaining('Kho đã hết'), findsNothing);

    // Lần thứ hai: 400 mg, vượt giới hạn magie từ viên bổ sung.
    await _openChooser(tester);
    await tester.tap(find.text('Ghi').last);
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    expect(find.descendant(of: sheet, matching: find.text('Vừa vượt giới hạn an toàn')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('Chưa có hộp')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('Kho đã hết')), findsNothing);
  });

  testWidgets('Hoàn tác trên thông báo nhỏ xóa lần uống và trả lại kho', (tester) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await _product(state, 'Kẽm 15', [_ing('zinc', 15)]);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    await _openChooser(tester);
    await tester.tap(find.text('Ghi').last);
    await tester.pumpAndSettle();
    expect((await state.dayData()).doses, hasLength(1));

    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    expect((await state.dayData()).doses, isEmpty);
    expect((await state.allProducts()).single.validRemaining, 30);
  });

  testWidgets('vượt giới hạn: bảng cảnh báo, không có thông báo nhỏ; Hoàn tác lần ghi xóa lần uống', (tester) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await _product(state, 'Magie Cao', [_ing('magnesium', 400)]);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    await _openChooser(tester);
    await tester.tap(find.text('Ghi').last);
    await tester.pumpAndSettle();
    expect(find.text('Vừa vượt giới hạn an toàn'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect((await state.dayData()).doses, hasLength(1));

    await tester.tap(find.text('Hoàn tác lần ghi'));
    await tester.pumpAndSettle();
    expect((await state.dayData()).doses, isEmpty);
  });

  testWidgets('chỉ còn hộp hết hạn: đóng hộp thoại thì không ghi; Không trừ giữ kho; Trừ trừ hộp hết hạn', (
    tester,
  ) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await _product(state, 'Kẽm Cũ', [_ing('zinc', 15)], box: 10, expiry: '2020-01');
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    await _openChooser(tester);
    await tester.tap(find.text('Ghi').last);
    await tester.pumpAndSettle();
    expect(find.text('Trừ vào hộp đã hết hạn?'), findsOneWidget);
    await tester.tapAt(tester.getTopLeft(find.byType(Scaffold).first) + const Offset(5, 5)); // chạm ngoài hộp thoại
    await tester.pumpAndSettle();
    expect(find.text('Trừ vào hộp đã hết hạn?'), findsNothing);
    expect(find.text('Chọn sản phẩm'), findsOneWidget, reason: 'ở lại màn chọn');
    expect((await state.dayData()).doses, isEmpty);

    await tester.tap(find.text('Ghi').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Không trừ'));
    await tester.pumpAndSettle();
    expect((await state.dayData()).doses, hasLength(1));
    expect((await state.allProducts()).single.expiredRemaining, 10);

    await _openChooser(tester);
    await tester.tap(find.text('Ghi').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trừ'));
    await tester.pumpAndSettle();
    expect((await state.dayData()).doses, hasLength(2));
    expect((await state.allProducts()).single.expiredRemaining, 9);
  });

  testWidgets('sản phẩm chưa có thành phần: không có nút Ghi, chạm dòng mở màn nhập', (tester) async {
    final state = await _state(pack);
    addTearDown(state.dispose);
    await _product(state, 'Viên mới', const []);
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    await _openChooser(tester);
    final semantics = tester.ensureSemantics();
    expect(_quick('Viên mới'), findsNothing);
    semantics.dispose();
    expect(find.byIcon(AppIcons.chevronRight), findsWidgets);
    await tester.tap(find.text('Viên mới'));
    await tester.pumpAndSettle();
    expect(find.text('Lưu'), findsWidgets);
    expect((await state.dayData()).doses, isEmpty);
  });

  testWidgets('chữ 200%, màn 360 dp: không tràn, nút ghi nhanh đủ vùng chạm và nằm dưới tên', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final state = await _state(pack);
    addTearDown(state.dispose);
    await _product(state, 'Vitamin tổng hợp cho người lớn loại dài', [_ing('zinc', 15)]);
    await pumpWholeWellApp(tester, state, textScale: 2);
    await tester.pumpAndSettle();

    await _openChooser(tester);
    expect(tester.takeException(), isNull);
    final button = find.widgetWithText(FilledButton, 'Ghi');
    final size = tester.getSize(button);
    expect(size.height, greaterThanOrEqualTo(AppSize.minTarget));
    expect(size.width, greaterThanOrEqualTo(AppSize.minTarget));
    final name = find.text('Vitamin tổng hợp cho người lớn loại dài');
    expect(tester.getTopLeft(button).dy, greaterThan(tester.getBottomLeft(name).dy - 1));
    final nameBox = tester.renderObject<RenderParagraph>(name);
    expect(nameBox.didExceedMaxLines, isFalse);
  });
}
