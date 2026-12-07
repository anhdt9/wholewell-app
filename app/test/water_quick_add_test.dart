// Ghi nước nhanh (docs/specs/water-quick-add.md): quy tắc gộp các lần chạm liên tiếp.
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/domain/water_quick_add.dart';

final _now = DateTime(2026, 12, 7, 10, 30);

WaterRecord _w(int id, DateTime at, double ml) => WaterRecord(id, at, ml);

void main() {
  test('mức một chạm là 50 ml, gộp trong 5 phút, tối đa 5.000 ml một lần ghi', () {
    expect(waterQuickMl, 50);
    expect(waterMergeWindow, const Duration(minutes: 5));
    expect(waterMaxMl, 5000);
    expect([1.0, 50.0, 5000.0].every(validWaterMl), isTrue);
    expect([null, 0.0, -50.0, 5000.5, double.nan, double.infinity].any(validWaterMl), isFalse);
  });

  test('chưa có lần nào hôm nay: ghi lần mới', () {
    expect(waterMergeTarget(const <WaterRecord>[], _now, 50), isNull);
  });

  test('lần mới nhất cách không quá 5 phút thì gộp vào nó; quá 5 phút thì ghi mới', () {
    final recent = _w(2, _now.subtract(const Duration(minutes: 4, seconds: 59)), 100);
    expect(waterMergeTarget([recent], _now, 50), same(recent));

    final edge = _w(3, _now.subtract(const Duration(minutes: 5)), 100);
    expect(waterMergeTarget([edge], _now, 50), same(edge), reason: 'đúng 5 phút vẫn gộp');

    final old = _w(4, _now.subtract(const Duration(minutes: 5, seconds: 1)), 100);
    expect(waterMergeTarget([old], _now, 50), isNull);
  });

  test('chỉ xét lần mới nhất theo giờ, không theo thứ tự trong danh sách', () {
    final older = _w(1, _now.subtract(const Duration(minutes: 2)), 100);
    final newest = _w(9, _now.subtract(const Duration(minutes: 1)), 200);
    expect(waterMergeTarget([newest, older], _now, 50), same(newest));
    expect(waterMergeTarget([older, newest], _now, 50), same(newest));

    // Lần mới nhất đã quá 5 phút thì không lùi về lần cũ hơn.
    final stale = _w(5, _now.subtract(const Duration(minutes: 30)), 100);
    expect(waterMergeTarget([stale], _now, 50), isNull);
  });

  test('lần mới nhất ở tương lai hoặc gộp xong vượt 5.000 ml: ghi lần mới', () {
    final future = _w(6, _now.add(const Duration(minutes: 1)), 100);
    expect(waterMergeTarget([future], _now, 50), isNull);

    final nearlyFull = _w(7, _now.subtract(const Duration(minutes: 1)), 4980);
    expect(waterMergeTarget([nearlyFull], _now, 50), isNull);
    expect(waterMergeTarget([nearlyFull], _now, 20), same(nearlyFull), reason: 'vừa đủ 5.000 ml vẫn gộp');
  });

  test('việc đã làm giữ đủ để Hoàn tác và báo tổng', () {
    const added = WaterAdded(id: 12, ml: 50, dayTotalMl: 450);
    final merged = WaterMerged(id: 7, ml: 50, dayTotalMl: 500, previousMl: 100, previousAt: _now);
    expect((added.id, added.ml, added.dayTotalMl), (12, 50.0, 450.0));
    expect((merged.id, merged.previousMl, merged.previousAt, merged.dayTotalMl), (7, 100.0, _now, 500.0));
  });
}
