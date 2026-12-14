// Phần chung của các bước test trên máy ảo do `tools/device_flows.sh` điều khiển (rà soát Flutter 08/12/2026, mục 6):
// mở CSDL thật của app (thư mục và khóa mặc định), không phải CSDL riêng của test như encrypted_db_test.
//
// Các tệp *_flow.dart không có đuôi _test nên `flutter test integration_test` không chạy chúng; chỉ kịch bản gọi từng
// tệp, theo thứ tự, trên máy ảo mới (kịch bản xóa dữ liệu bản dev trước khi chạy).
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/journal_db.dart';
import 'package:path_provider/path_provider.dart';
import 'package:wholewell/platform/android_db_key_store.dart';

/// Tên sản phẩm của luồng "Đã uống" khi app đã đóng.
const closedAppProduct = 'Magie thử trên máy';

/// Tên sản phẩm của luồng nhắc giờ khi máy đang khóa.
const lockedProduct = 'Kẽm thử trên máy';

/// Số viên trong hộp lúc tạo; mỗi lần uống trừ một viên.
const boxTablets = 30.0;

/// Lịch nhắc cách lúc tạo ít nhất chừng này: đủ cho kịch bản cài bản dev, mở app để đặt chuông rồi đóng app.
const flowLead = Duration(minutes: 2);

/// CSDL của app, như `bootstrap.dart` mở: thư mục hỗ trợ của app, khóa mặc định trong Android Keystore.
Future<DbOpener> appOpener() async =>
    DbOpener(files: DbFiles(await getApplicationSupportDirectory()), keys: const AndroidDbKeyStore());

Future<DriftJournalRepository> openAppJournal() async {
  final r = await (await appOpener()).open();
  expect(r, isA<Opened>(), reason: 'CSDL của app phải mở được: $r');
  return (r as Opened).repository;
}

String today() => dayKey(clock.now());

/// Phút trong ngày cách bây giờ ít nhất [lead] (làm tròn lên phút kế tiếp).
int minutesFromNow(Duration lead) {
  final t = clock.now().add(lead);
  return t.hour * 60 + t.minute + 1;
}

/// In một dòng cho kịch bản đọc (vd. giờ nhắc để biết chờ bao lâu).
void report(String key, Object value) {
  // ignore: avoid_print, kịch bản đọc dòng này từ đầu ra của flutter test.
  print('WW_FLOW $key=$value');
}
