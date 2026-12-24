/// Tập con bộ thử nhãn NIH DSLD (đặc tả label-reading-accuracy, mục 6): chạy bộ dựng bảng và bộ đọc trên chữ OCR ghi
/// sẵn, chấm so với đáp án DSLD. Không được tụt so với `baseline.json`: số dòng đúng không giảm, số dòng sai lọt không
/// tăng. Bản `bottle`: tọa độ của bản `flat` uốn cong như nhãn dán quanh lọ, mỗi nhãn hai chiều cong.
///
/// Sửa bộ đọc làm số đo tốt lên thì ghi lại mốc:
///
///     LABEL_BASELINE_WRITE=1 flutter test test/domain/label_ocr/label_fixtures_test.dart
///
/// Xuất lại tệp mẫu từ bộ thử đầy đủ: `python tools/label_corpus/export_fixtures.py`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/label_ocr/label_table_builder.dart';
import 'package:wholewell/domain/label_ocr/ocr_page.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

import 'bent_label.dart';
import 'label_corpus_scoring.dart';

const _dir = 'test/fixtures/labels';

LabelScore _score(String variant, ReferencePack pack) {
  final file = variant == 'bottle' ? 'flat' : variant;
  final raw = GZipCodec().decode(File('$_dir/labels_$file.json.gz').readAsBytesSync());
  final data = jsonDecode(utf8.decode(raw)) as Map<String, Object?>;
  final total = LabelScore();
  for (final label in (data['labels']! as List).cast<Map<String, Object?>>()) {
    final want = truthRows({'rows': label['rows']});
    if (want.isEmpty) continue;
    final flat = OcrPage.fromJson(label['page']! as Map<String, Object?>);
    final pages = variant == 'bottle' ? [onBottle(flat, sag: 5, tilt: 4), onBottle(flat, sag: -5, tilt: -4)] : [flat];
    for (final page in pages) {
      final rows = LabelTableBuilder.build(page);
      final parsed = SupplementLabelParser.parsePackage(
        [for (final r in rows) r.text],
        uncertainRows: {
          for (final (i, r) in rows.indexed)
            if (r.uncertain) i,
        },
      ).ingredients;
      total.add(scoreLabel(want, [for (final p in parsed) gotOf(p, pack)]));
    }
  }
  return total;
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());
  final baselineFile = File('$_dir/baseline.json');
  final write = Platform.environment['LABEL_BASELINE_WRITE'] != null;
  final baseline = write
      ? const <String, Object?>{}
      : jsonDecode(baselineFile.readAsStringSync()) as Map<String, Object?>;
  final results = <String, Map<String, int>>{};

  for (final variant in ['flat', 'photo', 'bottle']) {
    test('bộ thử DSLD ($variant): không tụt so với mốc', () {
      final s = _score(variant, pack);
      results[variant] = {
        'labels': s.labels,
        'rows': s.rows,
        'ok': s.ok,
        'wrong': s.wrong,
        'flagged': s.flagged,
        'missing': s.missing,
      };
      if (write) return;
      final b = (baseline[variant]! as Map).cast<String, Object?>();
      expect(s.rows, b['rows'], reason: 'tệp mẫu đổi thì ghi lại mốc');
      expect(s.ok, greaterThanOrEqualTo(b['ok']! as int), reason: 'số dòng đúng giảm: $s');
      expect(s.wrong, lessThanOrEqualTo(b['wrong']! as int), reason: 'số dòng sai lọt tăng: $s');
    });
  }

  tearDownAll(() {
    if (!write) return;
    baselineFile.writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(results)}\n');
  });
}
