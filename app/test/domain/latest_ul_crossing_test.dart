// Chất vừa bị đánh dấu vượt giới hạn gần nhất (đặc tả ui-fixes-batch-1, mục 6).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/latest_ul_crossing.dart';

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());
  const profile = Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65);

  IntakeItem dose(String label, int hour, Map<String, double> amounts) =>
      IntakeItem(label: label, source: IntakeSource.supplement, at: DateTime(2026, 11, 30, hour), nutrients: amounts);

  test('nhiều chất vượt: chọn chất bắt đầu vượt muộn nhất, dù ghi trước hay sau trong danh sách', () {
    final items = [
      dose('Kẽm', 19, {'zinc': 80}),
      dose('Sắt', 8, {'iron': 60}),
    ];
    final flags = checkUlDay(pack, profile, items);
    expect({for (final f in flags) f.nutrientId}, {'zinc', 'iron'});
    expect(latestUlCrossing(pack, profile, items, flags)?.nutrientId, 'zinc');
  });

  test('chất vượt nhờ lần ghi sau cùng: lần sắt thứ hai lúc 21:00 làm sắt vượt muộn hơn kẽm', () {
    final items = [
      dose('Sắt', 8, {'iron': 30}),
      dose('Kẽm', 12, {'zinc': 80}),
      dose('Sắt', 21, {'iron': 30}),
    ];
    final flags = checkUlDay(pack, profile, items);
    expect(latestUlCrossing(pack, profile, items, flags)?.nutrientId, 'iron');
  });

  test('cùng một lần ghi làm hai chất vượt: chọn % vượt cao hơn', () {
    final items = [
      dose('Tổng hợp', 8, {'zinc': 50, 'iron': 90}),
    ];
    final flags = checkUlDay(pack, profile, items);
    final pick = latestUlCrossing(pack, profile, items, flags)!;
    final best = flags.reduce((a, b) => a.percentOver >= b.percentOver ? a : b);
    expect(pick.nutrientId, best.nutrientId);
  });

  test('không có cờ thì null; một cờ thì trả cờ đó', () {
    expect(latestUlCrossing(pack, profile, const [], const []), isNull);
    final items = [
      dose('Sắt', 8, {'iron': 60}),
    ];
    final flags = checkUlDay(pack, profile, items);
    expect(latestUlCrossing(pack, profile, items, flags), same(flags.single));
  });
}
