/// Đo bộ đọc nhãn trên bộ thử NIH DSLD đầy đủ ở `tools/.cache/label_corpus` (chạy tay, không chạy ở CI):
///
///     LABEL_CORPUS=1 flutter test test/domain/label_ocr/label_corpus_eval_test.dart
///
/// Không có biến `LABEL_CORPUS` thì bỏ qua (bộ đầy đủ chạy lâu, CI không có bộ thử).
/// Mỗi nhãn cần `truth.json` và `<bản>.ocr.json` (do `tools/label_corpus/run_ocr_eval.py` lấy từ máy ảo). In số đo
/// của đường đọc cũ (chữ do `OcrService` cũ ghép) và đường đọc mới (dựng bảng từ tọa độ). Đặt biến môi trường
/// `LABEL_EVAL_DUMP=<thư mục>` để ghi từng nhãn ra tệp xem lỗi.
@Tags(['corpus'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/label_ocr/label_table_builder.dart';
import 'package:wholewell/domain/label_percent_check.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

import 'label_corpus_scoring.dart';

void main() {
  final corpus = Directory('../tools/.cache/label_corpus');

  test('bộ thử DSLD: số đo trước và sau', () {
    if (Platform.environment['LABEL_CORPUS'] == null) {
      markTestSkipped('Đặt LABEL_CORPUS=1 để chạy');
      return;
    }
    if (!corpus.existsSync()) {
      markTestSkipped('Chưa có bộ thử ở ${corpus.path}');
      return;
    }
    final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());
    final dumpDir = Platform.environment['LABEL_EVAL_DUMP'];
    // Cố định tập nhãn để so hai lần chạy khi bộ thử còn đang lớn: tệp liệt kê id, mỗi dòng một id.
    final idsFile = Platform.environment['LABEL_EVAL_IDS'];
    final onlyIds = idsFile == null ? null : File(idsFile).readAsLinesSync().map((l) => l.trim()).toSet();
    final dump = StringBuffer();
    for (final variant in ['flat', 'photo']) {
      final before = LabelScore();
      final after = LabelScore();
      var noText = 0;
      for (final dir in corpus.listSync().whereType<Directory>().toList()..sort((a, b) => a.path.compareTo(b.path))) {
        final id = dir.uri.pathSegments.where((s) => s.isNotEmpty).last;
        if (onlyIds != null && !onlyIds.contains(id)) continue;
        final ocrFile = File('${dir.path}/$variant.ocr.json');
        final truthFile = File('${dir.path}/truth.json');
        if (!ocrFile.existsSync() || !truthFile.existsSync()) continue;
        final want = truthRows(jsonDecode(truthFile.readAsStringSync()) as Map<String, Object?>);
        if (want.isEmpty) continue;
        final probe = jsonDecode(ocrFile.readAsStringSync()) as Map<String, Object?>;
        // Ảnh lớn nhất trong PDF đôi khi chỉ là ảnh nền (chữ nhãn ở dạng vector): không có chữ để đọc, bỏ qua.
        final page = pageFromProbe(probe);
        if (page.lines.length < 5) {
          noText++;
          continue;
        }
        // Trước: kết quả đường đọc cũ (bản app lúc chạy OCR) ghi sẵn trong tệp.
        final old = (probe['currentParsed'] as List? ?? const []).cast<Map<String, Object?>>();
        final b = scoreLabel(want, [for (final j in old) gotOfProbe(j, pack)]);
        before.add(b);
        final rows = LabelTableBuilder.build(page);
        final newLines = [for (final r in rows) r.text];
        final parsed = SupplementLabelParser.parsePackage(
          newLines,
          uncertainRows: {
            for (final (i, r) in rows.indexed)
              if (r.uncertain) i,
          },
        ).ingredients;
        final a = scoreLabel(want, [for (final p in parsed) gotOf(p, pack)]);
        after.add(a);
        if (dumpDir != null && (a.ok < a.rows || a.extra > 0)) {
          dump
            ..writeln(
              '=== $variant $id  đúng ${a.ok}/${a.rows} sai ${a.wrong} cần kiểm ${a.flagged} sót ${a.missing} '
              'thừa ${a.extra}',
            )
            ..writeln('  đáp án: ${[for (final w in want) '${w.nutrientId} ${w.amount} ${w.unit?.name}'].join(' | ')}')
            ..writeln(
              '  ra: ${[for (final p in parsed)
                if (p.nutrientId != null) '${p.nutrientId} ${p.amount} ${p.unit?.name}${_mark(pack, p)}'].join(' | ')}',
            )
            ..writeln('  nguồn:')
            ..writeAll([
              for (final p in parsed)
                if (p.nutrientId != null) '    ${p.nutrientId} ${p.amount} ${p.unit?.name} <${p.rawLine}>\n',
            ])
            ..writeln('  hàng:')
            ..writeAll([for (final l in newLines) '    $l\n']);
        }
      }
      if (before.labels == 0) continue;
      // Kết quả đo in ra để ghi vào status; test không đặt ngưỡng (bộ thử thay đổi theo lần tải).
      // ignore: avoid_print, công cụ đo chạy tay, in kết quả ra màn hình.
      print('[$variant] bỏ $noText nhãn không có chữ\n[$variant] trước: $before\n[$variant] sau:   $after');
    }
    if (dumpDir != null) File('$dumpDir/label_eval_dump.txt').writeAsStringSync(dump.toString());
  });
}

/// Dấu sau dòng trong tệp kết quả: " ?" dòng cần kiểm; " %" dòng có số % trên nhãn và lượng khớp với số đó (lượng có lẽ
/// đúng với nhãn, đáp án DSLD có thể ghi khác).
String _mark(ReferencePack pack, ParsedIngredientLine p) {
  final g = gotOf(p, pack);
  if (g.amount != p.amount) return ' →${g.amount}';
  if (g.flagged) return ' ?';
  final hasDv = (pack.labelDailyValues[p.nutrientId == 'folicAcid' ? 'folate' : p.nutrientId] ?? const []).isNotEmpty;
  if (p.labelPercents.isEmpty || !hasDv) return '';
  final m = LabelPercentCheck.check(
    pack,
    nutrientId: p.nutrientId,
    amount: p.amount,
    unit: p.unit,
    percents: p.labelPercents,
  );
  return m == null ? ' %' : '';
}
