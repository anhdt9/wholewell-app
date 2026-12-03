// Chất vừa bị đánh dấu vượt giới hạn gần nhất (đặc tả ui-fixes-batch-1, mục 6).
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/latest_ul_crossing.dart';

/// Cách cũ (gọi engine trên từng phần đầu danh sách), giữ làm bản đối chiếu cho cách tìm nhị phân (rà soát logic
/// 03/12/2026, mục 9).
UlFlag? _reference(ReferencePack pack, Profile profile, List<IntakeItem> dayItems, List<UlFlag> flags) {
  if (flags.isEmpty) return null;
  if (flags.length == 1) return flags.first;
  final wanted = {for (final f in flags) f.nutrientId};
  final sorted = [...dayItems]
    ..sort((a, b) {
      final ta = a.at;
      final tb = b.at;
      if (ta == null || tb == null) return (ta == null ? 0 : 1) - (tb == null ? 0 : 1);
      return ta.compareTo(tb);
    });
  final firstIndex = <String, int>{};
  for (var k = 1; k <= sorted.length && firstIndex.length < wanted.length; k++) {
    for (final f in checkUlDay(pack, profile, sorted.sublist(0, k))) {
      if (wanted.contains(f.nutrientId)) firstIndex.putIfAbsent(f.nutrientId, () => k);
    }
  }
  int indexOf(UlFlag f) => firstIndex[f.nutrientId] ?? sorted.length + 1;
  return flags.reduce((best, f) {
    final c = indexOf(f).compareTo(indexOf(best));
    if (c != 0) return c > 0 ? f : best;
    return f.percentOver > best.percentOver ? f : best;
  });
}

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

  /// Ngày có [n] mục: món nhỏ, vài lần uống bổ sung; [crossAtEnd]: hai chất cùng vượt ở mục cuối.
  List<IntakeItem> day(Random r, int n, {bool crossAtEnd = false}) => [
    for (var i = 0; i < n; i++)
      IntakeItem(
        label: 'Mục $i',
        source: i.isEven ? IntakeSource.food : IntakeSource.supplement,
        at: i % 17 == 0 ? null : DateTime(2026, 11, 30).add(Duration(minutes: r.nextInt(24 * 60))),
        nutrients: {
          'zinc': r.nextDouble() * (crossAtEnd ? 0.02 : 4),
          'iron': r.nextDouble() * (crossAtEnd ? 0.02 : 4),
          'vitC': r.nextDouble() * 20,
        },
      ),
    if (crossAtEnd) dose('Cuối', 23, {'zinc': 60, 'iron': 60}),
  ];

  test('cùng kết quả với cách cũ trên dữ liệu ngẫu nhiên, kể cả hai chất cùng vượt ở một mục', () {
    final r = Random(7);
    var compared = 0;
    for (var round = 0; round < 60; round++) {
      final items = day(r, 5 + r.nextInt(60), crossAtEnd: round % 5 == 0);
      final flags = checkUlDay(pack, profile, items);
      if (flags.length < 2) continue;
      compared++;
      expect(
        latestUlCrossing(pack, profile, items, flags)?.nutrientId,
        _reference(pack, profile, items, flags)?.nutrientId,
        reason: 'vòng $round',
      );
    }
    expect(compared, greaterThan(10));
  });

  test('đo: 100, 500, 1.000 mục, hai chất cùng vượt ở mục cuối', () {
    final r = Random(1);
    for (final n in [100, 500, 1000]) {
      final items = day(r, n, crossAtEnd: true);
      final flags = checkUlDay(pack, profile, items);
      expect(flags.length, greaterThanOrEqualTo(2));
      final sw = Stopwatch()..start();
      final fast = latestUlCrossing(pack, profile, items, flags);
      final fastMs = sw.elapsedMilliseconds;
      sw.reset();
      final ref = _reference(pack, profile, items, flags);
      final refMs = sw.elapsedMilliseconds;
      expect(fast?.nutrientId, ref?.nutrientId);
      // In số đo để so trước và sau (nghiệm thu mục 9), không phải log của app.
      // ignore: avoid_print
      print('latestUlCrossing $n mục: tìm nhị phân $fastMs ms, cách cũ $refMs ms');
    }
  });
}
