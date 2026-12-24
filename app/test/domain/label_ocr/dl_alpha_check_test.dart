// Nhìn nét chữ trước "-alpha" (vitamin E) khi OCR đọc ra "d-alpha": "dl" (tổng hợp) hay "d" (tự nhiên).
//
// Ô chữ trong test/fixtures/dl_alpha cắt từ nhãn thật của NIH DSLD (tên tệp là mã nhãn, chỉ có chữ quanh "d-alpha"), đúng
// như app cắt. Trừ 243758, mọi ô là chỗ ML Kit đọc thành "d-alpha". `pages.json.gz`: chữ và tọa độ ML Kit đọc ra trên bốn
// nhãn "dl-alpha" trước đây thành vitamin E tự nhiên mà không báo, khuôn như test/fixtures/labels.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:wholewell/domain/label_ocr/dl_alpha_check.dart';
import 'package:wholewell/domain/label_ocr/label_second_read.dart';
import 'package:wholewell/domain/label_ocr/label_table_builder.dart';
import 'package:wholewell/domain/label_ocr/ocr_page.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';

/// (mã nhãn, góc dòng chữ, chữ "D" hoa, có gì khó).
const _dl = [
  ('17019', -0.6, false, 'chữ nghiêng, có ngoặc'),
  ('331460', 0.0, false, 'mọi lần đọc đều ra "d-alpha"'),
  ('250003', 0.0, false, 'liền "-tocopheryl"'),
  ('64232', 0.0, false, ''),
  ('326329', 1.1, false, ''),
  ('56673', 0.0, false, ''),
  ('260508', 0.0, false, ''),
  ('82252', 1.6, false, 'ML Kit đọc "dh-Alpha"'),
  ('17190', 0.0, false, 'chữ sáng trên nền tối, mờ nhạt'),
  ('26008', 0.0, false, 'chữ nhỏ'),
  ('334279', 0.0, true, '"Dl-Alpha"'),
  ('243758', 0.0, true, '"DL-alpha"'),
];
const _d = [
  ('15504', 4.4, false, 'ảnh chụp nghiêng'),
  ('178492', 0.0, false, 'chữ nhỏ'),
  ('299133', 5.4, false, 'chữ cong'),
  ('261055', 5.2, false, 'có vạch kẻ bảng'),
  ('284554', -91.4, false, 'nhãn xoay ngang'),
  ('275915', 0.0, false, 'chữ trắng trên nền đen'),
  ('288044', 10.7, false, 'nghiêng nhiều, dính hàng trên và dưới'),
  ('246430', 0.0, false, 'chữ rất nhỏ'),
  ('19213', 0.0, true, '"(D-alpha"'),
  ('303094', 0.0, true, 'chữ hẹp'),
  ('259923', 1.5, true, 'nền xám'),
];

/// Nhìn không rõ thì không được kết luận là "d".
const _unclear = [
  ('243938', 0.0, false, '"dl-Alpha" mờ'),
  ('272787', 0.0, false, '"dl-ALPHA" toàn chữ hoa'),
  ('328343', -1.1, false, '"d-alpha" mờ'),
];

Future<(Uint8List, int, int)> _gray(String id) async {
  final codec = await ui.instantiateImageCodec(File('test/fixtures/dl_alpha/$id.jpg').readAsBytesSync());
  final image = (await codec.getNextFrame()).image;
  final rgba = (await image.toByteData())!;
  return (
    Uint8List.fromList([for (var i = 0; i < image.width * image.height; i++) rgba.getUint8(4 * i)]),
    image.width,
    image.height,
  );
}

/// Xoay ảnh 90° thuận chiều kim đồng hồ.
(Uint8List, int, int) _turn((Uint8List, int, int) image) {
  final (g, w, h) = image;
  return (
    Uint8List.fromList([
      for (var y = 0; y < w; y++)
        for (var x = 0; x < h; x++) g[(h - 1 - x) * w + y],
    ]),
    h,
    w,
  );
}

OcrWord _word(String text, double left, double right) => OcrWord(text, OcrBox(left, 100, right, 130));

OcrPage _page(List<OcrWord> words) => OcrPage([
  OcrTextLine.box(
    words.map((w) => w.text).join(' '),
    OcrBox(words.first.box.left, 100, words.last.box.right, 130),
    words: words,
  ),
]);

