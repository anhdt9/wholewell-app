/// Đo bộ đọc nhãn trên bộ thử NIH DSLD đầy đủ ở `tools/.cache/label_corpus` (chạy tay, không chạy ở CI):
///
///     LABEL_CORPUS=1 flutter test test/domain/label_ocr/label_corpus_eval_test.dart
///
/// Không có biến `LABEL_CORPUS` thì bỏ qua (bộ đầy đủ chạy lâu, CI không có bộ thử).
/// Mỗi nhãn cần `truth.json` và `<bản>.ocr.json` (do `tools/label_corpus/run_ocr_eval.py` lấy từ máy ảo). In số đo
/// của đường đọc cũ (chữ do `OcrService` cũ ghép) và đường đọc mới (dựng bảng từ tọa độ). Đặt biến môi trường
/// `LABEL_EVAL_DUMP=<thư mục>` để ghi từng nhãn ra tệp xem lỗi (`label_scores.txt`: điểm từng nhãn, để so hai lần chạy).
/// `LABEL_EVAL_VARIANTS=flat,photo` (mặc định) chọn bản ảnh; bản `a+b` (vd. `flat+crop2`) gộp lần đọc `a` với lần đọc
/// vùng bảng cắt riêng `b` như app. `LABEL_EXPORT_REGIONS=1` ghi `<bản>.region.json` (vùng bảng app sẽ cắt) để tạo ảnh
/// cắt cho lần đọc thứ hai.
@Tags(['corpus'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/label_ocr/label_second_read.dart';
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
    final formMiss = StringBuffer();
    final wrongDump = StringBuffer();
    final missingDump = StringBuffer();
    // Điểm từng nhãn (cả nhãn đúng hết) để so hai bản ảnh hay hai lần chạy trên cùng tập nhãn.
    final scores = StringBuffer();
    // Dòng đáp án DSLD sai, đã đối chiếu ảnh nhãn: không chấm.
    final errata = {
      for (final r
          in ((jsonDecode(File('../tools/label_corpus/truth_errata.json').readAsStringSync())
                      as Map<String, Object?>)['rows']!
                  as List)
              .cast<Map<String, Object?>>())
        (r['id']! as String, r['nutrient']! as String),
    };
    for (final variant in (Platform.environment['LABEL_EVAL_VARIANTS'] ?? 'flat,photo').split(',')) {
      final before = LabelScore();
      final after = LabelScore();
      var noText = 0;
      // Dạng trên nhãn: dòng đáp án có dạng (DSLD) mà bộ đọc ra cùng chất; có dạng; dạng có chung một từ với DSLD.
      var formRows = 0;
      var formGot = 0;
      var formMatch = 0;
      // Mục "Chưa nhận ra": số hàng; dòng đáp án không có trong kết quả mà lượng có ở một hàng của mục.
      var unrecRows = 0;
      var unrecCovers = 0;
      for (final dir in corpus.listSync().whereType<Directory>().toList()..sort((a, b) => a.path.compareTo(b.path))) {
        final id = dir.uri.pathSegments.where((s) => s.isNotEmpty).last;
        if (onlyIds != null && !onlyIds.contains(id)) continue;
        final parts = variant.split('+');
        final ocrFile = File('${dir.path}/${parts.first}.ocr.json');
        final truthFile = File('${dir.path}/truth.json');
        if (!ocrFile.existsSync() || !truthFile.existsSync()) continue;
        final want = truthRows(jsonDecode(truthFile.readAsStringSync()) as Map<String, Object?>)
            .where((w) => !errata.contains((id, w.nutrientId)))
            .toList();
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
        if (Platform.environment['LABEL_EXPORT_REGIONS'] != null && parts.length == 1) {
          final r = LabelTableBuilder.tableRegion(page);
          if (r != null) {
            File('${dir.path}/$variant.region.json').writeAsStringSync(
              jsonEncode({'l': r.box.left, 't': r.box.top, 'r': r.box.right, 'b': r.box.bottom, 'h': r.textHeight}),
            );
          }
        }
        // Bản "a+b" (vd. flat+crop2): như app, gộp lần đọc cả ảnh với lần đọc vùng bảng cắt riêng (LabelSecondRead).
        final rows = LabelTableBuilder.build(page);
        var newLines = [for (final r in rows) r.text];
        var uncertain = {
          for (final (i, r) in rows.indexed)
            if (r.uncertain) i,
        };
        final second = parts.length > 1 ? File('${dir.path}/${parts[1]}.ocr.json') : null;
        if (second != null && second.existsSync()) {
          final rows2 = LabelTableBuilder.build(
            pageFromProbe(jsonDecode(second.readAsStringSync()) as Map<String, Object?>),
          );
          final m = LabelSecondRead.merge(
            newLines,
            uncertain,
            [for (final r in rows2) r.text],
            {
              for (final (i, r) in rows2.indexed)
                if (r.uncertain) i,
            },
          );
          newLines = m.lines;
          uncertain = m.uncertainLines;
        }
        final pkg = SupplementLabelParser.parsePackage(newLines, uncertainRows: uncertain);
        final parsed = pkg.ingredients;
        unrecRows += pkg.unrecognized.length;
        final gotIds = {for (final p in parsed) p.nutrientId == 'folicAcid' ? 'folate' : p.nutrientId};
        for (final w in want.where((w) => !gotIds.contains(w.nutrientId))) {
          if (pkg.unrecognized.any((u) => (u.amount - w.amount).abs() <= w.amount * 0.01)) unrecCovers++;
        }
        // Dòng app ra của chất có đáp án sai cũng không chấm (không thành "thừa").
        final scored = [
          for (final p in parsed)
            if (!errata.contains((id, p.nutrientId == 'folicAcid' ? 'folate' : p.nutrientId))) p,
        ];
        final a = scoreLabel(want, [for (final p in scored) gotOf(p, pack)]);
        for (final w in want.where((w) => w.forms.isNotEmpty)) {
          final p = parsed.where((p) => (p.nutrientId == 'folicAcid' ? 'folate' : p.nutrientId) == w.nutrientId);
          if (p.isEmpty) continue;
          formRows++;
          final lf = p.first.labelForm?.toLowerCase();
          final words = {for (final f in w.forms) ...RegExp('[a-z]{4,}').allMatches(f.toLowerCase()).map((m) => m[0]!)};
          if (lf != null) formGot++;
          if (lf != null && words.any(lf.contains)) {
            formMatch++;
          } else if (variant == 'flat') {
            formMiss.writeln('$id ${w.nutrientId} dsld=${w.forms} ra=<${p.first.labelForm}> | ${p.first.rawLine}');
          }
        }
        after.add(a);
        for (final w in a.missingLines) {
          // Hàng có chữ gần với tên chất trên nhãn (từ đầu của tên, từ 4 chữ cái), để biết OCR có đọc ra tên không.
          final key = RegExp('[a-z]{4,}').firstMatch(w.name.toLowerCase())?[0];
          final hits = key == null ? const <String>[] : newLines.where((l) => l.toLowerCase().contains(key)).toList();
          missingDump.writeln(
            '$variant $id  ${w.nutrientId} ${w.amount} ${w.unit?.name} <${w.name}>  hàng: '
            '${hits.isEmpty ? '-' : hits.map((h) => '<$h>').join(' ')}',
          );
        }
        for (final (w, k) in a.wrongLines) {
          final p = scored[k];
          wrongDump.writeln(
            '$variant $id  đáp án ${w.nutrientId} ${w.amount} ${w.unit?.name} <${w.name}>  ra ${p.nutrientId} '
            '${p.amount} ${p.unit?.name} ${p.form}  | ${p.rawLine}',
          );
        }
        scores.writeln('$variant $id ${a.ok} ${a.rows} ${a.wrong} ${a.flagged} ${a.missing} ${a.extra}');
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
            ..writeln('  chưa nhận ra: ${[for (final u in pkg.unrecognized) '<${u.text}>'].join(' ')}')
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
      // ignore: avoid_print, công cụ đo chạy tay.
      print('[$variant] dạng: dòng có dạng $formRows, ra dạng $formGot, khớp chữ DSLD $formMatch');
      // ignore: avoid_print, công cụ đo chạy tay.
      print('[$variant] chưa nhận ra: $unrecRows hàng, phủ $unrecCovers dòng đáp án bị sót');
      // Tiêu chí bỏ sót của đặc tả label-reading-accuracy không tính dòng có lượng nằm trong mục "Chưa nhận ra".
      final specMissing = after.missing - unrecCovers;
      // ignore: avoid_print, công cụ đo chạy tay.
      print(
        '[$variant] sót theo đặc tả (trừ dòng có trong "Chưa nhận ra"): $specMissing '
        '(${(100 * specMissing / after.rows).toStringAsFixed(1)}%)',
      );
    }
    if (dumpDir != null) File('$dumpDir/label_eval_dump.txt').writeAsStringSync(dump.toString());
    if (dumpDir != null) File('$dumpDir/label_form_miss.txt').writeAsStringSync(formMiss.toString());
    if (dumpDir != null) File('$dumpDir/label_wrong.txt').writeAsStringSync(wrongDump.toString());
    if (dumpDir != null) File('$dumpDir/label_missing.txt').writeAsStringSync(missingDump.toString());
    if (dumpDir != null) File('$dumpDir/label_scores.txt').writeAsStringSync(scores.toString());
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
