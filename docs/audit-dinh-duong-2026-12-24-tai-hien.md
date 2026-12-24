# Tái hiện các phát hiện dinh dưỡng ngày 24/12/2026

Phụ lục của [báo cáo kiểm toán](audit-dinh-duong-2026-12-24.md) tại `2ea691e`. Các số trong ví dụ là dữ liệu thử, có cả tình huống bất thường để kiểm cảnh báo. Không dùng làm hướng dẫn ăn uống hoặc dùng bổ sung.

## Chạy lại tại gốc Pub Workspace

Cần Flutter 3.50.1 và cấu hình gói của workspace. Lệnh PowerShell sau lấy đoạn Dart ở cuối tài liệu ra tệp tạm. Nó đọc gói chuẩn trong repo, tạo hồ sơ và nhật ký giả trong bộ nhớ rồi in kết quả. Không mở CSDL người dùng, không gọi camera, không gửi dữ liệu. Tên sản phẩm và trường không ảnh hưởng phép tính đã rút gọn.

```powershell
$doc = Get-Content -Raw -Encoding utf8 -LiteralPath 'docs/audit-dinh-duong-2026-12-24-tai-hien.md'
$code = [regex]::Match($doc, '(?ms)^\x60{3}dart\r?\n(.*?)^\x60{3}').Groups[1].Value
if (-not $code) { throw 'Không tìm thấy đoạn Dart' }
$probe = Join-Path ([System.IO.Path]::GetTempPath()) ("ww-" + [guid]::NewGuid() + ".dart")
Set-Content -LiteralPath $probe -Value $code -Encoding utf8
dart --packages=.dart_tool/package_config.json $probe
```

| Hàm | Cách đọc kết quả tại bản kiểm toán |
|---|---|
| `readLabels` | Sau tên chất và dạng là lượng so khuyến nghị, lượng ghi đè khi so giới hạn, cờ chưa chắc, lý do chưa tính và danh sách chất vượt. Không có lượng ghi đè thì engine dùng lượng thường theo đúng khóa và nguồn. |
| `readBarcode` | Mã DSLD, chữ dạng, dạng được tính, hai bảng lượng và cờ chưa chắc. Dùng trường thành phần của bốn nhãn mẫu. |
| `compareOverlaps` | Mã nhập, kết quả màn Chất trùng, danh sách ở Chi tiết sản phẩm. Mỗi dòng giữa gồm chất, lượng từng sản phẩm, tổng theo lịch, giới hạn và cờ. |
| `compareOmega3` | Lượng EPA + DHA ở sản phẩm, tỷ lệ trên dầu, lượng ở Hôm nay. Kết quả cũ là 600 mg, 60%, 1.200 mg. |
| `checkReports` | Nhãn món mâu thuẫn, món nhà nấu, CSV, lịch, sai số niacin, tỷ lệ năng lượng và trung bình. Các trường không liên quan được lược bớt. Ca chỉ có lượng để so giới hạn kiểm ở mức mô hình dữ liệu. |
| `checkThresholds` | Kiểm 107.568 phép so ngày, lịch, trung bình hai ngày với ba nguồn và ba mức quanh ngưỡng. Sau đó kiểm 664 tổ hợp tuổi, giới và mức vận động có hay không có mục tiêu calo. Các ngưỡng lấy từ pack và hàm chuyển tuổi, nên đây là kiểm phép so và phạm vi nguồn. Đối chiếu với bảng gốc là bước riêng trong báo cáo. |

## Kiểm trong hai thư viện SQLite

Truy vấn thứ nhất chạy trên bản giải nén của `app/assets/dsld_library.db.gz`. Hai truy vấn sau chạy trên `app/assets/food_library.db`. Chỉ cần quyền đọc.

