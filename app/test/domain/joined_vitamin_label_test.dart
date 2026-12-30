// Thử trên máy 11/12/2026: OCR đọc liền "VitaminC 90 mg" nên dòng thành tên tự do, không so mức khuyến nghị và không
// kiểm giới hạn an toàn; số %DV của dòng trên dính vào đầu tên ("125% Chloride"); ngày tra nguồn ghi kiểu ISO.
import 'package:flutter_test/flutter_test.dart';
import 'package:wholewell/domain/supplement_label_parser.dart';
import 'package:wholewell/ui/core/date_time_format.dart';

ParsedIngredientLine _line(String raw) => SupplementLabelParser.parseLines([raw]).single;

void main() {
  test('tên vitamin viết liền vẫn nhận ra chất', () {
    for (final (raw, id) in const [
      ('VitaminA 1050 mcg', 'vitA'),
      ('VitaminC 90 mg', 'vitC'),
      ('VitaminD 125 mcg', 'vitD'),
      ('VitaminD3 25 mcg', 'vitD'),
      ('VitaminE 13.5 mg', 'vitE'),
      ('VitaminK2 100 mcg', 'vitK'),
      ('VitaminB6 2 mg', 'vitB6'),
      ('VitaminB12 6 mcg', 'vitB12'),
      ('VitaminB-12 6 mcg', 'vitB12'),
      ('Vitamin C 90 mg', 'vitC'),
    ]) {
      final p = _line(raw);
      expect(p.nutrientId, id, reason: raw);
      expect(p.freeName, isNull, reason: raw);
    }
  });

  test('vitamin D viết liền vượt giới hạn được tính như dòng có dấu cách', () {
    final joined = _line('VitaminD 125 mcg');
    final spaced = _line('Vitamin D 125 mcg');
    expect((joined.nutrientId, joined.amount, joined.unit), (spaced.nutrientId, spaced.amount, spaced.unit));
  });

  test('không tách chữ cái của từ tiếng nước khác hay từ khác', () {
    // "Vitamina C" (Tây Ban Nha), "Vitamine C" (Pháp): chữ "a", "e" không phải tên chất.
    expect(_line('Vitamina C 90 mg').nutrientId, isNot('vitA'));
    expect(_line('Vitamine C 90 mg').nutrientId, isNot('vitE'));
    expect(_line('Vitality Blend 100 mg').nutrientId, isNull);
  });

  test('bỏ số phần trăm dính ở đầu tên tự do', () {
    // Clorua là vi chất có giới hạn: phải nhận ra, không thành chất khác (ảnh chụp thật 30/12/2026).
    expect(_line('125% Chloride 72 mg').nutrientId, 'chloride');
    expect(_line('250% Lycopene 300 mcg').freeName, 'Lycopene');
    expect(_line('100 % Lutein 250 mcg').freeName, 'Lutein');
    expect(_line('Lutein 250 mcg').freeName, 'Lutein');
  });

  test('ngày tra nguồn ghi kiểu dd/MM/yyyy', () {
    expect(fmtIsoDate('2026-11-23'), '23/11/2026');
    expect(fmtIsoDate('11/2025'), '11/2025');
  });
}