/// Chữ của dòng sau khi nhìn ảnh ra [prefix] ở mọi chỗ.
String _seen(List<OcrWord> words, AlphaPrefix prefix) {
  final page = _page(words);
  return DlAlphaCheck.apply(page, [for (final m in DlAlphaCheck.find(page)) (m, prefix)]).lines.single.text;
}

ParsedIngredientLine _vitE(List<String> rows) =>
    SupplementLabelParser.parsePackage(rows).ingredients.singleWhere((p) => p.nutrientId == 'vitE');

String _formOf(List<String> rows) => _vitE(rows).form;

void main() {
  group('nhìn ô chữ của nhãn thật', () {
    for (final (expected, crops) in [(AlphaPrefix.dl, _dl), (AlphaPrefix.d, _d), (AlphaPrefix.unclear, _unclear)]) {
      for (final (id, angle, capital, note) in crops) {
        test('$id ra ${expected.name}${note.isEmpty ? '' : ' ($note)'}', () async {
          final (gray, w, h) = await _gray(id);
          expect(DlAlphaCheck.read(gray, w, h, angle: angle, capital: capital), expected);
        });
      }
    }

    test('nhãn xoay 90°, 180°, 270° vẫn ra như ảnh thẳng', () async {
      for (final (id, expected) in [('331460', AlphaPrefix.dl), ('275915', AlphaPrefix.d)]) {
        var image = await _gray(id);
        for (final angle in [90.0, 180.0, 270.0, 360.0]) {
          image = _turn(image);
          final (gray, w, h) = image;
          expect(DlAlphaCheck.read(gray, w, h, angle: angle, capital: false), expected, reason: '$id xoay $angle');
        }
      }
    });

    test('ô trắng, ô đen trắng xen kẽ: không rõ, không lỗi', () {
      for (final gray in [
        Uint8List.fromList(List.filled(200 * 80, 255)),
        Uint8List.fromList([for (var i = 0; i < 200 * 80; i++) i.isEven ? 0 : 255]),
      ]) {
        expect(DlAlphaCheck.read(gray, 200, 80, angle: 0, capital: false), AlphaPrefix.unclear);
        expect(DlAlphaCheck.read(gray, 200, 80, angle: 0, capital: true), AlphaPrefix.unclear);
      }
    });
  });

  group('chữ OCR thật và ô ảnh thật của nhãn "dl-alpha": từ tự nhiên thành tổng hợp', () {
    final pages = jsonDecode(
      utf8.decode(gzip.decode(File('test/fixtures/dl_alpha/pages.json.gz').readAsBytesSync())),
    ) as Map<String, Object?>;
    for (final (id, amount) in [('17019', 200), ('250003', 15), ('64232', 30), ('331460', 5)]) {
      test(id, () async {
        final page = OcrPage.fromJson(pages[id]! as Map<String, Object?>);
        final (gray, w, h) = await _gray(id);
        AlphaPrefix look(AlphaMention m) {
          if (!page.lines[m.line].text.startsWith(RegExp('Vi?tamin E'))) return AlphaPrefix.unclear;
          // Ô mẫu đúng là ô app cắt cho dòng này.
          final scale = DlAlphaCheck.readHeight / m.textHeight;
          expect(w, closeTo(m.crop.width * scale, 5));
          expect(h, closeTo(m.crop.height * scale, 5));
          return DlAlphaCheck.read(gray, w, h, angle: m.angle, capital: m.capital);
        }

        final seen = DlAlphaCheck.apply(page, [for (final m in DlAlphaCheck.find(page)) (m, look(m))]);
        expect(_formOf(LabelTableBuilder.buildLines(page)), NutrientForm.natural2r, reason: 'chưa nhìn ảnh');
        final e = _vitE(LabelTableBuilder.buildLines(seen));
        expect(e.form, NutrientForm.synthetic2r);
        expect(e.amount, amount);
      });
    }
  });

  group('chỗ cần nhìn lại', () {
    test('mọi cách ML Kit đọc ra "d-alpha", kể cả khi tách thành hai từ', () {
      for (final words in [
        [_word('(as', 0, 40), _word('d-alpha', 50, 150)],
        [_word('(d-Alpha-Tocopheryl', 0, 260)],
        [_word('dalpha', 0, 100)],
        [_word('dh-Alpha', 0, 100)],
        [_word('d-Apha', 0, 100)],
        [_word('D-Alpha', 0, 100)],
        [_word('d-', 0, 25), _word('Alpha', 30, 100)],
        [_word('E(d-alpha', 0, 130)],
      ]) {
        final m = DlAlphaCheck.find(_page(words)).single;
        expect(m.capital, words.any((w) => w.text.contains('D')), reason: '$words');
        expect(m.textHeight, 30);
      }
    });

    test('đã đọc ra "dl", hay không phải "d" đứng riêng: không cần nhìn', () {
      for (final text in ['dl-alpha', 'di-Alpha', 'd1-alpha', 'DL-ALPHA', 'mixed-alpha', 'beta', 'gamma']) {
        expect(DlAlphaCheck.find(_page([_word(text, 0, 100)])), isEmpty, reason: text);
      }
      expect(DlAlphaCheck.find(_page([_word('Mixed', 0, 80), _word('alpha', 90, 150)])), isEmpty);
    });

    test('ô cắt nới về phía đầu chữ, theo hướng đọc của dòng; chữ nhỏ vẫn đủ 20 điểm ảnh', () {
      final crop = DlAlphaCheck.find(_page([_word('d-alpha', 100, 200)])).single.crop;
      expect(crop.left, lessThan(100 - 15));
      expect(crop.right - 200, lessThan(100 - crop.left));
      expect(crop.top, lessThan(100));
      expect(crop.bottom, greaterThan(130));

      // Nhãn xoay ngang, đọc từ dưới lên: đầu chữ ở dưới.
      final turned = DlAlphaCheck.find(
        OcrPage([
          OcrTextLine(
            text: 'd-alpha',
            corners: const [OcrPoint(100, 300), OcrPoint(100, 200), OcrPoint(130, 200), OcrPoint(130, 300)],
            words: const [OcrWord('d-alpha', OcrBox(100, 200, 130, 300))],
          ),
        ]),
      ).single;
      expect(turned.angle, closeTo(-90, 0.1));
      expect(turned.textHeight, 30);
      expect(turned.crop.bottom - 300, greaterThan(15));
      expect(200 - turned.crop.top, lessThan(10));

      final tiny = DlAlphaCheck.find(
        OcrPage([
          OcrTextLine.box(
            'd-alpha',
            const OcrBox(0, 100, 40, 111),
            words: const [OcrWord('d-alpha', OcrBox(0, 100, 40, 111))],
          ),
        ]),
      ).single;
      expect(tiny.crop.height, greaterThanOrEqualTo(20));
    });
  });

  group('sửa chữ theo kết quả nhìn ảnh', () {
    test('"dl": thành "dl-alpha", giữ ngoặc và phần sau', () {
      expect(_seen([_word('(d-alpha', 0, 100), _word('tocopheryl', 110, 200)], AlphaPrefix.dl), '(dl-alpha tocopheryl');
      expect(_seen([_word('d-Alpha-Tocopheryl', 0, 200)], AlphaPrefix.dl), 'dl-Alpha-Tocopheryl');
      expect(_seen([_word('D-Alpha', 0, 100)], AlphaPrefix.dl), 'DL-Alpha');
      expect(_seen([_word('(as', 0, 40), _word('d-', 50, 70), _word('Apha', 75, 130)], AlphaPrefix.dl), '(as dl-Alpha');
    });

    test('"d": viết lại đúng "d-alpha" khi OCR sót dấu gạch hay sót chữ', () {
      expect(_seen([_word('(dalpha', 0, 100)], AlphaPrefix.d), '(d-alpha');
      expect(_seen([_word('dh-Apha', 0, 100)], AlphaPrefix.d), 'd-Alpha');
      expect(_seen([_word('D-alpha', 0, 100)], AlphaPrefix.d), 'D-alpha');
    });

    test('không rõ: giữ chữ đã đọc, chỉ thêm dấu; bộ đọc nhãn bỏ dấu và coi là chưa rõ dạng', () {
      final text = _seen([
        for (final (i, w) in 'Vitamin E (as d-alpha tocopheryl acetate) 15 mg'.split(' ').indexed)
          _word(w, i * 100, i * 100 + 90),
      ], AlphaPrefix.unclear);
      expect(text, 'Vitamin E (as d$unreadableChar-alpha tocopheryl acetate) 15 mg');
      final pkg = SupplementLabelParser.parsePackage([text]);
      expect(pkg.ingredients.single.form, NutrientForm.unknown);
      expect(pkg.ingredients.single.labelForm, 'd-alpha tocopheryl acetate');
      expect(pkg.ingredients.single.rawLine, isNot(contains(unreadableChar)));
      expect(pkg.rawLines.single, isNot(contains(unreadableChar)));
    });

    test('hai chỗ trên một dòng: sửa đúng từng chỗ', () {
      final page = _page([
        _word('d-', 0, 20),
        _word('alpha', 25, 90),
        _word('hay', 100, 130),
        _word('d-alpha', 140, 230),
      ]);
      final [a, b] = DlAlphaCheck.find(page);
      expect(
        DlAlphaCheck.apply(page, [(a, AlphaPrefix.dl), (b, AlphaPrefix.d)]).lines.single.text,
        'dl-alpha hay d-alpha',
      );
    });

    test('OCR đọc chữ "l" thành "i", "1", "|", hay tách từ: vẫn là "dl-alpha", không cần nhìn ảnh', () {
      for (final words in [
        [_word('(di-Alpha', 0, 100)],
        [_word('(d1-Alpha', 0, 100)],
        [_word('(d|-Alpha', 0, 100)],
        [_word('(dl-Apha', 0, 100)],
        [_word('(dl', 0, 30), _word('-Alpha', 35, 100)],
      ]) {
        expect(_seen(words, AlphaPrefix.d), '(dl-Alpha');
      }
    });
  });

  group('dạng vitamin E của dòng', () {
    test('"dl-alpha" tổng hợp, "d-alpha" tự nhiên, "mixed alpha" không phải "d alpha"', () {
      expect(_formOf(['Vitamin E (as dl-alpha tocopheryl acetate) 15 mg']), NutrientForm.synthetic2r);
      expect(_formOf(['Vitamin E (as d-alpha tocopheryl acetate) 15 mg']), NutrientForm.natural2r);
      expect(_formOf(['Vitamin E (as mixed alpha tocopherols) 15 mg']), NutrientForm.unknown);
    });

    test('hàng tên có dấu không rõ, lượng ở hàng dưới: vẫn là chưa rõ dạng', () {
      expect(_formOf(['Vitamin E (as d$unreadableChar-alpha tocopherol)', '15 mg 100%']), NutrientForm.unknown);
      expect(_formOf(['Vitamin E (as d-alpha tocopherol)', '15 mg 100%']), NutrientForm.natural2r);
    });

    group('gộp hai lần đọc', () {
      const d = 'd-alpha';
      const dl = 'dl-alpha';
      const unclear = 'd$unreadableChar-alpha';
      String merged(String first, String? second) {
        String row(String prefix) => 'Vitamin E (as $prefix tocopherol) 15 mg';
        final m = LabelSecondRead.merge(
          ['Zinc 11 mg', row(first)],
          const {},
          ['Zinc 11 mg', if (second != null) row(second)],
          const {},
        );
        return _formOf(m.lines);
      }

      test('lần đầu nhìn không rõ, lần hai (ảnh phóng) nhìn rõ: theo lần hai', () {
        expect(merged(unclear, d), NutrientForm.natural2r);
        expect(merged(unclear, dl), NutrientForm.synthetic2r);
        expect(merged(unclear, unclear), NutrientForm.unknown);
        expect(merged(unclear, null), NutrientForm.unknown);
      });

      test('lần đầu ra "d" mà lần hai ra "dl": không rõ; "dl" ở lần đầu thì giữ', () {
        expect(merged(d, dl), NutrientForm.unknown);
        expect(merged(d, d), NutrientForm.natural2r);
        expect(merged(d, unclear), NutrientForm.natural2r);
        expect(merged(d, null), NutrientForm.natural2r);
        expect(merged(dl, d), NutrientForm.synthetic2r);
      });
    });

    test('dấu không rõ đi qua bước dựng bảng', () {
      final page = DlAlphaCheck.apply(
        _page([
          for (final (i, w) in 'Vitamin E (as d-alpha tocopherol) 15 mg'.split(' ').indexed)
            _word(w, i * 60, i * 60 + 55),
        ]),
        const [],
      );
      final seen = DlAlphaCheck.apply(page, [for (final m in DlAlphaCheck.find(page)) (m, AlphaPrefix.unclear)]);
      expect(_formOf(LabelTableBuilder.buildLines(page)), NutrientForm.natural2r);
      expect(_formOf(LabelTableBuilder.buildLines(seen)), NutrientForm.unknown);
    });
  });
}
