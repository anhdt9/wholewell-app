// Sửa đơn vị đếm và khẩu phần của sản phẩm đang dùng (đặc tả, thiết kế product-serving-edit): chữ phụ giải thích ở màn
// Sửa sản phẩm. Phần quy đổi lịch và lần uống ở packages/journal_db/test/product_serving_edit_test.dart.
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/supplements/view_models/product_info_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/product_info_screen.dart';

import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../helpers/pump_app.dart';

const _vitC = Product(7, 'Vitamin C', CountUnit.tablet, 1);

const _servingNote =
    'Xem dòng "Serving Size" trên nhãn. Không phải số viên bạn uống. '
    'Lịch và các lần đã uống giữ nguyên số viên. Lần uống tới tính lượng chất theo số mới.';
const _unitNote = 'Số còn lại trong hộp và số mỗi lần giữ nguyên, chỉ đổi tên đơn vị.';
const _kindNote = '$_unitNote Kiểm lại số còn lại trong hộp.';

Finder get _servingField => find.widgetWithText(TextField, 'Lượng trên nhãn tính cho mấy viên?');

/// Chạm "Sửa" ở dòng "Nhãn ghi lượng cho …": dòng đổi thành ô nhập.
Future<void> _openServing(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Sửa'));
  await tester.tap(find.text('Sửa'));
  await tester.pumpAndSettle();
}

Future<void> _chooseUnit(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(DropdownMenu<CountUnit>, 'Đơn vị đếm'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

void main() {
  test('ViewModel: chỉ giải thích khi sửa sản phẩm đang dùng và số, đơn vị khác lúc mở', () async {
    final repo = FakeSupplementRepository()..inUse.add(_vitC.id);
    final vm = ProductInfoViewModel(supplements: repo, editing: _vitC);
    addTearDown(vm.dispose);
    expect(vm.servingChange('2'), isNull, reason: 'chưa đọc xong');
    await pumpEventQueue();
    expect(vm.inUse, isTrue);
    expect(vm.servingChange('2'), 2);
    expect(vm.servingChange('1,0'), isNull, reason: 'đúng số cũ');
    expect(vm.servingChange('0'), isNull);
    expect(vm.servingChange('abc'), isNull);
    expect(vm.countUnitChange(CountUnit.tablet), isNull);
    expect(vm.countUnitChange(CountUnit.softgel), CountUnitChange.sameKind);
    expect(vm.countUnitChange(CountUnit.g), CountUnitChange.otherKind);

    final unused = ProductInfoViewModel(supplements: FakeSupplementRepository(), editing: _vitC);
    addTearDown(unused.dispose);
    await pumpEventQueue();
    expect(unused.inUse, isFalse);
    expect(unused.servingChange('2'), isNull);
    expect(unused.countUnitChange(CountUnit.g), isNull);

    final create = ProductInfoViewModel(supplements: repo);
    addTearDown(create.dispose);
    await pumpEventQueue();
    expect(create.servingChange('2'), isNull);
    expect(create.countUnitChange(CountUnit.g), isNull);
  });

  testWidgets('màn Sửa sản phẩm đang dùng: đổi khẩu phần, đơn vị đếm thì hiện chữ phụ; về số cũ thì ẩn', (
    tester,
  ) async {
    final repo = FakeSupplementRepository()..inUse.add(_vitC.id);
    final vm = ProductInfoViewModel(supplements: repo, editing: _vitC);
    addTearDown(vm.dispose);
    await pumpScreen(tester, ProductInfoScreen(viewModel: vm));
    expect(find.text(_servingNote), findsNothing);
    expect(find.text(_unitNote), findsNothing);

    await _openServing(tester);
    await tester.enterText(_servingField, '2');
    await tester.pump();
    expect(find.text(_servingNote), findsOneWidget);

    await tester.enterText(_servingField, '1');
    await tester.pump();
    expect(find.text(_servingNote), findsNothing);

    await _chooseUnit(tester, 'viên nang mềm');
    expect(find.text(_unitNote), findsOneWidget);
    await _chooseUnit(tester, 'g');
    expect(find.text(_kindNote), findsOneWidget);

    // Từ viên sang g: số cũ bị bỏ; chữ ở ô theo đơn vị mới.
    final grams = find.widgetWithText(TextField, 'Lượng trên nhãn tính cho bao nhiêu g?');
    expect(tester.widget<TextField>(grams).controller!.text, isEmpty);
    await tester.enterText(grams, '5');
    await tester.pump();
    expect(find.textContaining('giữ nguyên số g.'), findsOneWidget);

    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(repo.calls.last, 'updateProduct:7:Vitamin C:g:5.0:null');
  });

  testWidgets('màn Sửa sản phẩm chưa dùng: không có chữ phụ giải thích', (tester) async {
    final vm = ProductInfoViewModel(supplements: FakeSupplementRepository(), editing: _vitC);
    addTearDown(vm.dispose);
    await pumpScreen(tester, ProductInfoScreen(viewModel: vm));
    await _openServing(tester);
    await tester.enterText(_servingField, '2');
    await _chooseUnit(tester, 'g');
    expect(find.text(_servingNote), findsNothing);
    expect(find.text(_kindNote), findsNothing);
  });

  testWidgets('chữ 200% ở 360 dp: chữ phụ giải thích xuống dòng, không bị cắt', (tester) async {
    usePhoneViewport(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final repo = FakeSupplementRepository()..inUse.add(_vitC.id);
    final vm = ProductInfoViewModel(supplements: repo, editing: _vitC);
    addTearDown(vm.dispose);
    await pumpScreen(tester, ProductInfoScreen(viewModel: vm));
    await _openServing(tester);
    await tester.enterText(_servingField, '2');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final note = find.text(_servingNote);
    await tester.ensureVisible(note);
    expect(tester.renderObject<RenderParagraph>(note).didExceedMaxLines, isFalse);

    await tester.ensureVisible(find.widgetWithText(DropdownMenu<CountUnit>, 'Đơn vị đếm'));
    await _chooseUnit(tester, 'g');
    expect(tester.takeException(), isNull);
    expect(tester.renderObject<RenderParagraph>(find.text(_kindNote)).didExceedMaxLines, isFalse);
  });
}
