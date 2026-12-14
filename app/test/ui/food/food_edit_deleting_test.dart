// Sửa món đang xóa.
// (Tách từ `audit_flutter_best_practices_2026_12_09_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/data/repositories/journal_day_repository.dart';
import 'package:wholewell/ui/food/view_models/edit_food_view_model.dart';
import 'package:wholewell/ui/food/widgets/edit_food_screen.dart';

import '../../../testing/fakes/fake_food_repository.dart';
import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

/// Xóa mục nhật ký chờ [gate], rồi báo lỗi (màn không đóng, test không phải dựng route trước).
class _GatedDeleteJournal extends FakeJournalDayRepository {
  final gate = Completer<void>();

  @override
  Future<Result<UndoableDelete?>> deleteEntry(JournalEntryRef ref) async {
    await gate.future;
    return const Result.error(StorageException('lỗi giả'));
  }
}

void main() {
  testWidgets('9.1: Sửa món đang xóa: ✕ tắt, không đóng màn giữa chừng', (tester) async {
    final at = DateTime(2026, 12, 9, 12);
    final journal = _GatedDeleteJournal();
    final vm = EditFoodViewModel(
      food: FakeFoodRepository(),
      settings: FakeSettingsRepository(),
      journalDay: journal,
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
    addTearDown(vm.dispose);
    await pumpScreen(tester, EditFoodScreen(viewModel: vm));
    await tester.ensureVisible(find.text('Xóa khỏi nhật ký'));
    await tester.tap(find.text('Xóa khỏi nhật ký'));
    await tester.pump();
    expect(vm.delete.running, isTrue);
    final close = tester.widget<IconButton>(
      find.descendant(of: find.byType(AppBar), matching: find.byType(IconButton)).first,
    );
    expect(close.onPressed, isNull);
    journal.gate.complete();
    await tester.pumpAndSettle();
  });
}