```sql
-- 11 sản phẩm một dòng có thể báo nhầm retinol khi xác nhận theo dạng mặc định.
SELECT f.dsld_id, f.ingredient, f.amount, f.unit, f.form
FROM facts f
WHERE f.ingredient = 'Vitamin A' AND f.form = 'Beta-Carotene'
  AND f.unit = 'mcg RAE' AND CAST(f.amount AS REAL) > 3000
  AND (SELECT COUNT(*) FROM facts g WHERE g.dsld_id = f.dsld_id) = 1
ORDER BY f.dsld_id;

-- 26 món USDA có retinol dương nhưng không có dòng vitamin A tổng.
SELECT a.food_id, a.amount, b.name_vi
FROM food_nutrients_per_100g a JOIN foods b ON b.id = a.food_id
WHERE b.kind <> 'recipe' AND a.nutrient_id = 'retinol' AND a.amount > 0
  AND NOT EXISTS (SELECT 1 FROM food_nutrients_per_100g c
                  WHERE c.food_id = a.food_id AND c.nutrient_id = 'vitA')
ORDER BY a.amount DESC;

-- Lượng đường bổ sung đã biết trong nồi mẫu, mỗi nguyên liệu một dòng.
SELECT i.ingredient_id, f.name_vi, i.grams, f.added_sugar_known,
       i.grams * n.amount / 100 AS known_g
FROM recipe_ingredients i JOIN foods f ON f.id = i.ingredient_id
LEFT JOIN food_nutrients_per_100g n
  ON n.food_id = i.ingredient_id AND n.nutrient_id = 'addedSugar'
WHERE i.food_id = 'recipe:canh-chua-ca'
ORDER BY i.position;
```

## Đo lại bộ đọc nhãn

Cần bộ OCR đã lưu trong `tools/.cache/label_corpus`. Chạy trong `app/` với PowerShell. Nếu không có bộ này thì bài đo sẽ bỏ qua. Mỗi biến thể dùng lần đọc vùng cắt khi có. Tệp `label_wrong.txt` trong thư mục tạm liệt kê các dòng sai lọt, cần đối chiếu lại ảnh trước khi kết luận lỗi thuộc nhãn hay bộ đọc.

```powershell
$env:LABEL_CORPUS = '1'
$env:LABEL_EVAL_VARIANTS = 'photo+pcs,flat+crop2'
$output = New-Item -ItemType Directory -Path (Join-Path $env:TEMP ("ww-ocr-" + [guid]::NewGuid()))
$env:LABEL_EVAL_DUMP = $output.FullName
flutter test --no-pub -r expanded --timeout 20m test/domain/label_ocr/label_corpus_eval_test.dart
Get-Content -Encoding utf8 -LiteralPath (Join-Path $output.FullName 'label_wrong.txt')
```

## Mã tái hiện

<details>
<summary>Xem các phép thử độc lập của lần kiểm toán</summary>

