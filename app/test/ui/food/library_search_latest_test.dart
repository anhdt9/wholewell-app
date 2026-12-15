// Tìm trong thư viện: gõ nhanh chỉ chạy lệnh mới nhất.
// (Tách từ `audit_flow_perf_2026_12_03_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:flutter_test/flutter_test.dart';
import 'package:wholewell/data/services/background_host.dart';

/// Lệnh tìm giả: ghi lại chữ đã chạy, trả danh sách chữ đã chạy tới giờ.
BackgroundCall<List<String>, List<String>> _record(String q) => (ran) async {
  ran.add(q);
  await Future<void>.delayed(const Duration(milliseconds: 20));
  return List.of(ran);
};

void main() {
  test('H7: gõ nhanh thì lệnh tìm đang chờ bị thay, chỉ chạy lệnh mới nhất', () async {
    final host = await BackgroundHost.spawn<List<String>>(() => <String>[]);
    addTearDown(host.close);
    // Lệnh đầu chạy; ba lệnh sau tới khi lệnh đầu chưa xong: lệnh 2, 3 bị thay, chỉ lệnh 4 chạy.
    final results = await Future.wait([
      for (final q in ['a', 'ab', 'abc', 'abcd']) host.runLatest(#search, _record(q), superseded: const ['bỏ']),
    ]);
    expect(results[0], ['a']);
    expect(results[1], ['bỏ']);
    expect(results[2], ['bỏ']);
    expect(results[3], ['a', 'abcd']);
  });
}
