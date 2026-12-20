// DriSubject (tuổi, giới, giai đoạn) cho cùng nhóm tham chiếu và giới hạn an toàn như hồ sơ đầy đủ (đặc tả
// kho-dung-chung: người nhà chỉ có hồ sơ vắn tắt). Không đổi cách tính, không đổi fixtures.
import 'dart:convert';
import 'dart:io';

import 'package:health_engine/health_engine.dart';
import 'package:test/test.dart';

void main() {
  final pack = ReferencePack.fromJson(
    jsonDecode(File('assets/reference_pack.json').readAsStringSync()) as Map<String, dynamic>,
  );

  test('cùng tuổi, giới: nhóm và giới hạn của DriSubject giống hồ sơ đầy đủ, mọi chất, tuổi 18–120', () {
    for (final sex in Sex.values) {
      for (var age = 18; age <= 120; age++) {
        final full = Profile(ageYears: age, sex: sex, heightCm: 160, weightKg: 55);
        final brief = DriSubject(ageYears: age, sex: sex);
        expect(driGroupFor(pack, brief), driGroupFor(pack, full), reason: '$sex $age');
        for (final id in pack.nutrients.keys) {
          expect(ulFor(pack, brief, id), ulFor(pack, full, id), reason: '$sex $age $id');
        }
      }
    }
  });

  test('kiểm lịch vượt giới hạn: DriSubject cho cùng cờ như hồ sơ đầy đủ', () {
    const items = [
      IntakeItem(label: 'D3', source: IntakeSource.supplement, nutrients: {'vitD': 150}),
      IntakeItem(label: 'Mg', source: IntakeSource.supplement, nutrients: {'magnesium': 500}),
    ];
    for (final age in const [18, 30, 50, 66, 70, 71, 90]) {
      final full = checkUlSchedule(pack, Profile(ageYears: age, sex: Sex.female, heightCm: 158, weightKg: 50), items);
      final brief = checkUlSchedule(pack, DriSubject(ageYears: age, sex: Sex.female), items);
      expect(
        [for (final f in brief) (f.nutrientId, f.amount, f.ul)],
        [for (final f in full) (f.nutrientId, f.amount, f.ul)],
      );
      expect(brief, isNotEmpty);
    }
  });
}