```dart
import 'dart:convert';
import 'dart:io';

import 'package:dsld_library/dsld_library.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/domain/dsld_ingredient_mapper.dart';
import 'package:wholewell/domain/home_recipe_food.dart';
import 'package:wholewell/domain/label_food_builder.dart';
import 'package:wholewell/domain/nutrient_groups.dart';
import 'package:wholewell/domain/omega3_purity.dart';
import 'package:wholewell/domain/report_builder.dart';
import 'package:wholewell/domain/supplement_ingredient_helper.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';
import 'package:wholewell/domain/use_cases/schedule_safety_use_case.dart';
import 'package:wholewell/domain/use_cases/supplement_overlap_use_case.dart';

final pack = ReferencePack.fromJson(jsonDecode(File('app/assets/reference_pack.json').readAsStringSync()));
const profile = Profile(ageYears: 30, sex: Sex.male, weightKg: 70, heightCm: 175);
void main() {
  readLabels();
  readBarcode();
  compareOverlaps();
  compareOmega3();
  checkReports();
  checkThresholds();
}

void readLabels() {
  for (final s in [
    'Vitamin A (50% as beta-carotene and 50% as vitamin A palmitate) 9000 mcg RAE',
    'Vitamin A (as 50% beta-carotene and 50% retinyl palmitate) 9000 mcg RAE',
    'Beta-Carotene 6000 mcg',
    'Vitamin E (as dl-alpha tocopheryl acetate) 500 mg',
    'Mixed Tocopherols 100 mg',
    'Magnesium oxide 600 mg',
    'Zinc gluconate 100 mg',
    'Folate (as folic acid) 400 mcg',
    'Folate 1700 mcg DFE (1020 mcg folic acid)',
    'L-5-MTHF 1200 mcg',
  ]) {
    for (final l in SupplementLabelParser.parseLines([s])) {
      try {
        final c = SupplementIngredientHelper.convertLine(
          pack,
          nutrientId: l.nutrientId,
          form: l.form,
          amount: l.amount!,
          unit: l.unit!,
          isCompound: l.compoundKind != CompoundKind.elemental,
          folicAcidUg: l.folicAcidUg,
        );
        final its = [
          IntakeItem(
            label: 'test',
            source: IntakeSource.supplement,
            nutrients: c.amounts,
            ulNutrients: c.ulAmounts,
          ),
        ];
        print(
          '$s => ${l.nutrientId} ${l.form} ${c.amounts} ${c.ulAmounts} ${c.uncertain} ${c.amountsNotComputed} ${checkUlDay(pack, profile, its).map((x) => x.nutrientId)}',
        );
      } catch (e) {
        print('$s => ${l.nutrientId} ${l.amount} ${l.unit} $e');
      }
    }
  }
}

void readBarcode() {
  for (final record in [
    (202268, 'Vitamin A', '7500', 'mcg RAE', 'Beta-Carotene'),
    (72967, 'Folate', '400', 'mcg', 'Folic Acid'),
    (201672, 'Vitamin E', '268', 'mg', 'D-Alpha-Tocopherol'),
    (925, 'Calcium', '1200', 'mg', 'Calcium Carbonate'),
  ]) {
    final (id, ingredient, amount, unit, form) = record;
    // Chỉ lấy các trường cần kiểm của bản ghi. Khẩu phần giả, so theo một khẩu phần.
    final result = DsldIngredientMapper.mapProduct(
      DsldProductDetail(
        dsldId: id,
        barcode: '',
        productName: '',
        brandName: '',
        servingSize: '1 Tablet(s)',
        supplementForm: '',
        suggestedUse: '',
        otherIngredients: '',
        facts: [
          DsldFact(ingredient: ingredient, category: '', amount: amount, unit: unit, dvGroup: '', form: form),
        ],
      ),
      pack,
    );
    for (final l in result.ingredients) {
      final x = SupplementIngredientHelper.convertLine(
        pack,
        nutrientId: l.nutrientId,
        form: l.form,
        amount: l.labelAmount!,
        unit: l.labelUnit!,
        isCompound: l.isCompound,
        folicAcidUg: l.folicAcidUg,
      );
      print([id, l.labelForm, l.form, x.amounts, x.ulAmounts, x.uncertain]);
    }
  }
}

void compareOverlaps() {
  final u = SupplementOverlapUseCase(pack);
  final day = '2026-12-21';
  final ps = [
    for (final i in [1, 2])
      ProductSummary(
        product: Product(i, 'p$i', CountUnit.tablet, 1),
        validRemaining: 20,
        expiredRemaining: 0,
        nearestExpiryMonth: null,
        estimatedDaysLeft: null,
        isLowStock: false,
      ),
  ];
  final s = [
    for (final i in [1, 2]) Schedule(i, i, 500, 1, day, null),
  ];
  for (final key in ['folicAcid', 'folate', 'vitE', 'vitA']) {
    final ins = {
      for (final i in [1, 2])
        i: [
          ProductIngredient(
            id: i,
            productId: i,
            nutrientId: key,
            freeName: null,
            form: switch (key) {
              'vitE' => 'synthetic_2r',
              'vitA' => i == 1 ? 'retinol' : 'beta_carotene',
              _ => 'folic_acid',
            },
            amountPerServing: null,
            unit: null,
            labelAmount: switch (key) {
              'vitE' => 250,
              'vitA' => 1800,
              _ => 600,
            },
            labelUnit: key == 'vitE' ? 'mg' : 'ug',
            isCompound: false,
            origin: IngredientOrigin.manual,
            confirmed: true,
          ),
        ],
    };
    final rr = u.byNutrient(profile: profile, schedules: s, products: ps, ingredients: ins, today: day);
    final r = u.forProduct(
      productId: 1,
      profile: profile,
      schedules: s,
      products: ps,
      ingredients: ins,
      today: day,
    );
    print([
      key,
      rr.map((x) => [x.nutrientId, x.products.map((y) => y.perDay), x.total, x.ul, x.over]),
      r.map((x) => x.nutrientId),
    ]);
  }
}

void compareOmega3() {
  final amounts = {'Fish Oil': 1000.0, 'EPA + DHA': 600.0, 'EPA': 360.0, 'DHA': 240.0};
  final lines = [
    for (final e in amounts.entries)
      ProductIngredient(
        id: amounts.keys.toList().indexOf(e.key) + 1,
        productId: 1,
        nutrientId: null,
        freeName: e.key,
        form: 'unknown',
        amountPerServing: null,
        unit: null,
        labelAmount: e.value,
        labelUnit: 'mg',
        isCompound: false,
        origin: IngredientOrigin.manual,
        confirmed: true,
      ),
  ];
  final purity = omega3Purity(lines) as Omega3Purity;
  final d = DoseEntry(
    id: 1,
    at: DateTime(2026, 12, 21),
    day: '2026-12-21',
    productId: 1,
    name: 'x',
    kind: DoseKind.scheduled,
    servings: 1,
    packVersion: pack.version,
    lines: doseLinesFromIngredients(pack, lines, 1),
    deductions: [],
  );
  print([
    purity.epaDhaMg,
    purity.percent,
    epaDhaMgOf([d]),
  ]);
}

void checkReports() {
  final t = DateTime(2026, 12, 19, 12);
  // Cố ý nhập các lượng mâu thuẫn trong cùng một khẩu phần.
  final q = LabelFoodBuilder.build(
    LabelFoodDraft(
      name: 'test',
      meal: Meal.lunch,
      at: t,
      labelBasisQty: 100,
      labelBasisUnit: 'g',
      usedQty: 100,
      totalSugarG: 2,
      addedSugarG: 12,
      carbG: 8,
      micros: [
        LabelMicroEntry(
          nutrientId: 'folate',
          labelAmount: 400,
          unit: LabelUnit.ugDfe,
          folateMode: LabelFolateMode.folateWithFolicAcid,
          secondaryFolicAcidUg: 400,
        ),
        LabelMicroEntry(nutrientId: 'niacin', labelAmount: 36, unit: LabelUnit.mg),
      ],
    ),
    pack: pack,
    profile: profile,
  );
  print([
    q.entryInput.lines.map((l) => [l.source.name, l.amounts]).toList(),
    q.warnings.map((w) => w.nutrientId),
  ]);
  FoodDetail makeFood(String name, List<FoodNutrientPer100g> nutrients) => FoodDetail(
    id: name,
    kind: FoodKind.usdaFoundation,
    nameVi: name,
    isEstimate: false,
    addedSugarKnown: true,
    niacinFortifiedUnseparated: false,
    folateUnseparated: false,
    portions: [],
    nutrientsPer100g: nutrients,
  );
  final x = buildHomeRecipeFood(
    foodRef: 'home:1',
    name: 'example',
    servings: 1,
    ingredients: [
      (
        food: makeFood('unknown', [
          FoodNutrientPer100g(nutrientId: 'fat', source: IntakeSource.food, amount: 93.4, unit: 'g'),
        ]),
        grams: 10,
      ),
      (
        food: makeFood('known', [
          for (final m in {'protein': 2.67, 'fat': 0.28, 'carbohydrate': 28.0}.entries)
            FoodNutrientPer100g(nutrientId: m.key, source: IntakeSource.food, amount: m.value, unit: 'g'),
          FoodNutrientPer100g(nutrientId: 'energyKcal', source: IntakeSource.food, amount: 129, unit: 'kcal'),
        ]),
        grams: 100,
      ),
    ],
  );
  final lines = computeFoodIntakeLines(x, 110, pack: pack);
  FoodEntry entry(String ref, List<IntakeLine> lines) => FoodEntry(
    id: 1,
    at: t,
    day: dayKey(t),
    meal: Meal.lunch,
    name: 'test',
    foodRef: ref,
    portionUnit: 'g',
    portionQty: 110,
    labelBasisQty: null,
    labelBasisUnit: null,
    addedSugarKnown: true,
    packVersion: 'test',
    lines: lines,
  );
  final home = entry('home:1', lines);
  print([
    'Món nhà nấu',
    home.energyKnown,
    home.macrosKnown,
    dailyReport(pack, profile, intakeItemsOfFood(home)).energyInKcal,
  ]);
  // Nhãn rút gọn, chỉ kiểm các ô số do bộ xuất CSV tạo ra.
  final labels = ReportLabels(
    title: 'x',
    range: 'x',
    exportedOn: 'x',
    packVersion: 'x',
    referenceGroup: 'x',
    cautionMode: 'x',
    sources: 'x',
    sourcesValue: 'x',
    cautionNote: 'x',
    yes: 'yes',
    no: 'no',
    noLoggedDays: 'x',
    group: (a, b, c) => 'group',
    dailyTitle: 'daily',
    dailyHeader: [],
    dailyHeaderCaution: [],
    averageTitle: 'average',
    averageHeader: [],
    energyTitle: 'energy',
    energyHeader: [],
    dosesTitle: 'doses',
    dosesHeader: [],
    doseKind: (x) => 'dose',
    foodsTitle: 'foods',
    foodsHeader: [],
    meal: (x) => 'meal',
    waterTitle: 'water',
    waterHeader: [],
    workoutsTitle: 'workouts',
    workoutsHeader: [],
    intensity: (x) => 'intensity',
  );
  // Nhật ký giả thiếu calo, chỉ có dòng retinol. Độc lập với ca món nhà nấu.
  final j = (
    profile: profile,
    caution: false,
    hideCalories: false,
    foods: [
      entry('usda:1', [
        IntakeLine(nutrientId: 'retinol', source: IntakeSource.food, amounts: {'retinol': 327}),
      ]),
    ],
    doses: <DoseEntry>[],
    water: [WaterRecord(1, t, 1500)],
    workouts: <WorkoutRecord>[],
  );
  final csv = buildReportCsv(pack: pack, journal: j, from: t, to: t, exportedAt: t, labels: labels);
  print(
    csv
        .split('\n')
        .where(
          (x) =>
              x.contains('Vitamin A') ||
              x.contains('3.7') ||
              x.contains('1500') ||
              x.startsWith('2026-12-19,0'),
        )
        .join(' '),
  );
  final s = ScheduleSafetyUseCase(pack);
  final sched = [Schedule(1, 1, 510, 1, '2026-12-19', null)];
  // Trực tiếp truyền mô hình. Chưa xác nhận tạo được dòng này từ giao diện.
  final ings = [
    ProductIngredient(
      id: 1,
      productId: 1,
      nutrientId: 'magnesium',
      freeName: null,
      form: 'unknown',
      amountPerServing: null,
      unit: 'mg',
      labelAmount: 400,
      labelUnit: 'mg',
      isCompound: true,
      origin: IngredientOrigin.manual,
      confirmed: true,
    ),
  ];
  final l = doseLinesFromIngredients(pack, ings, 1);
  final item = itemFromLines(label: 'test', source: IntakeSource.supplement, lines: l);
  print([
    'Chỉ có lượng so giới hạn',
    item.nutrients,
    item.ulNutrients,
    s.ulFlags(profile: profile, schedules: sched, products: [], ingredients: {1: ings}).length,
    checkUlDay(pack, profile, [item]).length,
  ]);
  ScheduledDoseInput sd(int id, String key, int time, double amount) => ScheduledDoseInput(
    scheduleId: id,
    productId: id,
    timeOfDay: time,
    nutrients: [ScheduledNutrient(nutrientId: key, amount: amount)],
  );
  for (final ds in [
    [sd(1, 'iron', 480, 13), sd(2, 'zinc', 540, 8), sd(3, 'iron', 600, 12)],
    [sd(1, 'iron', 5, 25), sd(2, 'zinc', 1435, 8)],
  ]) {
    print(evaluateScheduleRules(pack, MealTimes(), ds).map((n) => n.messageVi));
  }
  final a = [
    for (final v in [0.1, 32.2, 2.7])
      IntakeItem(label: 't', source: IntakeSource.supplement, nutrients: {'niacin': v}),
  ];
  print(checkUlDay(pack, profile, a).map((v) => [v.amount, v.excess]));
  final m = dailyReport(pack, profile, [
    IntakeItem(
      label: 'test',
      source: IntakeSource.food,
      nutrients: {'protein': 0.9, 'fat': 0, 'carbohydrate': 0.27, 'energyKcal': 58},
    ),
  ]);
  print(m.macros.map((x) => [x.macro, x.percentEnergy, x.status]));
  final d = IntakeItem(label: 'test', source: IntakeSource.supplement, nutrients: {'zinc': 10});
  final meal = IntakeItem(
    label: 'meal',
    source: IntakeSource.food,
    nutrients: {'energyKcal': 2100, 'protein': 70, 'carbohydrate': 220, 'fat': 80},
  );
  final r = averageReport(pack, profile, [
    [meal],
    [d],
    [d],
    [d],
    [d],
    [d],
    [d],
  ]);
  print([r.loggedDaysCount, r.averageEnergyInKcal, r.macros[0].grams, r.macros[0].percentEnergy]);
}

void checkThresholds() {
  // D19. Hai cách đọc cùng một hàng của nhãn 273642, giữ nguyên phần đã có.
  for (final mg in [5.0, 133.0]) {
    final items = [
      for (final v in [250.0, mg])
        IntakeItem(label: 'Magie', source: IntakeSource.supplement, nutrients: {'magnesium': v}),
    ];
    final report = dailyReport(pack, profile, items);
    final status = report.nutrients.singleWhere((s) => s.nutrientId == 'magnesium');
    print(['D19', status.ulAmount, status.ul, report.ulFlags.map((f) => f.nutrientId)]);
  }
  var n = 0, err = 0, count = 0, miss = 0;
  final exceptions = <String>{};
  for (final sex in Sex.values) {
    for (int age = 18; age <= 100; age++) {
      final p = profile.copyWith(sex: sex, ageYears: age);
      final group = driGroupFor(pack, p);
      for (final def in pack.nutrients.values) {
        if (def.ulKey != null) continue;
        final ul = ulFor(pack, p, def.id);
        if (ul == null) continue;
        if (def.ul[group] != ul) exceptions.add('$age-${def.id}-${def.ul[group]}->$ul');
        for (final src in IntakeSource.values) {
          final expected = def.id == 'magnesium'
              ? src == IntakeSource.supplement
              : ['vitE', 'niacin'].contains(def.id)
              ? src != IntakeSource.food
              : true;
          for (final factor in [0.999, 1.0, 1.001]) {
            final it = IntakeItem(label: 'test', source: src, nutrients: {def.id: ul * factor});
            for (final fs in [
              checkUlDay(pack, p, [it]),
              checkUlSchedule(pack, p, [it]),
              checkUlAverage(pack, p, [
                [it],
                [it],
              ]),
            ]) {
              n++;
              if (fs.any((f) => f.nutrientId == def.id) != (expected && factor > 1)) err++;
            }
          }
        }
      }
      for (final a in ActivityLevel.values) {
        final r = dailyReport(pack, p.copyWith(activityLevel: a), []);
        count++;
        if ((age == 18) != (r.eerKcal == null)) miss++;
      }
    }
  }
  print([
    'Số phép so, sai, số hồ sơ, sai điều kiện calo, các ngoại lệ chuyển tuổi',
    n,
    err,
    count,
    miss,
    exceptions,
  ]);
}
```

</details>
