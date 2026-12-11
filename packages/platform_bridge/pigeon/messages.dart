// Định nghĩa Pigeon của platform_bridge (ADR 0009). Sửa tệp này rồi sinh lại mã:
//   cd packages/platform_bridge && dart run pigeon --input pigeon/messages.dart && dart format lib/src/messages.g.dart
// Mã sinh được commit; CI sinh lại và kiểm `git diff --exit-code`.
import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartPackageName: 'platform_bridge',
    dartOut: 'lib/src/messages.g.dart',
    kotlinOut: 'android/src/main/kotlin/dev/platformbridge/platform_bridge/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'dev.platformbridge.platform_bridge'),
  ),
)
/// Kết quả đọc khóa: có khóa, chưa có, mất vĩnh viễn (alias mất, khóa bị vô hiệu, tệp hỏng khi máy mở khóa),
/// tạm không đọc được (máy đang khóa, lỗi khác).
enum PbKeyStatus { present, absent, lost, unavailable }

/// Tên khóa trong Android Keystore và tên tệp bản khóa trong `noBackupFilesDir`, do app quy định.
/// Đổi một trong hai là mất dữ liệu trên máy đã cài.
class PbKeyStoreConfig {
  PbKeyStoreConfig({required this.alias, required this.fileName});
  String alias;
  String fileName;
}

class PbKeyReadReply {
  PbKeyReadReply({required this.status, this.key});
  PbKeyStatus status;

  /// Khóa 32 byte khi [status] là `present`.
  Uint8List? key;
}

class PbPickedFile {
  PbPickedFile({required this.name, required this.bytes});
  String name;
  Uint8List bytes;
}

/// Khóa an toàn: khóa 32 byte do Dart tạo, mã hóa bằng khóa AES-256-GCM trong Android Keystore
/// (`setUnlockedDeviceRequired`). Thao tác chạy tuần tự trên một luồng nền. Không ghi khóa ra log.
@HostApi()
abstract class SecureKeyApi {
  @async
  PbKeyReadReply read(PbKeyStoreConfig config);

  /// Lỗi `exists` khi đã có bản khóa (không bao giờ ghi đè), `bad_key` khi khóa không đủ 32 byte.
  @async
  void create(PbKeyStoreConfig config, Uint8List key);

  @async
  void delete(PbKeyStoreConfig config);

  @async
  bool isDeviceUnlocked();
}

/// Lưu, chọn tệp qua bộ chọn của hệ thống (Storage Access Framework), không cần quyền bộ nhớ.
@HostApi()
abstract class FileAccessApi {
  /// Tên tệp đã lưu, hoặc null khi người dùng hủy. Lỗi `busy`, `no_file_picker`, `write_failed`.
  @async
  String? saveFile(String suggestedName, String mimeType, Uint8List bytes);

  /// Như [saveFile] nhưng chép từ tệp [sourcePath] (trong thư mục riêng của app) theo từng khúc, không nạp cả tệp vào
  /// bộ nhớ: cho tệp lớn (vd. xuất dữ liệu đọc được). Không xóa [sourcePath]; bên gọi tự xóa.
  @async
  String? saveFileFromPath(String suggestedName, String mimeType, String sourcePath);

  /// Tệp đã chọn, hoặc null khi người dùng hủy. Tệp lớn hơn [maxBytes] thì lỗi `read_failed` (giới hạn do app đưa vào,
  /// cùng số với lúc tạo bản sao lưu). Lỗi `busy`, `no_file_picker`, `read_failed`.
  @async
  PbPickedFile? pickFile(int maxBytes);
}

/// Mở màn cài đặt của app trong hệ thống; mở trang web bằng trình duyệt của máy.
@HostApi()
abstract class SystemSettingsApi {
  void openAppSettings();

  /// Mở [url] (chỉ `https`) bằng ứng dụng mặc định của máy. Trả false khi không có ứng dụng mở được hoặc link không
  /// hợp lệ.
  bool openWebPage(String url);
}

/// Bảo vệ chữ bí mật đang hiện (vd. mã khôi phục bản sao lưu): chặn chụp màn hình và ảnh xem trước ở danh sách app gần
/// đây, chép vào bộ nhớ tạm có đánh dấu nhạy cảm. Gắn với activity đang chạy.
@HostApi()
abstract class ScreenPrivacyApi {
  /// Bật, tắt `FLAG_SECURE` cho cửa sổ hiện tại.
  void setSecureScreen(bool secure);

  /// Chép [text] vào bộ nhớ tạm, đánh dấu `EXTRA_IS_SENSITIVE` (Android 13 trở lên không hiện chữ trong ô xem trước
  /// khi chép). Lỗi `no_clipboard` khi không có dịch vụ bộ nhớ tạm.
  void copySensitiveText(String text);
}
