/// Bảo vệ chữ bí mật đang hiện trên màn (mã khôi phục bản sao lưu): chặn chụp màn hình và ảnh xem trước ở danh sách
/// app gần đây, chép có đánh dấu nhạy cảm (rà soát tổng hợp trước MVP 11/12/2026, mục 5.3). Màn hình không gọi plugin;
/// chỉ service này dùng `platform_bridge`.
library;

import 'package:flutter/services.dart' show Clipboard, ClipboardData, MissingPluginException, PlatformException;
import 'package:platform_bridge/platform_bridge.dart';

abstract interface class ScreenPrivacyService {
  /// Bật, tắt chặn chụp màn hình cho cửa sổ của app.
  Future<void> setSecure(bool secure);

  /// Chép [text] vào bộ nhớ tạm, đánh dấu nhạy cảm khi nền tảng hỗ trợ.
  Future<void> copySensitive(String text);
}

class PlatformBridgeScreenPrivacyService implements ScreenPrivacyService {
  const PlatformBridgeScreenPrivacyService();

  @override
  Future<void> setSecure(bool secure) async {
    try {
      await ScreenPrivacyApi().setSecureScreen(secure);
    } on PlatformException {
      // Không có activity (app đang chuyển nền): lần mở màn sau bật lại.
    } on MissingPluginException {
      // Nền tảng chưa hỗ trợ.
    }
  }

  @override
  Future<void> copySensitive(String text) async {
    try {
      await ScreenPrivacyApi().copySensitiveText(text);
    } on PlatformException {
      await Clipboard.setData(ClipboardData(text: text));
    } on MissingPluginException {
      await Clipboard.setData(ClipboardData(text: text));
    }
  }
}

/// Bản giả: ghi lại các lần bật, tắt và chữ đã chép.
class FakeScreenPrivacyService implements ScreenPrivacyService {
  final secureCalls = <bool>[];
  final copied = <String>[];

  bool get isSecure => secureCalls.isNotEmpty && secureCalls.last;

  @override
  Future<void> setSecure(bool secure) async => secureCalls.add(secure);

  @override
  Future<void> copySensitive(String text) async => copied.add(text);
}
