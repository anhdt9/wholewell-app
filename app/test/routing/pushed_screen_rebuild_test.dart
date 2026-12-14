// Màn mở bằng Navigator.push không đăng ký lại vào ViewModel đã hủy.
// (Tách từ `audit_flutter_best_practices_2026_12_08_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/app_locale.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/food/view_models/edit_food_view_model.dart';
import 'package:wholewell/ui/food/view_models/food_portion_view_model.dart';
import 'package:wholewell/ui/food/widgets/edit_food_screen.dart';
import 'package:wholewell/ui/food/widgets/food_portion_screen.dart';

import '../../testing/fakes/fake_food_repository.dart';
import '../../testing/fakes/fake_journal_day_repository.dart';
import '../../testing/fakes/fake_settings_repository.dart';
import '../helpers/pump_app.dart';

/// App tối giản đổi được Sáng/Tối: dựng lại với chế độ khác là `Navigator` cập nhật như khi đổi giao diện trong app.
Widget _app(Widget home, {ThemeMode mode = ThemeMode.light}) => MaterialApp(
  locale: appLocale,
  supportedLocales: appSupportedLocales,
  localizationsDelegates: appLocalizationsDelegates,
  theme: buildWholeWellTheme(Brightness.light),
  darkTheme: buildWholeWellTheme(Brightness.dark),
  themeMode: mode,
  home: home,
);

/// Màn gọi như `AddFoodScreen`, `DiaryEntryTile`: mở bằng `Navigator.push`, hủy ViewModel trong `finally`.
class _PushHost extends StatelessWidget {
  const _PushHost({required this.screen, required this.viewModel});

  final Widget Function() screen;
  final ChangeNotifier viewModel;

  Future<void> _open(BuildContext context) async {
    try {
      await Navigator.of(context).push<Object?>(MaterialPageRoute(builder: (_) => screen()));
    } finally {
      viewModel.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TextButton(onPressed: () => unawaited(_open(context)), child: const Text('Mở')),
    ),
  );
}

/// Mở màn, đóng, rồi dựng lại app (đổi sang Tối) khi màn còn đang chạy hiệu ứng đóng.
Future<void> _closeThenRebuildApp(WidgetTester tester, _PushHost host) async {
  await tester.pumpWidget(_app(host));
  await tester.tap(find.text('Mở'));
  await tester.pumpAndSettle();
  tester.state<NavigatorState>(find.byType(Navigator)).pop();
  await tester.pump();
  await tester.pumpWidget(_app(host, mode: ThemeMode.dark));
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  expect(find.text('Mở'), findsOneWidget);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('mục 3.2: màn mở bằng Navigator.push, app dựng lại khi màn đang đóng', () {
    final at = DateTime(2026, 12, 8, 12);

    testWidgets('Sửa món: không đăng ký lại vào ViewModel đã hủy', (tester) async {
      final vm = EditFoodViewModel(
        food: FakeFoodRepository(),
        settings: FakeSettingsRepository(),
        journalDay: FakeJournalDayRepository(),
        entry: FoodEntry(
          id: 3,
          at: at,
          day: dayKey(at),
          meal: Meal.lunch,
          name: 'Cơm',
          foodRef: 'fdc:1',
          portionUnit: 'Bát',
          portionQty: 1,
          labelBasisQty: null,
          labelBasisUnit: null,
          addedSugarKnown: true,
          packVersion: 'test',
          lines: const [],
        ),
      );
      await _closeThenRebuildApp(
        tester,
        _PushHost(
          screen: () => EditFoodScreen(viewModel: vm),
          viewModel: vm,
        ),
      );
    });

    testWidgets('Chọn khẩu phần: không đăng ký lại vào ViewModel đã hủy', (tester) async {
      final vm = FoodPortionViewModel.custom(
        food: FakeFoodRepository(),
        settings: FakeSettingsRepository(),
        pack: testPack,
        custom: CustomFood(
          id: 7,
          name: 'Bánh',
          portionUnit: 'gói',
          labelBasisQty: 1,
          labelBasisUnit: 'gói',
          createdAt: at,
          archived: false,
          lines: const [],
        ),
        meal: Meal.snack,
        at: at,
      );
      await _closeThenRebuildApp(
        tester,
        _PushHost(
          screen: () => FoodPortionScreen(viewModel: vm),
          viewModel: vm,
        ),
      );
    });
  });
}
