/// Phiên bản app và hệ điều hành, ghi ở đầu tệp nhật ký lỗi khi xuất (đặc tả error-log-export). Không có định danh
/// máy hay người dùng.
library;

import 'package:flutter/services.dart' show PlatformException, appFlavor;

import '../../platform/messages.g.dart';

class AppInfo {
  const AppInfo({
    required this.versionName,
    required this.versionCode,
    required this.flavor,
    required this.osRelease,
    required this.sdkInt,
  });

  final String versionName;
  final int versionCode;

  /// Bản `prod` hay `dev` (`--flavor` khi build); rỗng khi không rõ.
  final String flavor;

  /// Phiên bản Android người dùng thấy, vd. "15".
  final String osRelease;
  final int sdkInt;
}

abstract interface class AppInfoService {
  /// Null khi nền tảng không trả lời (không chặn việc xuất).
  Future<AppInfo?> read();
}

class PigeonAppInfoService implements AppInfoService {
  PigeonAppInfoService({AppInfoHostApi? api}) : _api = api ?? AppInfoHostApi();

  final AppInfoHostApi _api;

  @override
  Future<AppInfo?> read() async {
    try {
      final i = await _api.appInfo();
      return AppInfo(
        versionName: i.versionName,
        versionCode: i.versionCode,
        flavor: appFlavor ?? '',
        osRelease: i.osRelease,
        sdkInt: i.sdkInt,
      );
    } on PlatformException {
      return null;
    }
  }
}

/// Bản giả: trả [info] do test đặt.
class FakeAppInfoService implements AppInfoService {
  FakeAppInfoService([this.info]);

  AppInfo? info;

  @override
  Future<AppInfo?> read() async => info;
}
