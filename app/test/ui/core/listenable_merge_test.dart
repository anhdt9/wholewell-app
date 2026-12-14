// Listenable.merge gộp theo nguồn.
// (Tách từ `audit_flutter_best_practices_2026_12_09_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/core/listenable_memo.dart';

void main() {
  group('9.1: Listenable.merge gộp theo nguồn', () {
    test('cùng nguồn trả lại đúng bản gộp; đổi ViewModel thì gộp lại và nghe nguồn mới', () {
      final a = ValueNotifier(0);
      final b = ValueNotifier(0);
      final c = ValueNotifier(0);
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      addTearDown(c.dispose);
      final memo = ListenableMemo();
      final first = memo([a, b]);
      expect(identical(memo([a, b]), first), isTrue);
      final second = memo([c, b]);
      expect(identical(second, first), isFalse);
      var heard = 0;
      void listener() => heard++;
      second.addListener(listener);
      addTearDown(() => second.removeListener(listener));
      c.value++;
      b.value++;
      expect(heard, 2);
    });
  });
}
