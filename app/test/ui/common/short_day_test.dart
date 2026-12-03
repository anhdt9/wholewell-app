import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/l10n/app_localizations.dart';
import 'package:wholewell/ui/common/common_widgets.dart';

/// Rà tải 2 năm (03/12/2026): món của năm trước hiện cả năm ở Sửa món và bảng Ghi, không trông như ngày năm nay.
void main() {
  final l10n = lookupAppLocalizations(const Locale('vi'));
  final now = DateTime(2026, 12, 3, 14);

  test('fmtShortDay: hôm nay, hôm qua, ngày khác cùng năm, ngày năm khác', () {
    expect(fmtShortDay(l10n, DateTime(2026, 12, 3, 7), now: now), 'hôm nay, 3/12');
    expect(fmtShortDay(l10n, DateTime(2026, 12, 2, 23), now: now), 'hôm qua, 2/12');
    expect(fmtShortDay(l10n, DateTime(2026, 1, 4), now: now), '4/1');
    expect(fmtShortDay(l10n, DateTime(2024, 12, 4, 7), now: now), '4/12/2024');
  });

  test('qua năm mới: hôm qua vẫn là "hôm qua", ngày cũ hơn của năm trước có năm', () {
    final newYear = DateTime(2027, 1, 1, 9);
    expect(fmtShortDay(l10n, DateTime(2026, 12, 31, 22), now: newYear), 'hôm qua, 31/12');
    expect(fmtShortDay(l10n, DateTime(2026, 12, 30), now: newYear), '30/12/2026');
  });
}
