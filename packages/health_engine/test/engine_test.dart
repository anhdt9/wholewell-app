import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:health_engine/health_engine.dart';
import 'package:test/test.dart';

/// Kết quả mong đợi sinh bởi tools/reference_engine.py (bản Python viết độc lập).
final Map<String, dynamic> cases =
    jsonDecode(File('test/fixtures/cases.json').readAsStringSync()) as Map<String, dynamic>;
final Map<String, dynamic> rawPack =
    jsonDecode(File('assets/reference_pack.json').readAsStringSync()) as Map<String, dynamic>;
final ReferencePack pack = ReferencePack.fromJson(rawPack);

ReferencePack buildExtendedPack() {
  final copy = jsonDecode(jsonEncode(rawPack)) as Map<String, dynamic>;
  copy['unitConversions'] = cases['extendedUnitConversions'];
  return ReferencePack.fromJson(copy);
}

final ReferencePack extendedPack = buildExtendedPack();

Profile profileOf(Map<String, dynamic> j) => Profile(
  ageYears: j['age'] as int,
  sex: j['sex'] == 'male' ? Sex.male : Sex.female,
  heightCm: (j['height'] as num).toDouble(),
  weightKg: (j['weight'] as num).toDouble(),
  stage: switch (j['stage'] as String? ?? 'none') {
    'pregnant' => LifeStage.pregnant,
    'lactating' => LifeStage.lactating,
    _ => LifeStage.none,
  },
  gestationWeek: j['gestWeek'] as int?,
  monthsPostpartum: j['monthsPostpartum'] as int?,
  prePregnancyBmi: switch (j['bmi'] as String?) {
    'underweight' => BmiClass.underweight,
    'normal' => BmiClass.normal,
    'overweight' => BmiClass.overweight,
    'obese' => BmiClass.obese,
    _ => null,
  },
  activityLevel: ActivityLevel.values.byName(j['level'] as String? ?? 'inactive'),
);

List<IntakeItem> dayOf(List<dynamic> j) => [
  for (final it in j.cast<Map<String, dynamic>>())
    IntakeItem(
      label: it['label'] as String,
      source: IntakeSource.values.byName(it['source'] as String),
      meal: it['meal'] == null ? null : MealSlot.values.byName(it['meal'] as String),
      at: it['at'] == null ? null : DateTime.parse(it['at'] as String),
      addedSugarKnown: it['addedSugarKnown'] as bool? ?? true,
      energyKnown: it['energyKnown'] as bool? ?? true,
      macrosKnown: it['macrosKnown'] as bool? ?? true,
      entryId: it['entryId'] as String?,
      nutrients: {for (final e in (it['n'] as Map<String, dynamic>).entries) e.key: (e.value as num).toDouble()},
      ulNutrients: it['ulN'] == null
          ? null
          : {for (final e in (it['ulN'] as Map<String, dynamic>).entries) e.key: (e.value as num).toDouble()},
    ),
];

List<WorkoutEntry> workoutsOf(List<dynamic> j) => [
  for (final w in j.cast<Map<String, dynamic>>())
    WorkoutEntry(
      activityCode: w['code'] as String,
      minutes: (w['minutes'] as num).toDouble(),
      day: w['day'] as String?,
      custom: switch (w['custom']) {
        final Map<String, dynamic> c => CustomActivityParams(
          kcalPerHour: (c['kcalPerHour'] as num?)?.toDouble(),
          intensity: WorkoutIntensity.values.byName(c['intensity'] as String),
          muscleStrengthening: c['muscleStrengthening'] as bool? ?? false,
          aerobic: c['aerobic'] as bool? ?? true,
        ),
        _ => null,
      },
      weightKg: (w['weight'] as num?)?.toDouble(),
    ),
];

IntakeLineInput lineInputOf(Map<String, dynamic> j) => IntakeLineInput(
  nutrientId: j['nutrientId'] as String?,
  freeName: j['freeName'] as String?,
  source: IntakeSource.values.byName(j['source'] as String),
  form: j['form'] as String? ?? NutrientForm.unknown,
  amount: (j['amount'] as num).toDouble(),
  unit: LabelUnit.values.byName(j['unit'] as String),
  compoundKind: CompoundKind.values.byName(j['compoundKind'] as String? ?? 'elemental'),
  secondaryFolicAcidUg: (j['secondaryFolicAcidUg'] as num?)?.toDouble(),
);

/// Tỷ lệ phần trăm: null ở bản Python nghĩa là không đánh giá.
void expectPct(double? got, Object? want, double delta, String reason) {
  if (want == null) {
    expect(got, isNull, reason: reason);
  } else {
    expect(got, closeTo((want as num).toDouble(), delta), reason: reason);
  }
}

void expectMacrosMatch(List<MacroShare> got, Map<String, dynamic> want) {
  expect(got.map((s) => s.macro).toSet(), want.keys.toSet());
  for (final s in got) {
    final w = want[s.macro] as Map<String, dynamic>;
    expect(s.grams, closeTo((w['grams'] as num).toDouble(), 1e-7), reason: s.macro);
    expectPct(s.percentEnergy, w['pct'], 1e-7, s.macro);
    expect(s.status?.name, w['status'], reason: s.macro);
  }
}

void expectFlagsMatch(List<UlFlag> got, List<dynamic> rawWant) {
  final want = rawWant.cast<Map<String, dynamic>>();
  expect(got.length, want.length);
  for (var i = 0; i < want.length; i++) {
    final w = want[i];
    expect(got[i].nutrientId, w['id']);
    expect(got[i].kind.name, w['kind']);
    expect(got[i].amount, closeTo((w['amount'] as num).toDouble(), 1e-7));
    expect(got[i].ul, closeTo((w['ul'] as num).toDouble(), 1e-7));
    expect(got[i].excess, closeTo((w['excess'] as num).toDouble(), 1e-7));
    expect(got[i].percentOver, closeTo((w['percentOver'] as num).toDouble(), 1e-7));
    expect(got[i].percentOfUl, closeTo((w['percentOfUl'] as num).toDouble(), 1e-7));
    expect(got[i].scope.name, w['scope']);
    expect(got[i].dayCount, w['dayCount']);
  }
}

