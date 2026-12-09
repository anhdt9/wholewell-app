/// Mở trang web nguồn số liệu bằng trình duyệt của máy (đặc tả sua-nho-12-09, mục 3). Màn hình không gọi plugin; chỉ
/// service này dùng `platform_bridge`.
library;

import 'package:flutter/services.dart' show PlatformException;
import 'package:platform_bridge/platform_bridge.dart';

abstract interface class WebLinkService {
  /// Mở [url]; false khi link không phải `https` hoặc máy không có ứng dụng mở được.
  Future<bool> open(String url);
}

/// Chỉ nhận `https` có tên máy chủ; link lấy từ gói dữ liệu đi kèm bản cài.
bool isOpenableWebLink(String url) {
  final uri = Uri.tryParse(url);
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
}

class PlatformBridgeWebLinkService implements WebLinkService {
  const PlatformBridgeWebLinkService();

  @override
  Future<bool> open(String url) async {
    if (!isOpenableWebLink(url)) return false;
    try {
      return await SystemSettingsApi().openWebPage(url);
    } on PlatformException {
      return false;
    }
  }
}

/// Bản giả: ghi lại link đã mở; [result] là kết quả trả về.
class FakeWebLinkService implements WebLinkService {
  final opened = <String>[];
  bool result = true;

  @override
  Future<bool> open(String url) async {
    if (!isOpenableWebLink(url)) return false;
    opened.add(url);
    return result;
  }
}
