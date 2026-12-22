import 'package:fake_async/fake_async.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/app_locale.dart';
import 'package:wholewell/data/repositories/supplement_repository.dart';
import 'package:wholewell/ui/design_system/tokens.dart' show buildWholeWellTheme;
import 'package:wholewell/ui/supplements/view_models/product_info_view_model.dart';
import 'package:wholewell/ui/supplements/widgets/product_info_screen.dart';

import '../../../testing/fakes/fake_dsld_repository.dart';
import '../../helpers/pump_app.dart';
import '../../../testing/fakes/fake_schedule_repositories.dart';

/// Gợi ý tên hãng ở ô "Tên sản phẩm" (đặc tả và thiết kế brand-suggest, duyệt 09/12/2026).
const _brands = [
  'Sports Research',
  'SportsResearch',
  'Sports Pro Resolve',
  'Research Labs',
  'NOW',
  'NOW Foods',
  'Nature’s Truth',
];

FakeDsldRepository _dsld() => FakeDsldRepository()..brands = _brands;

SupplementRepository _supplements() => testApp(pack: testPack, repo: memoryJournalRepository()).supplementRepository;

List<String> _names(ProductInfoViewModel vm) => [for (final s in vm.brandSuggestions) s.brand];

void main() {
  // Rà soát luồng màn hình 17/12/2026, mục 4.1.
  test('chọn hãng giữ phần tên sản phẩm phía sau, chỉ thay phần đầu đang gõ của hãng', () {
    ProductInfoViewModel named(String typed) {
      final vm = ProductInfoViewModel(supplements: FakeSupplementRepository(), dsld: FakeDsldRepository());
      addTearDown(vm.dispose);
      vm.nameChanged(typed);
      return vm;
    }

    expect(named('now f').chooseBrand('NOW Foods'), 'NOW Foods ');
    expect(named('now f Magie 400').chooseBrand('NOW Foods'), 'NOW Foods Magie 400');
    expect(named('NOW Foods Magie').chooseBrand('NOW Foods'), 'NOW Foods Magie');
    expect(named('').chooseBrand('Solgar'), 'Solgar ');
  });

  group('ViewModel', () {
    test('chữ tìm: từ đầu tên, tối đa 3 từ, ít nhất 2 ký tự; dấu cách cuối', () {
      expect(brandQueryOf(''), isNull);
      expect(brandQueryOf('s'), isNull);
      expect(brandQueryOf('  s  '), isNull);
      expect(brandQueryOf('sp'), (query: 'sp', endsWithSpace: false));
      expect(brandQueryOf('sports '), (query: 'sports', endsWithSpace: true));
      expect(brandQueryOf('  Sports   Research  Creatine Mono'), (
        query: 'Sports Research Creatine',
        endsWithSpace: true,
      ));
    });

    test('chờ 250 ms sau lần gõ cuối mới tìm; gõ nhanh chỉ tìm một lần', () {
      fakeAsync((async) {
        final dsld = _dsld();
        final vm = ProductInfoViewModel(supplements: _supplements(), dsld: dsld);
        vm
          ..nameChanged('sp')
          ..nameChanged('spo');
        async.elapse(const Duration(milliseconds: 200));
        vm.nameChanged('SPORTS');
        async.elapse(const Duration(milliseconds: 200));
        expect(dsld.brandQueries, isEmpty);
        async.elapse(const Duration(milliseconds: 60));
        expect(dsld.brandQueries, ['SPORTS']);
        expect(_names(vm), ['Sports Pro Resolve', 'Sports Research', 'SportsResearch']);
        final first = vm.brandSuggestions.first;
        expect((first.matchStart, first.matchLength), (0, 6));
        vm.dispose();
      });
    });

    test('dưới 2 ký tự, không có thư viện, thư viện lỗi: không gợi ý, không báo lỗi', () {
      fakeAsync((async) {
        final dsld = _dsld();
        final vm = ProductInfoViewModel(supplements: _supplements(), dsld: dsld)..nameChanged('s');
        async.elapse(const Duration(seconds: 1));
        expect(dsld.brandQueries, isEmpty);
        expect(vm.brandSuggestions, isEmpty);

        dsld.brandError = Exception('hỏng');
        vm.nameChanged('sports');
        async.elapse(const Duration(seconds: 1));
        expect(vm.brandSuggestions, isEmpty);

        final noLibrary = ProductInfoViewModel(supplements: _supplements())..nameChanged('sports');
        async.elapse(const Duration(seconds: 1));
        expect(noLibrary.brandSuggestions, isEmpty);
        vm.dispose();
        noLibrary.dispose();
      });
    });

    test('chọn hãng: chữ mới "{hãng} ", không xổ lại khi đầu tên vẫn là hãng đó; sửa vào hãng thì gợi ý lại', () {
      fakeAsync((async) {
        final dsld = _dsld();
        final vm = ProductInfoViewModel(supplements: _supplements(), dsld: dsld)..nameChanged('sports');
        async.elapse(const Duration(milliseconds: 300));
        expect(vm.brandSuggestions, isNotEmpty);
        expect(vm.chooseBrand('Sports Research'), 'Sports Research ');
        expect(vm.brandSuggestions, isEmpty);
        final asked = dsld.brandQueries.length;
        vm.nameChanged('Sports Research Creatine');
        async.elapse(const Duration(milliseconds: 300));
        expect(vm.brandSuggestions, isEmpty);
        expect(dsld.brandQueries, hasLength(asked), reason: 'không tìm lại');
        vm.nameChanged('Sports Re');
        async.elapse(const Duration(milliseconds: 300));
        expect(_names(vm), ['Sports Research']);
        vm.dispose();
      });
    });

    test('đầu tên đã trùng hẳn một hãng: có dấu cách hoặc không còn hãng dài hơn thì không xổ', () {
      fakeAsync((async) {
        final vm = ProductInfoViewModel(supplements: _supplements(), dsld: _dsld())..nameChanged('now');
        async.elapse(const Duration(milliseconds: 300));
        expect(_names(vm), ['NOW', 'NOW Foods'], reason: 'còn "NOW Foods" để gợi ý');
        vm.nameChanged('now ');
        async.elapse(const Duration(milliseconds: 300));
        expect(vm.brandSuggestions, isEmpty, reason: 'đã gõ xong tên hãng NOW');
        vm.nameChanged('Sports Research');
        async.elapse(const Duration(milliseconds: 300));
        expect(vm.brandSuggestions, isEmpty, reason: 'không còn hãng nào dài hơn');
        vm.dispose();
      });
    });

    test('đóng danh sách: chạm lại ô với cùng chữ không xổ; gõ tiếp thì gợi ý lại; tên điền sẵn gợi ý khi chạm', () {
      fakeAsync((async) {
        final vm = ProductInfoViewModel(supplements: _supplements(), dsld: _dsld(), initialName: 'SPORTS');
        expect(vm.brandSuggestions, isEmpty, reason: 'chưa chạm ô');
        vm.nameFocused('SPORTS');
        async.elapse(const Duration(milliseconds: 300));
        expect(vm.brandSuggestions, hasLength(3));
        vm.dismissBrandSuggestions();
        expect(vm.brandSuggestions, isEmpty);
        vm.nameFocused('SPORTS');
        async.elapse(const Duration(milliseconds: 300));
        expect(vm.brandSuggestions, isEmpty);
        vm.nameChanged('SPORTS R');
        async.elapse(const Duration(milliseconds: 300));
        expect(_names(vm), ['Sports Research']);
        vm.dispose();
      });
    });
  });

  group('màn Sản phẩm mới', () {
    Finder sourceLine() => find.text('Tên hãng từ thư viện DSLD');
    Finder row(String brand) => find.bySemanticsLabel('Chọn hãng $brand');
    EditableTextState nameField(WidgetTester tester) =>
        tester.state<EditableTextState>(find.byType(EditableText).first);

    Future<ProductInfoViewModel> pump(WidgetTester tester, {String? name}) async {
      usePhoneViewport(tester);
      final vm = ProductInfoViewModel(supplements: _supplements(), dsld: _dsld(), initialName: name);
      addTearDown(vm.dispose);
      await pumpScreen(tester, ProductInfoScreen(viewModel: vm));
      return vm;
    }

    Future<void> type(WidgetTester tester, String text) async {
      await tester.enterText(find.byType(TextField).first, text);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
    }

    testWidgets('gõ phần đầu tên hãng: danh sách dưới ô, phần khớp đậm, dòng nguồn cuối', (tester) async {
      await pump(tester);
      await type(tester, 'SPORTS');
      expect(row('Sports Research'), findsOneWidget);
      expect(row('SportsResearch'), findsOneWidget);
      expect(sourceLine(), findsOneWidget);
      // Danh sách nằm dưới ô tên, rộng bằng ô.
      final field = tester.getRect(find.byType(TextField).first);
      final list = tester.getRect(find.ancestor(of: sourceLine(), matching: find.byType(Material)).first);
      expect(list.top, greaterThanOrEqualTo(field.bottom));
      expect(list.width, field.width);
      // "Sports" (phần khớp) đậm 600, phần còn lại 400.
      final paragraph = tester.renderObject<RenderParagraph>(
        find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == 'Sports Research'),
      );
      final spans = <String, FontWeight?>{};
      paragraph.text.visitChildren((span) {
        if (span is TextSpan && (span.text ?? '').isNotEmpty) spans[span.text!] = span.style?.fontWeight;
        return true;
      });
      expect(spans['Sports'], FontWeight.w600);
      expect(spans[' Research'], isNull, reason: 'theo kiểu chung 400');
      expect(tester.takeException(), isNull);
    });

    testWidgets('chọn hãng: ô thành "{hãng} ", con trỏ cuối, bàn phím vẫn mở; gõ tiếp không xổ lại', (tester) async {
      await pump(tester);
      await type(tester, 'sports');
      await tester.tap(row('Sports Research'));
      await tester.pumpAndSettle();
      final field = nameField(tester);
      expect(field.textEditingValue.text, 'Sports Research ');
      expect(field.textEditingValue.selection, const TextSelection.collapsed(offset: 16));
      expect(field.widget.focusNode.hasFocus, isTrue);
      expect(sourceLine(), findsNothing);

      await type(tester, 'Sports Research Creatine');
      expect(sourceLine(), findsNothing);
    });

    testWidgets('trợ năng: chạm Semantics vào một hãng cũng chọn hãng đó (kiểm toán S24 22/12/2026, mục 8)', (
      tester,
    ) async {
      await pump(tester);
      await type(tester, 'sports');
      final handle = tester.ensureSemantics();
      await tester.pump();
      tester.semantics.tap(find.semantics.byLabel('Chọn hãng Sports Research'));
      await tester.pumpAndSettle();
      expect(nameField(tester).textEditingValue.text, 'Sports Research ');
      handle.dispose();
    });

    testWidgets('chạm ra ngoài thì đóng, ô giữ tiêu điểm; gõ tiếp thì xổ lại', (tester) async {
      await pump(tester);
      await type(tester, 'sports');
      expect(sourceLine(), findsOneWidget);
      await tester.tapAt(const Offset(180, 700));
      await tester.pumpAndSettle();
      expect(sourceLine(), findsNothing);
      expect(nameField(tester).widget.focusNode.hasFocus, isTrue);
      await type(tester, 'sports r');
      expect(row('Sports Research'), findsOneWidget);
    });

    testWidgets('tên điền sẵn: không xổ khi mở màn; chạm vào ô thì gợi ý', (tester) async {
      await pump(tester, name: 'SPORTS');
      expect(sourceLine(), findsNothing);
      await tester.tap(find.byType(TextField).first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(row('Sports Research'), findsOneWidget);
    });

    testWidgets('không có thư viện: ô dùng như thường', (tester) async {
      usePhoneViewport(tester);
      final vm = ProductInfoViewModel(supplements: _supplements());
      addTearDown(vm.dispose);
      await pumpScreen(tester, ProductInfoScreen(viewModel: vm));
      await type(tester, 'sports');
      expect(sourceLine(), findsNothing);
    });

    testWidgets('chữ 200%, 360 dp: mỗi dòng cao ≥ 48 dp, tên dài xuống dòng, không tràn', (tester) async {
      usePhoneViewport(tester);
      final dsld = FakeDsldRepository()
        ..brands = const ['Sports Research', 'Sports Nutrition For Advanced Conditioning'];
      final vm = ProductInfoViewModel(supplements: _supplements(), dsld: dsld);
      addTearDown(vm.dispose);
      await tester.pumpWidget(
        MaterialApp(
          locale: appLocale,
          supportedLocales: appSupportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          theme: buildWholeWellTheme(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: ProductInfoScreen(viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();
      await type(tester, 'sports');
      for (final brand in ['Sports Research', 'Sports Nutrition For Advanced Conditioning']) {
        expect(tester.getSize(row(brand)).height, greaterThanOrEqualTo(48), reason: brand);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('nút Back: lần đầu chỉ đóng danh sách; lần sau mới hỏi "Bỏ thay đổi?"', (tester) async {
      usePhoneViewport(tester);
      final vm = ProductInfoViewModel(supplements: _supplements(), dsld: _dsld());
      addTearDown(vm.dispose);
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => ProductInfoScreen(viewModel: vm),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(
          locale: appLocale,
          supportedLocales: appSupportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          theme: buildWholeWellTheme(Brightness.light),
          routerConfig: router,
        ),
      );
      await tester.pumpAndSettle();
      await type(tester, 'sports');
      expect(sourceLine(), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(sourceLine(), findsNothing);
      expect(find.text('Bỏ thay đổi?'), findsNothing);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Bỏ thay đổi?'), findsOneWidget);
    });
  });
}