void expectStatusesMatch(List<NutrientStatus> got, List<dynamic> rawWant) {
  final want = rawWant.cast<Map<String, dynamic>>();
  expect(got.map((s) => s.nutrientId).toList(), want.map((w) => w['id']).toList());
  for (var i = 0; i < want.length; i++) {
    final w = want[i];
    expect(got[i].totalAmount, closeTo((w['total'] as num).toDouble(), 1e-7), reason: got[i].nutrientId);
    expect(got[i].foodAmount, closeTo((w['food'] as num).toDouble(), 1e-7), reason: got[i].nutrientId);
    expect(got[i].fortifiedAmount, closeTo((w['fortified'] as num).toDouble(), 1e-7), reason: got[i].nutrientId);
    expect(got[i].supplementAmount, closeTo((w['supplement'] as num).toDouble(), 1e-7), reason: got[i].nutrientId);
    expect(got[i].ulAmount, closeTo((w['ulAmount'] as num).toDouble(), 1e-7), reason: got[i].nutrientId);
    if (w['target'] == null) {
      expect(got[i].target, isNull);
    } else {
      expect(got[i].target!.value, closeTo((w['target'] as num).toDouble(), 1e-7));
    }
    if (w['ul'] == null) {
      expect(got[i].ul, isNull);
    } else {
      expect(got[i].ul, closeTo((w['ul'] as num).toDouble(), 1e-7));
    }
    expect(got[i].ulNutrientId, w['ulNutrientId']);
  }
}

