/// Cầu nối nền tảng dùng chung (Flutter plugin, Pigeon; ADR 0009): khóa an toàn (`SecureKeyApi`), lưu/chọn tệp
/// (`FileAccessApi`), mở cài đặt (`SystemSettingsApi`). Không chứa gì riêng của app: app truyền alias và tên tệp
/// khóa qua `PbKeyStoreConfig`. Mã trong `src/messages.g.dart` do Pigeon sinh từ `pigeon/messages.dart`.
library;

export 'src/messages.g.dart';
