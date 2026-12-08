/// Lưu và chọn tệp sao lưu qua bộ chọn của hệ thống (refactor-plan 3.2): Android SAF qua `platform_bridge`, không
/// cần quyền bộ nhớ; bản giả cho test.
library;

import 'dart:io' show Directory, File, FileMode, FileSystemException;
import 'dart:typed_data' show BytesBuilder;

import 'package:app_core/app_core.dart' show ErrorReporter;
import 'package:flutter/services.dart';
import 'package:journal_db/journal_db.dart' show BackupCodec;
import 'package:path_provider/path_provider.dart';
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

  /// Như [saveFile] cho nội dung lớn (vd. xuất dữ liệu đọc được): ghi dần [content] ra tệp tạm của app rồi chép sang
  /// nơi người dùng chọn, không giữ cả nội dung trong bộ nhớ. Tệp tạm bị xóa cả khi hủy hay lỗi.
  Future<String?> saveStream({
    required String suggestedName,
    required String mimeType,
    required Stream<List<int>> content,
  });

  /// Mở bộ chọn tệp để đọc bản sao lưu. Trả về `null` nếu người dùng hủy.
  Future<PickedBackupFile?> pickFile();

  /// Xóa tệp tạm của [saveStream] còn sót khi Android đóng app lúc bộ chọn đang mở (khối dọn của [saveStream] không
  /// chạy). Gọi lúc mở app và khi xóa toàn bộ dữ liệu (rà soát chất lượng 08/12/2026, mục 3). Không báo lỗi.
  Future<void> purgeTempFiles();
}

/// Cài đặt SAF trên Android qua plugin `platform_bridge`.
class PlatformBridgeBackupFileService implements BackupFileService {
  const PlatformBridgeBackupFileService({Future<Directory> Function() tempDir = getTemporaryDirectory})
    : _tempDir = tempDir;

  /// Thư mục tạm riêng của app (Android: cache, không vào sao lưu tự động).
  final Future<Directory> Function() _tempDir;

  /// Cỡ khối mỗi lần ghi tệp tạm.
  static const writeBlockBytes = 256 * 1024;

  /// Tên tệp tạm của [saveStream] (nội dung nhật ký đọc được, không mã hóa).
  static const exportTempName = 'wholewell-export.tmp';

  Future<File> _exportTemp() async => File('${(await _tempDir()).path}/$exportTempName');

  @override
  Future<String?> saveFile({required String suggestedName, required String mimeType, required Uint8List bytes}) =>
      FileAccessApi().saveFile(suggestedName, mimeType, bytes);

  @override
  Future<String?> saveStream({
    required String suggestedName,
    required String mimeType,
    required Stream<List<int>> content,
  }) async {
    final tmp = await _exportTemp();
    try {
      final out = await tmp.open(mode: FileMode.write);
      try {
        // Gom mảnh nhỏ thành khối lớn: mỗi lần ghi là một lượt bất đồng bộ (thử tải 2 năm: 38.708 mảnh 1 KiB mất
        // khoảng 60 s trên máy ảo yếu).
        final buf = BytesBuilder(copy: false);
        await for (final c in content) {
          buf.add(c);
          if (buf.length >= writeBlockBytes) await out.writeFrom(buf.takeBytes());
        }
        if (buf.isNotEmpty) await out.writeFrom(buf.takeBytes());
      } finally {
        await out.close();
      }
      return await FileAccessApi().saveFileFromPath(suggestedName, mimeType, tmp.path);
    } finally {
      try {
        if (tmp.existsSync()) tmp.deleteSync();
      } on FileSystemException {
        // Thư mục tạm; lần xuất sau ghi đè cùng tên.
      }
    }
  }

  @override
  Future<PickedBackupFile?> pickFile() async {
    // Cùng giới hạn với lúc tạo bản sao lưu (đặc tả audit-logic-2026-12, mục 4).
    final res = await FileAccessApi().pickFile(BackupCodec.maxBackupFileBytes);
    if (res == null) return null;
    return PickedBackupFile(name: res.name, bytes: res.bytes);
  }

  @override
  Future<void> purgeTempFiles() async {
    try {
      final tmp = await _exportTemp();
      if (tmp.existsSync()) await tmp.delete();
    } on Object catch (e, st) {
      ErrorReporter.report(e, st, source: 'backup_file_service');
    }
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

  /// Số lần gọi [purgeTempFiles].
  int purgeCalls = 0;

  /// Cỡ từng phần của lần [saveStream] gần nhất (kiểm bên gọi không cắt nội dung thành mảnh nhỏ).
  final List<int> lastStreamEventSizes = [];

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
  Future<String?> saveStream({
    required String suggestedName,
    required String mimeType,
    required Stream<List<int>> content,
  }) async {
    final b = BytesBuilder(copy: false);
    lastStreamEventSizes.clear();
    await content.forEach((c) {
      lastStreamEventSizes.add(c.length);
      b.add(c);
    });
    return saveFile(suggestedName: suggestedName, mimeType: mimeType, bytes: b.takeBytes());
  }

  @override
  Future<PickedBackupFile?> pickFile() async {
    if (pickError != null) Error.throwWithStackTrace(pickError!, StackTrace.current);
    return nextPickFile;
  }

  @override
  Future<void> purgeTempFiles() async => purgeCalls++;
}
