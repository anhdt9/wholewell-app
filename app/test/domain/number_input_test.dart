import 'package:flutter_test/flutter_test.dart';
import 'package:wholewell/domain/number_format.dart';
import 'package:wholewell/domain/number_input.dart';

void main() {
  test('dấu chấm trước đúng ba chữ số là hàng nghìn, như số app hiện (lỗi "1.500" thành 1,5)', () {
    expect(parseNumberInput('1.500'), 1500);
    expect(parseNumberInput('2.000'), 2000);
    expect(parseNumberInput('12.345'), 12345);
    expect(parseNumberInput('1.234.567'), 1234567);
    expect(parseNumberInput(' 1 500 '), 1500);
  });

  test('dấu phẩy là thập phân; dấu chấm khác cũng là thập phân (bàn phím chỉ có dấu chấm)', () {
    expect(parseNumberInput('1,5'), 1.5);
    expect(parseNumberInput('1,500'), 1.5);
    expect(parseNumberInput('0,25'), 0.25);
    expect(parseNumberInput(',5'), 0.5);
    expect(parseNumberInput('1.5'), 1.5);
    expect(parseNumberInput('68.5'), 68.5);
    expect(parseNumberInput('2.25'), 2.25);
    expect(parseNumberInput('1.2345'), 1.2345);
    expect(parseNumberInput('0.500'), 0.5, reason: 'bắt đầu bằng 0 thì không phải hàng nghìn');
    expect(parseNumberInput('.5'), 0.5);
    expect(parseNumberInput('300'), 300);
    expect(parseNumberInput('1,'), 1);
  });

  test('có cả hai dấu: dấu đứng sau là thập phân', () {
    expect(parseNumberInput('1.234,5'), 1234.5);
    expect(parseNumberInput('1,234.5'), 1234.5);
    expect(parseNumberInput('1.234.567,25'), 1234567.25);
  });

  test('chữ, nhóm sai, NaN, Infinity, số mũ: không đọc được; dấu trừ giữ để ô báo số âm', () {
    for (final bad in [
      '',
      '   ',
      '.',
      ',',
      'abc',
      '1.2.3',
      '1,5.3',
      '12.34.567',
      '1.234,5,6',
      'NaN',
      'Infinity',
      '1e5',
      '--1',
      '1-',
    ]) {
      expect(parseNumberInput(bad), isNull, reason: '"$bad"');
    }
    expect(parseNumberInput('-10'), -10);
    expect(parseNumberInput('-1.500'), -1500);
  });

  test('số điền sẵn để sửa giữ phần lẻ và đọc lại đúng số đã lưu', () {
    expect(fmtInput(54.6), '54,6');
    expect(fmtInput(170.5), '170,5');
    expect(fmtInput(170), '170');
    expect(fmtInput(100), '100');
    expect(fmtInput(50.1), '50,1');
    for (final v in [54.6, 170.5, 170.0, 100.0, 1000.5, 1500.0, 45.25]) {
      expect(parseNumberInput(fmtInput(v)), v, reason: '$v');
    }
  });
}