void main() {
  final profiles = (cases['profiles'] as Map<String, dynamic>).cast<String, Map<String, dynamic>>();
  final days = (cases['days'] as Map<String, dynamic>).cast<String, List<dynamic>>();
  final expect_ = cases['expect'] as Map<String, dynamic>;

  group('gói dữ liệu', () {
    test('đọc được đủ nhóm cấu trúc, PAG và minProfileAge', () {
      expect(pack.minProfileAge, 18);
      expect(pack.groups.length, 16);
      expect(pack.nutrients.length, 40);
      expect(pack.weeklyModerateMin.min, 150);
      expect(pack.weeklyModerateMin.max, 300);
      expect(pack.weeklyVigorousMin.min, 75);
      expect(pack.weeklyVigorousMin.max, 150);
      expect(pack.strengthDaysPerWeek, 2);
      for (final n in pack.nutrients.values) {
        if (n.kind == TargetKind.none) continue;
        for (final g in pack.groups) {
          expect(n.target.containsKey(g.id), isTrue, reason: '${n.id} thiếu ${g.id}');
        }
        expect(pack.sources.containsKey(n.source), isTrue);
      }
    });

    test('từ chối schema cũ', () {
      expect(() => ReferencePack.fromJson({...rawPack, 'schema': 1}), throwsFormatException);
    });

    test('nhóm tham chiếu hoàn toàn dữ liệu: thêm nhóm trẻ em không cần sửa engine', () {
      final copy = jsonDecode(jsonEncode(rawPack)) as Map<String, dynamic>;
      (copy['groups'] as List).insert(0, {
        'id': 'c4_8',
        'sex': null,
        'stage': 'none',
        'minAge': 4,
        'maxAge': 8,
        'amdrKey': 'age4_18',
        'proteinPerKg': null,
        'eerType': 'none',
      });
      for (final n in (copy['nutrients'] as List).cast<Map<String, dynamic>>()) {
        if (n['id'] == 'vitC') (n['target'] as Map<String, dynamic>)['c4_8'] = 25;
        if (n['id'] == 'protein') (n['target'] as Map<String, dynamic>)['c4_8'] = 19;
      }
      final customPack = ReferencePack.fromJson(copy);
      const child = Profile(ageYears: 6, sex: Sex.female, heightCm: 115, weightKg: 20);
      expect(driGroupFor(customPack, child), 'c4_8');
      expect(targetFor(customPack, child, 'vitC')!.value, 25);
      expect(targetFor(customPack, child, 'protein')!.value, 19);
      expect(() => eerKcal(customPack, child), throwsA(isA<NotComputed>()));
    });
  });

  group('nhóm DRI, mục tiêu và mốc tuổi UL', () {
    profiles.forEach((name, pj) {
      test(name, () {
        final p = profileOf(pj);
        expect(driGroupFor(pack, p), (expect_['group'] as Map)[name]);
        final targets = (expect_['targets'] as Map<String, dynamic>)[name] as Map<String, dynamic>;
        targets.forEach((nid, v) {
          final t = targetFor(pack, p, nid);
          if (v == null) {
            expect(t, isNull);
          } else {
            expect(t!.value, closeTo((v as num).toDouble(), 1e-9), reason: nid);
          }
        });
        final uls = (expect_['uls'] as Map<String, dynamic>)[name] as Map<String, dynamic>;
        uls.forEach((nid, v) {
          final u = ulFor(pack, p, nid);
          if (v == null) {
            expect(u, isNull, reason: nid);
          } else {
            expect(u, closeTo((v as num).toDouble(), 1e-9), reason: nid);
          }
        });
      });
    });

    test('dưới 14 tuổi không hỗ trợ', () {
      expect(
        () => driGroupFor(pack, const Profile(ageYears: 12, sex: Sex.male, heightCm: 150, weightKg: 40)),
        throwsA(isA<NotComputed>()),
      );
    });

    test('12 tháng trước mốc 19, 51, 71: UL thận trọng, RDA giữ nhóm hiện tại', () {
      const p18 = Profile(ageYears: 18, sex: Sex.male, heightCm: 170, weightKg: 60);
      expect(targetFor(pack, p18, 'calcium')!.value, 1300);
      expect(ulFor(pack, p18, 'calcium'), 2500);
      // Nguồn chưa đặt giới hạn cho nhóm 14–18: để trống, không mượn 1,8 mg của nhóm từ 19 tuổi.
      expect(ulFor(pack, p18, 'vanadium'), isNull);

      const p50 = Profile(ageYears: 50, sex: Sex.female, heightCm: 160, weightKg: 55);
      expect(ulFor(pack, p50, 'calcium'), 2000);
      expect(targetFor(pack, p50, 'calcium')!.value, 1000);

      const p70 = Profile(ageYears: 70, sex: Sex.male, heightCm: 165, weightKg: 60);
      expect(ulFor(pack, p70, 'phosphorus'), 3000);
    });

    test('AI được đánh dấu là ước tính', () {
      final p = profileOf(profiles['man30']!);
      expect(targetFor(pack, p, 'vitK')!.isEstimate, isTrue);
      expect(targetFor(pack, p, 'iron')!.isEstimate, isFalse);
    });
  });

  group('EER', () {
    profiles.forEach((name, pj) {
      test(name, () {
        final p = profileOf(pj);
        final e = (expect_['eer'] as Map<String, dynamic>)[name] as Map<String, dynamic>;
        if (e['kcal'] == null) {
          expect(
            () => eerKcal(pack, p),
            throwsA(isA<NotComputed>().having((x) => x.reason.name, 'reason', e['reason'])),
          );
        } else {
          expect(eerKcal(pack, p), e['kcal']);
        }
      });
    });
  });

  group('UL và vitamin E tổng hợp', () {
    final ulDay = expect_['ulDay'] as Map<String, dynamic>;
    ulDay.forEach((key, flags) {
      test(key, () {
        final parts = key.split('|');
        final got = checkUlDay(pack, profileOf(profiles[parts[0]]!), dayOf(days[parts[1]]!));
        expectFlagsMatch(got, flags as List);
      });
    });

    test('trung bình 7 ngày đủ ngày và ngày thưa (lọc ngày rỗng)', () {
      final man30 = profileOf(profiles['man30']!);
      final fullWeek = [dayOf(days['supplements_heavy']!), for (var i = 0; i < 6; i++) dayOf(days['balanced']!)];
      expectFlagsMatch(
        checkUlAverage(pack, man30, fullWeek),
        (expect_['ulAvg'] as Map)['man30|1heavy6balanced'] as List,
      );

      final sparse = [
        dayOf(days['supplements_heavy']!),
        dayOf(days['balanced']!),
        for (var i = 0; i < 5; i++) <IntakeItem>[],
      ];
      expectFlagsMatch(checkUlAverage(pack, man30, sparse), (expect_['ulAvg'] as Map)['man30|sparse2of7'] as List);
      expect(checkUlAverage(pack, man30, const [[], []]), isEmpty);
    });

    test('kiểm tra cờ theo lịch và ngưỡng sát UL 350,004 > 350', () {
      final man30 = profileOf(profiles['man30']!);
      final schedFlags = checkUlSchedule(pack, man30, const [
        IntakeItem(label: 'Magie', source: IntakeSource.supplement, nutrients: {'magnesium': 400}),
      ]);
      expect(schedFlags.single.kind, UlFlagKind.schedule);
      expect(schedFlags.single.excess, closeTo(50, 1e-9));

      final tiny = checkUlDay(pack, man30, const [
        IntakeItem(label: 'Magie', source: IntakeSource.supplement, nutrients: {'magnesium': 350.004}),
      ]);
      expect(tiny.single.excess, closeTo(0.004, 1e-9));
      expect(tiny.single.excess, greaterThan(0));
    });

    // Kiểm toán dinh dưỡng 24/12/2026 (D16): 0,1 + 32,2 + 2,7 mg niacin cộng số thực ra 35,00000000000001.
    for (final c in (cases['limitCases'] as List).cast<Map<String, dynamic>>()) {
      final name = c['name'] as String;
      test('sát giới hạn: $name', () {
        final man30 = profileOf(profiles['man30']!);
        final ds = [for (final d in (c['days'] as List).cast<List<dynamic>>()) dayOf(d)];
        final got = switch (UlFlagKind.values.byName(c['kind'] as String)) {
          UlFlagKind.daily => checkUlDay(pack, man30, ds.single),
          UlFlagKind.schedule => checkUlSchedule(pack, man30, ds.single),
          UlFlagKind.sevenDayAverage => checkUlAverage(pack, man30, ds),
        };
        expectFlagsMatch(got, (expect_['limitFlags'] as Map<String, dynamic>)[name] as List);
      });
    }

    test('NutrientStatus.exceedsUl trùng với cờ trong ngày và cờ trung bình', () {
      for (final MapEntry(key: pname, value: p) in profiles.entries) {
        for (final MapEntry(key: dname, value: d) in days.entries) {
          final r = dailyReport(pack, profileOf(p), dayOf(d));
          expect(
            {
              for (final s in r.nutrients)
                if (s.exceedsUl) s.ulNutrientId,
            },
            {for (final f in r.ulFlags) f.nutrientId},
            reason: '$pname, $dname',
          );
        }
      }
      for (final c in (cases['limitCases'] as List).cast<Map<String, dynamic>>()) {
        final ds = [for (final d in (c['days'] as List).cast<List<dynamic>>()) dayOf(d)];
        final r = averageReport(pack, profileOf(profiles['man30']!), ds);
        expect(r.nutrients.any((s) => s.exceedsUl), r.ulFlags.isNotEmpty, reason: c['name'] as String);
      }
    });

    test('magie từ thực phẩm không tính vào UL', () {
      final p = profileOf(profiles['man30']!);
      final flags = checkUlDay(pack, p, const [
        IntakeItem(label: 'rau', source: IntakeSource.food, nutrients: {'magnesium': 900}),
      ]);
      expect(flags, isEmpty);
    });
  });

  group('tỷ lệ đạm, béo, bột đường', () {
    final m = expect_['macros'] as Map<String, dynamic>;
    m.forEach((key, want) {
      test(key, () {
        final parts = key.split('|');
        final got = macroShares(pack, profileOf(profiles[parts[0]]!), dayOf(days[parts[1]]!));
        for (final s in got) {
          final w = (want as Map<String, dynamic>)[s.macro] as Map<String, dynamic>;
          expect(s.grams, closeTo((w['grams'] as num).toDouble(), 1e-9), reason: s.macro);
          expectPct(s.percentEnergy, w['pct'], 1e-9, s.macro);
          expect(s.status?.name, w['status'], reason: s.macro);
        }
      });
    });
  });

  group('đường bổ sung', () {
    (expect_['sugar'] as Map<String, dynamic>).forEach((dname, want) {
      test(dname, () {
        final w = want as Map<String, dynamic>;
        final got = sugarCheck(pack, dayOf(days[dname]!));
        expect(got.addedSugarG, closeTo((w['addedSugarG'] as num).toDouble(), 1e-9));
        expect(got.percentEnergy, closeTo((w['pct'] as num).toDouble(), 1e-9));
        expect(got.unknownSugarFoods, (w['unknownSugarFoods'] as List).cast<String>());
        final wantMeals = (w['mealsOverLimit'] as List).cast<Map<String, dynamic>>();
        expect(got.mealsOverLimit.length, wantMeals.length);
        for (var i = 0; i < wantMeals.length; i++) {
          expect(got.mealsOverLimit[i].meal.name, wantMeals[i]['meal']);
          expect(got.mealsOverLimit[i].grams, closeTo((wantMeals[i]['grams'] as num).toDouble(), 1e-9));
          expect(got.mealsOverLimit[i].labels, (wantMeals[i]['labels'] as List).cast<String>());
          expect(got.mealsOverLimit[i].startAt?.toIso8601String().substring(0, 19), wantMeals[i]['startAt']);
          expect(got.mealsOverLimit[i].endAt?.toIso8601String().substring(0, 19), wantMeals[i]['endAt']);
        }
      });
    });
  });

  group('vận động', () {
    (expect_['activity'] as Map<String, dynamic>).forEach((wname, rawWant) {
      test('tổng hợp: $wname', () {
        final w = rawWant as Map<String, dynamic>;
        final ws = workoutsOf((cases['workoutSets'] as Map<String, dynamic>)[wname] as List);
        final got = activitySummary(pack, ws);
        expect(got.moderateMinutes, closeTo((w['moderateMinutes'] as num).toDouble(), 1e-9));
        expect(got.vigorousMinutes, closeTo((w['vigorousMinutes'] as num).toDouble(), 1e-9));
        expect(got.moderateEquivalentMinutes, closeTo((w['moderateEquivalentMinutes'] as num).toDouble(), 1e-9));
        expect(got.strengthDays, w['strengthDays']);
        expect(got.suggestedLevel.name, w['suggestedLevel']);
      });
    });

    test('buổi tập không có day đếm từng buổi tăng cơ riêng', () {
      final got = activitySummary(pack, const [
        WorkoutEntry(activityCode: '02050', minutes: 30),
        WorkoutEntry(activityCode: '02054', minutes: 20),
      ]);
      expect(got.strengthDays, 2);
    });

    test('chỉ tập tăng cơ (tạ, chống đẩy) không tính phút aerobic; circuit, burpee tính cả hai', () {
      final got = activitySummary(pack, const [
        WorkoutEntry(activityCode: '02050', minutes: 60, day: '2026-12-14'),
        WorkoutEntry(activityCode: '02022', minutes: 20, day: '2026-12-15'),
        WorkoutEntry(activityCode: '02040', minutes: 30, day: '2026-12-16'),
      ]);
      expect((got.moderateMinutes, got.vigorousMinutes, got.strengthDays), (0.0, 30.0, 3));
      expect(pack.activities['02050']!.aerobic, isFalse);
      expect(pack.activities['02040']!.aerobic, isTrue);
    });

    test('kcal buổi chạy: 60 kg, MET 9,3, 30 phút ≈ 279', () {
      final p = profileOf(profiles['man30']!).copyWith(weightKg: 60);
      expect(workoutKcal(pack, p, const WorkoutEntry(activityCode: '12050', minutes: 30)), closeTo(279, 1e-9));
    });

    test('mã hoạt động lạ', () {
      final p = profileOf(profiles['man30']!);
      expect(
        () => workoutKcal(pack, p, const WorkoutEntry(activityCode: 'x', minutes: 10)),
        throwsA(isA<NotComputed>()),
      );
    });
  });

  group('gom dòng thành mục và dòng có đổi lượng tính giới hạn (PR 2)', () {
    IntakeSource srcOf(String s) => IntakeSource.values.byName(s);
    Map<String, double> mapOf(Object? m) => {
      for (final e in ((m as Map<String, dynamic>?) ?? const {}).entries) e.key: (e.value as num).toDouble(),
    };
    List<IntakeLine> linesOf(List<dynamic> raw) => [
      for (final l in raw.cast<Map<String, dynamic>>())
        IntakeLine(
          source: srcOf(l['source'] as String),
          amounts: mapOf(l['amounts']),
          ulAmounts: l['ulAmounts'] == null ? null : mapOf(l['ulAmounts']),
        ),
    ];
    void expectMap(Map<String, double>? got, Object? want, String reason) {
      if (want == null) {
        expect(got, isNull, reason: reason);
        return;
      }
      final w = mapOf(want);
      expect(got, isNotNull, reason: reason);
      expect(got!.keys.toSet(), w.keys.toSet(), reason: reason);
      for (final k in w.keys) {
        expect(got[k], closeTo(w[k]!, 1e-9), reason: '$reason.$k');
      }
    }

    final expectItems = expect_['itemFromLines'] as Map<String, dynamic>;
    for (final c in (cases['itemCases'] as List).cast<Map<String, dynamic>>()) {
      final name = c['name'] as String;
      test('itemFromLines $name', () {
        final got = itemFromLines(
          label: name,
          source: srcOf(c['source'] as String),
          lines: linesOf(c['lines'] as List),
        );
        final w = expectItems[name] as Map<String, dynamic>;
        expectMap(got.nutrients, w['n'], 'n');
        expectMap(got.ulNutrients, w['ulN'], 'ulN');
      });
    }

    final expectTouch = expect_['linesTouchUl'] as Map<String, dynamic>;
    for (final c in (cases['touchCases'] as List).cast<Map<String, dynamic>>()) {
      final name = c['name'] as String;
      test('linesTouchUl $name', () {
        expect(linesTouchUl(pack, c['nutrientId'] as String, linesOf(c['lines'] as List)), expectTouch[name] as bool);
      });
    }
  });

  test('gói thiếu hệ số đổi axit folic sang DFE thì báo lỗi khi đọc, không đoán 1,7', () {
    final raw = jsonDecode(jsonEncode(rawPack)) as Map<String, dynamic>;
    (raw['unitConversions'] as Map<String, dynamic>).remove('folicAcid_ug_to_ug_DFE');
    expect(() => ReferencePack.fromJson(raw), throwsFormatException);
    expect(pack.folicAcidToDfe, 1.7);
  });

  group('đổi dòng nhãn (convertIntakeLine) và đơn vị', () {
    final conv = UnitConverter(pack);
    final extConv = UnitConverter(extendedPack);
    final lineCases = (cases['lineCases'] as List).cast<Map<String, dynamic>>();
    final expectConv = expect_['convertLine'] as Map<String, dynamic>;

    for (final c in lineCases) {
      final name = c['name'] as String;
      final useExt = c['extended'] as bool;
      test(name, () {
        final got = (useExt ? extConv : conv).convertIntakeLine(lineInputOf(c['input'] as Map<String, dynamic>));
        final w = expectConv[name] as Map<String, dynamic>;
        final wAmounts = w['amounts'] as Map<String, dynamic>;
        expect(got.amounts.keys.toSet(), wAmounts.keys.toSet());
        for (final k in wAmounts.keys) {
          expect(got.amounts[k], closeTo((wAmounts[k] as num).toDouble(), 1e-7), reason: k);
        }
        if (w['ulAmounts'] == null) {
          expect(got.ulAmounts, isNull);
        } else {
          final wUl = w['ulAmounts'] as Map<String, dynamic>;
          expect(got.ulAmounts, isNotNull);
          expect(got.ulAmounts!.keys.toSet(), wUl.keys.toSet());
          for (final k in wUl.keys) {
            expect(got.ulAmounts![k], closeTo((wUl[k] as num).toDouble(), 1e-7), reason: k);
          }
        }
        expect(got.uncertain, w['uncertain']);
        expect(got.amountsNotComputed?.name, w['amountsNotComputed']);
      });
    }

    test('gói có vitA_food_betacarotene_IU_to_ug_RAE = 0.05 và xử lý khi thiếu hệ số', () {
      expect(pack.foodBetaCaroteneIuToUgRae, closeTo(0.05, 1e-12));
      final missingJson = jsonDecode(jsonEncode(rawPack)) as Map<String, dynamic>;
      (missingJson['unitConversions'] as Map<String, dynamic>)['vitA_food_betacarotene_IU_to_ug_RAE'] = null;
      final missingConv = UnitConverter(ReferencePack.fromJson(missingJson));
      final r5b = missingConv.convertIntakeLine(
        const IntakeLineInput(
          nutrientId: 'vitA',
          source: IntakeSource.food,
          form: NutrientForm.betaCarotene,
          amount: 5000,
          unit: LabelUnit.iu,
        ),
      );
      expect(r5b.amounts, isEmpty);
      expect(r5b.amountsNotComputed, NotComputedReason.missingFoodBetaCaroteneFactor);
      final r8 = missingConv.convertIntakeLine(
        const IntakeLineInput(
          nutrientId: 'vitA',
          source: IntakeSource.food,
          form: NutrientForm.unknown,
          amount: 3000,
          unit: LabelUnit.iu,
        ),
      );
      expect(r8.amounts, isEmpty);
      expect(r8.ulAmounts, {'retinol': closeTo(900.0, 1e-9)});
      expect(r8.uncertain, isTrue);
      expect(r8.amountsNotComputed, NotComputedReason.missingFoodBetaCaroteneFactor);
    });

    test('từ chối lượng âm và secondaryFolicAcidUg âm', () {
      expect(
        () => conv.convertIntakeLine(
          const IntakeLineInput(nutrientId: 'vitC', source: IntakeSource.supplement, amount: -1, unit: LabelUnit.mg),
        ),
        throwsArgumentError,
      );
      expect(
        () => conv.convertIntakeLine(
          const IntakeLineInput(
            nutrientId: 'folate',
            source: IntakeSource.fortified,
            amount: 400,
            unit: LabelUnit.ugDfe,
            secondaryFolicAcidUg: -10,
          ),
        ),
        throwsArgumentError,
      );
    });
  });

  group('báo cáo ngày và trung bình 7 ngày', () {
    final man30 = profileOf(profiles['man30']!);
    final sparse = [
      dayOf(days['supplements_heavy']!),
      dayOf(days['balanced']!),
      for (var i = 0; i < 5; i++) <IntakeItem>[],
    ];
    final bothWeek = [
      dayOf(days['supplements_heavy']!),
      dayOf(days['vitE_boundary']!),
      for (var i = 0; i < 5; i++) <IntakeItem>[],
    ];
    final athleteWs = workoutsOf((cases['workoutSets'] as Map<String, dynamic>)['athlete'] as List);

    test('dailyReport giữ đủ cả cờ daily và sevenDayAverage, hai tổng và vận động', () {
      final r = dailyReport(
        pack,
        man30,
        dayOf(days['supplements_heavy']!),
        workouts: const [WorkoutEntry(activityCode: '17200', minutes: 30, day: '2026-11-24')],
        last7Days: bothWeek,
        workouts7: athleteWs,
      );
      final w = (expect_['dailyReport'] as Map<String, dynamic>)['man30|heavy_both_flags'] as Map<String, dynamic>;
      expect(r.energyInKcal, closeTo((w['energyInKcal'] as num).toDouble(), 1e-9));
      expect(r.eerKcal, w['eerKcal']);
      expect(r.loggedDaysCount, w['loggedDaysCount']);
      expectFlagsMatch(r.ulFlags, w['ulFlags'] as List);
      expect(r.ulFlags.where((f) => f.nutrientId == 'vitE').map((f) => f.kind).toSet(), {
        UlFlagKind.daily,
        UlFlagKind.sevenDayAverage,
      });
      expectStatusesMatch(r.nutrients, w['nutrients'] as List);
      expect(r.activity7Days.strengthDays, (w['activity7Days'] as Map)['strengthDays']);
    });

    test('hoạt động tự thêm (đặc tả custom-activity): calo theo số người dùng nhập, không theo cân nặng; mức gắng sức '
        'người dùng chọn; buổi không có số calo không cộng', () {
      final customWs = workoutsOf((cases['workoutSets'] as Map<String, dynamic>)['custom'] as List);
      for (final name in ['man30', 'man45_active']) {
        final p = profileOf(profiles[name]!);
        final r = dailyReport(
          pack,
          p,
          dayOf(days['balanced']!),
          workouts: customWs,
          last7Days: [dayOf(days['balanced']!)],
          workouts7: customWs,
        );
        final w = (expect_['dailyReport'] as Map<String, dynamic>)['$name|custom_workouts'] as Map<String, dynamic>;
        expect(r.energyOutWorkoutKcal, closeTo((w['energyOutWorkoutKcal'] as num).toDouble(), 1e-9));
        final a = w['activity7Days'] as Map<String, dynamic>;
        expect(r.activity7Days.moderateMinutes, a['moderateMinutes']);
        expect(r.activity7Days.vigorousMinutes, a['vigorousMinutes']);
        expect(r.activity7Days.strengthDays, a['strengthDays']);
        expect(r.activity7Days.suggestedLevel.name, a['suggestedLevel']);
        // 400 kcal/giờ × 90 phút = 600 ở mọi cân nặng.
        expect(workoutKcal(pack, p, customWs.first), 600);
      }
      expect(
        () => workoutKcal(pack, profileOf(profiles['man30']!), customWs[1]),
        throwsA(isA<NotComputed>().having((e) => e.reason, 'reason', NotComputedReason.customActivityNoKcal)),
      );
    });

    test('cân nặng lúc ghi buổi tập (đặc tả workout-weight): buổi có cân nặng tính theo số đó, buổi không có theo hồ '
        'sơ', () {
      final ws = workoutsOf((cases['workoutSets'] as Map<String, dynamic>)['recorded_weight'] as List);
      final p = profileOf(profiles['man30']!);
      final r = dailyReport(
        pack,
        p,
        dayOf(days['balanced']!),
        workouts: ws,
        last7Days: [dayOf(days['balanced']!)],
        workouts7: ws,
      );
      final w = (expect_['dailyReport'] as Map<String, dynamic>)['man30|recorded_weight'] as Map<String, dynamic>;
      expect(r.energyOutWorkoutKcal, closeTo((w['energyOutWorkoutKcal'] as num).toDouble(), 1e-9));
      final met = pack.activities['12050']!.met;
      expect(workoutKcal(pack, p, ws.first), closeTo(met * 72.5 * 0.5, 1e-9));
      expect(workoutKcal(pack, p.copyWith(weightKg: 90), ws.first), closeTo(met * 72.5 * 0.5, 1e-9));
      expect(workoutKcal(pack, p, ws.last), closeTo(pack.activities['17200']!.met * 65 * 0.75, 1e-9));
    });

    test('averageReport tính trung bình đúng số ngày có ghi và trường rỗng', () {
      final r = averageReport(pack, man30, sparse, workouts7: athleteWs);
      final w = (expect_['averageReport'] as Map<String, dynamic>)['man30|sparse2of7'] as Map<String, dynamic>;
      expect(r.loggedDaysCount, 2);
      expect(r.averageEnergyInKcal, closeTo((w['averageEnergyInKcal'] as num).toDouble(), 1e-7));
      expect(r.averageAddedSugarG, closeTo((w['averageAddedSugarG'] as num).toDouble(), 1e-7));
      expect(r.addedSugarPercentEnergy, closeTo((w['addedSugarPercentEnergy'] as num).toDouble(), 1e-7));
      for (final s in r.macros) {
        final mw = (w['macros'] as Map<String, dynamic>)[s.macro] as Map<String, dynamic>;
        expect(s.grams, closeTo((mw['grams'] as num).toDouble(), 1e-7));
        expectPct(s.percentEnergy, mw['pct'], 1e-7, s.macro);
      }
      expectStatusesMatch(r.nutrients, w['nutrients'] as List);
      expectFlagsMatch(r.ulFlags, w['ulFlags'] as List);

      final empty = averageReport(pack, man30, const [[], []]);
      expect(empty.macroRatioNotComputed, isNull);
      expect(empty.loggedDaysCount, 0);
      expect(empty.averageEnergyInKcal, 0);
      expect(empty.ulFlags, isEmpty);
      expect(empty.nutrients.every((n) => n.totalAmount == 0 && n.ulAmount == 0), isTrue);
    });
  });

  group('rượu, bia: cồn vào tổng năng lượng (đặc tả ruou-bia-nang-luong)', () {
    final man30 = profileOf(profiles['man30']!);
    DailyReport report(String day) => dailyReport(pack, man30, dayOf(days[day]!));
    Map<String, int> rounded(DailyReport r) => {
      for (final s in r.macros) s.macro: s.percentEnergy!.round(),
      'alcohol': r.alcoholPercentEnergy!.round(),
    };

    for (final name in ['beer', 'wine', 'spirits', 'water']) {
      test('báo cáo ngày khớp bản Python: $name', () {
        final r = report(name);
        final w = (expect_['dailyReport'] as Map<String, dynamic>)['man30|$name'] as Map<String, dynamic>;
        expect(r.macroRatioNotComputed?.name, w['macroRatioNotComputed']);
        expectPct(r.alcoholPercentEnergy, w['alcoholPercentEnergy'], 1e-9, name);
        expectMacrosMatch(r.macros, w['macros'] as Map<String, dynamic>);
      });
    }
    for (final (name, dayNames) in [
      ('beer_mix', ['beer', 'balanced', 'water']),
      ('no_macros', ['spirits', 'water']),
    ]) {
      test('trung bình 7 ngày khớp bản Python: $name', () {
        final r = averageReport(pack, man30, [for (final d in dayNames) dayOf(days[d]!)]);
        final w = (expect_['averageReport'] as Map<String, dynamic>)['man30|$name'] as Map<String, dynamic>;
        expect(r.macroRatioNotComputed?.name, w['macroRatioNotComputed']);
        expectPct(r.alcoholPercentEnergy, w['alcoholPercentEnergy'], 1e-9, name);
        expectMacrosMatch(r.macros, w['macros'] as Map<String, dynamic>);
      });
    }

    test('1.800 kcal thức ăn và 990 g bia', () {
      expect(rounded(report('beer')), {'protein': 15, 'fat': 22, 'carbohydrate': 51, 'alcohol': 12});
    });

    test('1.800 kcal thức ăn và 300 g vang đỏ: béo trong khoảng, carb thấp hơn khoảng', () {
      final r = report('wine');
      expect(rounded(r), {'protein': 13, 'fat': 32, 'carbohydrate': 44, 'alcohol': 11});
      expect(
        {for (final s in r.macros) s.macro: s.status},
        {'protein': RangeStatus.within, 'fat': RangeStatus.within, 'carbohydrate': RangeStatus.below},
      );
    });

    test('bốn phần cộng lại 100%; ngày không có cồn thì phần cồn là 0', () {
      for (final name in ['beer', 'wine', 'balanced', 'sweet_fatty']) {
        final r = report(name);
        final sum = r.macros.fold(r.alcoholPercentEnergy!, (a, s) => a + s.percentEnergy!);
        expect(sum, closeTo(100, 1e-9), reason: name);
      }
      expect(report('balanced').alcoholPercentEnergy, 0);
    });

    test('ngày chỉ có rượu mạnh hoặc nước lọc: không so với khoảng khuyến nghị', () {
      for (final name in ['spirits', 'water']) {
        final r = report(name);
        expect(r.macroRatioNotComputed, NotComputedReason.noMacroEnergy, reason: name);
        expect(r.alcoholPercentEnergy, isNull, reason: name);
        expect(r.macros.every((s) => s.percentEnergy == null && s.status == null), isTrue, reason: name);
      }
    });

    test('cồn không phải chất có mức khuyến nghị hay giới hạn', () {
      expect(pack.nutrients.containsKey('alcohol'), isFalse);
      final r = report('beer');
      expect(r.nutrients.any((n) => n.nutrientId == 'alcohol'), isFalse);
      expect(r.ulFlags.any((f) => f.nutrientId == 'alcohol'), isFalse);
    });
  });

  group('món nhập theo nhãn thiếu số (rà soát UX 04/12/2026, mục 3)', () {
    final man30 = profileOf(profiles['man30']!);

    for (final name in ['label_partial', 'label_unnamed']) {
      test('báo cáo ngày: $name', () {
        final day = dayOf(days[name]!);
        final r = dailyReport(pack, man30, day, last7Days: [day]);
        final w = (expect_['dailyReport'] as Map<String, dynamic>)['man30|$name'] as Map<String, dynamic>;
        expect(r.macroRatioNotComputed?.name, w['macroRatioNotComputed']);
        expect(r.macroRatioNotComputed, NotComputedReason.incompleteMacroData);
        expect(r.foodsMissingMacros, w['foodsMissingMacros']);
        expect(r.foodsMissingEnergy, w['foodsMissingEnergy']);
        expect(r.energyInKcal, closeTo((w['energyInKcal'] as num).toDouble(), 1e-9));
        expectMacrosMatch(r.macros, w['macros'] as Map<String, dynamic>);
      });
    }

    test('ngày đủ số: tỷ lệ như thường, không đếm món thiếu', () {
      final r = dailyReport(pack, man30, dayOf(days['balanced']!));
      expect(r.macroRatioNotComputed, isNull);
      expect(r.foodsMissingMacros, 0);
      expect(r.foodsMissingEnergy, 0);
      expect(r.macros.every((s) => s.percentEnergy != null && s.status != null), isTrue);
    });

    test('một món hai nguồn chỉ đếm một lần', () {
      final day = dayOf(days['label_partial']!);
      expect(day.where((it) => !it.macrosKnown), hasLength(3));
      expect(dailyReport(pack, man30, day).foodsMissingMacros, 2);
    });

    for (final c in {
      'partial_mix': ['balanced', 'label_partial', 'sweet_fatty'],
      'partial_only': ['label_partial', 'label_unnamed'],
    }.entries) {
      test('trung bình 7 ngày: ${c.key}', () {
        final r = averageReport(pack, man30, [for (final d in c.value) dayOf(days[d]!)]);
        final w = (expect_['averageReport'] as Map<String, dynamic>)['man30|${c.key}'] as Map<String, dynamic>;
        expect(r.macroRatioNotComputed?.name, w['macroRatioNotComputed']);
        expectMacrosMatch(r.macros, w['macros'] as Map<String, dynamic>);
      });
    }

    test('itemFromLines giữ cờ thiếu số', () {
      final item = itemFromLines(
        label: 'x',
        source: IntakeSource.food,
        lines: const [],
        energyKnown: false,
        macrosKnown: false,
      );
      expect(item.energyKnown, isFalse);
      expect(item.macrosKnown, isFalse);
    });
  });

  group('gợi ý mức vận động (rà soát UX 04/12/2026, mục 17)', () {
    for (final c in (cases['suggestionCases'] as List).cast<Map<String, dynamic>>()) {
      final name = c['name'] as String;
      test(name, () {
        final got = suggestActivityLevel(pack, workoutsOf(c['workouts'] as List), loggedDays: c['loggedDays'] as int);
        final want = (expect_['activitySuggestion'] as Map<String, dynamic>)[name] as Map<String, dynamic>?;
        if (want == null) {
          expect(got, isNull);
        } else {
          expect(got, isNotNull);
          expect(got!.level.name, want['level']);
          expect(got.workoutCount, want['workoutCount']);
          expect(got.moderateEquivalentMinPerDay, want['moderateEquivalentMinPerDay']);
        }
      });
    }

    test('ngưỡng đọc từ gói', () {
      expect(pack.palSuggestionMinLoggedDays, 4);
      expect(pack.palSuggestionThresholds, {'lowActive': 30, 'active': 60, 'veryActive': 120});
    });
  });

  test('đọc Daily Value trên nhãn (hai bảng của 21 CFR 101.9)', () {
    final biotin = {for (final v in pack.labelDailyValues['biotin']!) v.edition: (v.amount, v.unit)};
    expect(biotin, {'2016': (30.0, LabelUnit.ug), 'pre2016': (300.0, LabelUnit.ug)});
    final vitD = {for (final v in pack.labelDailyValues['vitD']!) v.edition: (v.amount, v.unit)};
    expect(vitD, {'2016': (20.0, LabelUnit.ug), 'pre2016': (400.0, LabelUnit.iu)});
    expect(pack.labelDailyValues['sodium']!.single.amount, 2300);
    expect(pack.labelDvMismatchFactor, 3);
  });

  group('compoundMeta và checkIngredientSanity', () {
    test('đọc compoundMeta từ reference_pack.json', () {
      expect(pack.compounds['calcium']?['calcium_carbonate'], 0.40);
      expect(pack.compounds['calcium']?['calcium_citrate'], 0.21);
      expect(pack.compounds['iron']?['ferrous_fumarate'], 0.33);
      expect(pack.compounds['iron']?['ferrous_sulfate'], 0.20);
      expect(pack.compounds['iron']?['ferrous_gluconate'], 0.12);
      expect(pack.compoundMeta['calcium']?['calcium_carbonate']?.nameVi, isNotEmpty);
      expect(pack.compoundMeta['iron']?['ferrous_fumarate']?.source, 'nih_ods_iron');
    });

    final conv = UnitConverter(pack);
    for (final c in (cases['sanityCases'] as List).cast<Map<String, dynamic>>()) {
      final cname = c['name'] as String;
      test('sanity: $cname', () {
        final p = profileOf(profiles[c['profile'] as String]!);
        final inp = lineInputOf(c['input'] as Map<String, dynamic>);
        final got = conv.checkIngredientSanity(p, inp);
        final want = (expect_['sanityCheck'] as Map<String, dynamic>)[cname] as Map<String, dynamic>;
        expect(got.suspectedUnitMistake, want['suspectedUnitMistake']);
        expect(got.exceedsSingleServingUl, want['exceedsSingleServingUl']);
      });
    }
  });

  group('dạng chất trong viên bổ sung (đặc tả dang-chat-hap-thu)', () {
    test('đọc dạng được làm nổi bật, câu chuyển đổi, câu so sánh dạng', () {
      expect(pack.highlightForms, hasLength(12));
      final b12 = pack.highlightForms.where((h) => h.nutrientId == 'vitB12').map((h) => h.id);
      expect(b12, ['methylcobalamin', 'adenosylcobalamin']);
      for (final h in pack.highlightForms) {
        if (h.active || h.noteVi != null) {
          expect(h.url, startsWith('https://ods.od.nih.gov/'), reason: h.id);
          expect(h.quote, isNotEmpty, reason: h.id);
        } else {
          expect(h.url, isNull, reason: h.id);
        }
      }
      expect(pack.highlightForms.firstWhere((h) => h.id == 'nicotinamide').active, isFalse);
      expect(pack.formConversions.single.patterns, contains('cyanocobalamin'));
      final mg = pack.formNotes.singleWhere((n) => n.nutrientId == 'magnesium');
      expect(mg.kind, FormNoteKind.absorption);
      expect(pack.formNotes.where((n) => n.nutrientId == 'zinc'), isEmpty);
      expect(pack.formNotes.singleWhere((n) => n.nutrientId == 'vitE').sameAmount, isFalse);
    });

    test('gói cũ không có các khóa này: danh sách rỗng', () {
      final j = jsonDecode(File('assets/reference_pack.json').readAsStringSync()) as Map<String, dynamic>
        ..remove('highlightForms')
        ..remove('formConversions')
        ..remove('formNotes');
      final old = ReferencePack.fromJson(j);
      expect(old.highlightForms, isEmpty);
      expect(old.formConversions, isEmpty);
      expect(old.formNotes, isEmpty);
    });
  });

  group('scheduleRules và khớp khung ±2 giờ', () {
    test('đọc đủ 5 scheduleRules từ reference_pack.json', () {
      expect(pack.scheduleRules, hasLength(5));
      for (final r in pack.scheduleRules) {
        expect(r.messageVi, isNotEmpty);
        expect(r.tipVi, isNotEmpty);
        expect(pack.sources.containsKey(r.source), isTrue);
      }
    });

    for (final c in (cases['scheduleRuleCases'] as List).cast<Map<String, dynamic>>()) {
      final cname = c['name'] as String;
      test('scheduleRules: $cname', () {
        final mt = c['mealTimes'] as Map<String, dynamic>;
        final mealTimes = MealTimes(
          breakfast: (mt['breakfast'] as num?)?.toInt(),
          lunch: (mt['lunch'] as num?)?.toInt(),
          dinner: (mt['dinner'] as num?)?.toInt(),
        );
        final doses = [
          for (final d in (c['doses'] as List).cast<Map<String, dynamic>>())
            ScheduledDoseInput(
              scheduleId: (d['scheduleId'] as num).toInt(),
              productId: (d['productId'] as num).toInt(),
              timeOfDay: (d['timeOfDay'] as num).toInt(),
              runsPreviousDay: d['runsPreviousDay'] as bool? ?? true,
              runsNextDay: d['runsNextDay'] as bool? ?? true,
              nutrients: [
                for (final n in (d['nutrients'] as List).cast<Map<String, dynamic>>())
                  ScheduledNutrient(
                    nutrientId: n['nutrientId'] as String,
                    form: n['form'] as String? ?? 'unknown',
                    amount: (n['amount'] as num).toDouble(),
                  ),
              ],
            ),
        ];
        final got = evaluateScheduleRules(pack, mealTimes, doses);
        final want = ((expect_['scheduleRules'] as Map<String, dynamic>)[cname] as List).cast<Map<String, dynamic>>();
        expect(got.length, want.length);
        for (var i = 0; i < want.length; i++) {
          expect(got[i].ruleId, want[i]['ruleId']);
          expect(got[i].severity, want[i]['severity']);
          expect(got[i].timeOfDay, (want[i]['timeOfDay'] as num).toInt());
          expect(got[i].productIds, (want[i]['productIds'] as List).cast<int>());
          expect(got[i].uncertain, want[i]['uncertain']);
        }
      });
    }

    // Kiểm toán dinh dưỡng 24/12/2026 (D17): trước đây cộng mọi lần sắt trong 60 phút trước và sau lần kẽm, tức khung hai giờ.
    test('sắt và kẽm: chỉ nhắc khi một khung 60 phút có lần kẽm chứa từ 25 mg sắt (so với dò từng phút)', () {
      final rnd = math.Random(17);
      var noticed = 0;
      var tooFarApart = 0;
      for (var i = 0; i < 3000; i++) {
        final zincAt = rnd.nextInt(1440);
        final count = 1 + rnd.nextInt(4);
        // Lệch so với kẽm tối đa 90 phút (cả qua nửa đêm), lượng tới phần mười mg.
        final irons = [for (var k = 0; k < count; k++) (offset: rnd.nextInt(181) - 90, tenths: 20 + rnd.nextInt(200))];
        final notices = evaluateScheduleRules(pack, const MealTimes(), [
          ScheduledDoseInput(
            scheduleId: 1,
            productId: 1,
            timeOfDay: zincAt,
            nutrients: const [ScheduledNutrient(nutrientId: 'zinc', amount: 8)],
          ),
          for (final (k, d) in irons.indexed)
            ScheduledDoseInput(
              scheduleId: 2 + k,
              productId: 2 + k,
              timeOfDay: (zincAt + d.offset) % 1440,
              nutrients: [ScheduledNutrient(nutrientId: 'iron', amount: d.tenths / 10)],
            ),
        ]);
        final want = <int>{};
        for (var start = -60; start <= 0; start++) {
          final frame = [
            for (final (k, d) in irons.indexed)
              if (d.offset >= start && d.offset <= start + 60) k,
          ];
          if (frame.fold(0, (sum, k) => sum + irons[k].tenths) >= 250) want.addAll([for (final k in frame) 2 + k]);
        }
        expect(
          [for (final n in notices) (n.ruleId, n.timeOfDay, n.productIds.join(','))],
          [
            if (want.isNotEmpty) ('iron_zinc_co_timing', zincAt, [1, ...want.toList()..sort()].join(',')),
          ],
          reason: 'kẽm $zincAt, sắt $irons',
        );
        if (want.isNotEmpty) noticed++;
        final near = irons.where((d) => d.offset.abs() <= 60).fold(0, (sum, d) => sum + d.tenths);
        if (want.isEmpty && near >= 250) tooFarApart++;
      }
      expect(noticed, greaterThan(500));
      expect(tooFarApart, greaterThan(50), reason: 'phép thử phải gặp ca các lần sắt cách nhau quá 60 phút');
    });

    for (final c in (cases['windowMatchCases'] as List).cast<Map<String, dynamic>>()) {
      final cname = c['name'] as String;
      test('windowMatch: $cname', () {
        final dt = DateTime.parse(c['doseAt'] as String);
        final pid = (c['productId'] as num).toInt();
        final cands = [
          for (final x in (c['candidates'] as List).cast<Map<String, dynamic>>())
            ScheduleCandidate(
              scheduleId: (x['scheduleId'] as num).toInt(),
              productId: (x['productId'] as num).toInt(),
              day: x['day'] as String,
              timeOfDay: (x['timeOfDay'] as num).toInt(),
            ),
        ];
        final got = matchDoseToScheduleWindow(dt, pid, cands);
        final want = (expect_['windowMatch'] as Map<String, dynamic>)[cname] as Map<String, dynamic>?;
        if (want == null) {
          expect(got, isNull);
        } else {
          expect(got, isNotNull);
          expect(got!.scheduleId, (want['scheduleId'] as num).toInt());
          expect(got.day, want['day']);
        }
      });
    }
  });
}
