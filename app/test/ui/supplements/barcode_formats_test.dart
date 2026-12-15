// Quét mã: chỉ nhận EAN, UPC.
// (Tách từ `audit_flow_perf_2026_12_03_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:wholewell/data/services/barcode_service.dart';

void main() {
  test('T5: chỉ nhận mã sản phẩm (EAN, UPC), bỏ QR', () {
    expect(
      firstProductCode(const [
        Barcode(rawValue: 'https://vd.vn', format: BarcodeFormat.qrCode),
        Barcode(rawValue: ' 0123456789012 ', format: BarcodeFormat.ean13),
      ]),
      '0123456789012',
    );
    expect(firstProductCode(const [Barcode(rawValue: 'ABC', format: BarcodeFormat.code128)]), isNull);
  });
}
