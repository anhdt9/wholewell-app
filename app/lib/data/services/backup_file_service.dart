/// Lưu và chọn tệp sao lưu qua bộ chọn của hệ thống (refactor-plan 3.2): Android SAF qua `platform_bridge`, không
/// cần quyền bộ nhớ; bản giả cho test.
library;

import 'package:flutter/services.dart';
import 'package:platform_bridge/platform_bridge.dart';

/// Tệp sao lưu được người dùng chọn qua SAF (hoặc bản giả trong test).
class PickedBackupFile {
  final String name;
  final Uint8List bytes;

  const PickedBackupFile({required this.name, required this.bytes});
}

/// Giao diện chọn/lưu tệp qua bộ chọn của hệ thống (Android SAF; không cần quyền bộ nhớ).
abstract interface class BackupFileService {
  /// Mở bộ chọn nơi lưu tệp. Trả về tên tệp đã lưu, hoặc `null` nếu người dùng hủy.
  Future<String?> saveFile({required String suggestedName, required String mimeType, required Uint8List bytes});

  /// Mở bộ chọn tệp để đọc bản sao lưu. Trả về `null` nếu người dùng hủy.
  Future<PickedBackupFile?> pickFile();
}

/// Cài đặt SAF trên Android qua plugin `platform_bridge`.
class PlatformBridgeBackupFileService implements BackupFileService {
  const PlatformBridgeBackupFileService();

  @override
  Future<String?> saveFile({required String suggestedName, required String mimeType, required Uint8List bytes}) =>
      FileAccessApi().saveFile(suggestedName, mimeType, bytes);

  @override
  Future<PickedBackupFile?> pickFile() async {
    final res = await FileAccessApi().pickFile();
    if (res == null) return null;
    return PickedBackupFile(name: res.name, bytes: res.bytes);
  }
}

/// Bản ghi lưu tệp giả trong test giao diện.
class SavedFakeFile {
  final String suggestedName;
  final String mimeType;
  final Uint8List bytes;
  final String returnedName;

  SavedFakeFile({required this.suggestedName, required this.mimeType, required this.bytes, required this.returnedName});
}

/// Bản giả cho test `BackupFileService`.
class FakeBackupFileService implements BackupFileService {
  String? nextSaveName;
  bool cancelSave = false;
  Object? saveError;
  PickedBackupFile? nextPickFile;
  Object? pickError;
  final List<SavedFakeFile> savedFiles = [];

  @override
  Future<String?> saveFile({required String suggestedName, required String mimeType, required Uint8List bytes}) async {
    if (saveError != null) Error.throwWithStackTrace(saveError!, StackTrace.current);
    if (cancelSave) return null;
    final name = nextSaveName ?? suggestedName;
    savedFiles.add(
      SavedFakeFile(
        suggestedName: suggestedName,
        mimeType: mimeType,
        bytes: Uint8List.fromList(bytes),
        returnedName: name,
      ),
    );
    return name;
  }

  @override
  Future<PickedBackupFile?> pickFile() async {
    if (pickError != null) Error.throwWithStackTrace(pickError!, StackTrace.current);
    return nextPickFile;
  }
}
