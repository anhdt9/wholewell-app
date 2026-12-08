/// Chép thư viện SQLite chỉ đọc đi kèm app (asset) ra thư mục cục bộ để mở (thư viện món, thư viện DSLD).
///
/// Asset `.gz` được giải nén theo luồng trong isolate nền, ghi thẳng ra tệp: không giữ cả tệp đã giải nén
/// trong RAM và không chặn giao diện.
///
/// SHA-256 kiểm một lần sau khi giải nén (isolate nền), rồi ghi tệp đánh dấu `<tệp>.sha256` (hash và kích thước) cạnh
/// CSDL. Lần mở sau chỉ so tệp đánh dấu với hash mong đợi và kích thước tệp, không băm lại khoảng 125 MB mỗi lần mở
/// app (rà soát 03/12, H1). Tệp sai hash thì xóa, giải nén lại một lần; vẫn sai mới báo hỏng.
library;

import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dsld_library/dsld_library.dart';
import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:food_library/food_library.dart';

class BundledDbAssetStore implements FoodLibraryAssetStore, DsldLibraryAssetStore {
  final Directory supportDir;
  final AssetBundle bundle;
  final String assetPath;

  /// Tiền tố tên tệp cục bộ: `<filePrefix><phiên bản>.db`.
  final String filePrefix;

  /// Lỗi riêng của từng thư viện (để repository báo đúng loại).
  final Exception Function(String message) integrityError;

  /// Tính SHA-256 của tệp (hàm top-level của package thư viện, chạy trong isolate nền).
  final Future<String> Function(String path) hashFile;

  BundledDbAssetStore({
    required this.supportDir,
    required this.assetPath,
    required this.filePrefix,
    required this.integrityError,
    required this.hashFile,
    AssetBundle? bundle,
  }) : bundle = bundle ?? rootBundle;

  /// Thư viện món: `assets/food_library.db` (không nén gz: APK đã nén deflate tệp này còn khoảng 3,8 MB).
  BundledDbAssetStore.foodLibrary({required Directory supportDir, AssetBundle? bundle})
    : this(
        supportDir: supportDir,
        bundle: bundle,
        assetPath: 'assets/food_library.db',
        filePrefix: 'food_library_',
        integrityError: (m) => FoodLibraryIntegrityException('Không giải nén được thư viện món: $m'),
        hashFile: computeFileSha256,
      );

  /// Thư viện nhãn NIH DSLD: `assets/dsld_library.db.gz`.
  BundledDbAssetStore.dsldLibrary({required Directory supportDir, AssetBundle? bundle})
    : this(
        supportDir: supportDir,
        bundle: bundle,
        assetPath: 'assets/dsld_library.db.gz',
        filePrefix: 'dsld_library_',
        integrityError: (m) => DsldLibraryIntegrityException('Không giải nén được thư viện nhãn: $m'),
        hashFile: computeDsldFileSha256,
      );

  @override
  Future<String> prepareDatabaseFile({required String libraryVersion, required String expectedSha256}) async {
    try {
      await supportDir.create(recursive: true);
      final targetName = '$filePrefix$libraryVersion.db';
      final targetFile = File('${supportDir.path}/$targetName');
      final marker = File('${targetFile.path}.sha256');

      // Xóa các bản phiên bản cũ (cả tệp đánh dấu) nếu còn sót.
      await for (final entity in supportDir.list()) {
        if (entity is File) {
          final base = entity.uri.pathSegments.isEmpty ? '' : entity.uri.pathSegments.last;
          final stale = base.startsWith(filePrefix) && (base.endsWith('.db') || base.endsWith('.db.sha256'));
          if (stale && base != targetName && base != '$targetName.sha256') {
            await entity.delete();
          }
        }
      }

      final expected = expectedSha256.toLowerCase();
      if (await targetFile.exists() && await targetFile.length() > 0) {
        // Đã kiểm ở lần trước: tệp đánh dấu khớp hash và kích thước thì mở ngay, không băm lại.
        if (await _markerMatches(marker, expected, await targetFile.length())) return targetFile.path;
        if (await _verify(targetFile, expected)) {
          await _writeMarker(marker, expected, await targetFile.length());
          return targetFile.path;
        }
        // Sai hash (tệp hỏng): xóa, giải nén lại một lần.
        await targetFile.delete();
      }
      if (await marker.exists()) await marker.delete();

      await _extract(targetFile);
      if (!await _verify(targetFile, expected)) {
        await targetFile.delete();
        throw integrityError('sai SHA-256 sau khi giải nén');
      }
      await _writeMarker(marker, expected, await targetFile.length());
      return targetFile.path;
    } on FoodLibraryIntegrityException {
      rethrow;
    } on DsldLibraryIntegrityException {
      rethrow;
    } on Object catch (e) {
      throw integrityError('$e');
    }
  }

  Future<bool> _verify(File file, String expected) async {
    final hash = hashFile;
    final path = file.path;
    final actual = await Isolate.run(() => hash(path));
    return actual.toLowerCase() == expected;
  }

  static Future<bool> _markerMatches(File marker, String expected, int length) async {
    if (!await marker.exists()) return false;
    return (await marker.readAsString()).trim() == '$expected $length';
  }

  static Future<void> _writeMarker(File marker, String expected, int length) =>
      marker.writeAsString('$expected $length', flush: true);

  Future<void> _extract(File targetFile) async {
    final tmpPath = '${targetFile.path}.tmp';
    final gz = assetPath.endsWith('.gz');
    // Chuyển byte sang isolate bằng TransferableTypedData (không chép lần nữa khi nhận), rồi bỏ tham chiếu tới asset ở
    // luồng chính để GC thu hồi sớm: đỉnh RAM lần chạy đầu không giữ hai bản suốt lúc giải nén (rà soát Flutter
    // 08/12/2026, mục 3).
    var data = await bundle.load(assetPath);
    final transferable = TransferableTypedData.fromList([Uint8List.sublistView(data)]);
    data = ByteData(0);
    await Isolate.run(() {
      final bytes = transferable.materialize().asUint8List();
      if (gz) {
        gunzipToFile(bytes, tmpPath);
      } else {
        File(tmpPath).writeAsBytesSync(bytes, flush: true);
      }
    });
    if (await targetFile.exists()) await targetFile.delete();
    await File(tmpPath).rename(targetFile.path);
  }
}

/// Giải nén gzip [compressed] theo từng khối 1 MB, ghi thẳng ra [path].
void gunzipToFile(Uint8List compressed, String path) {
  final file = File(path).openSync(mode: FileMode.write);
  try {
    final decoder = gzip.decoder.startChunkedConversion(_FileSink(file));
    const chunk = 1 << 20;
    for (var i = 0; i < compressed.length; i += chunk) {
      decoder.add(Uint8List.sublistView(compressed, i, math.min(i + chunk, compressed.length)));
    }
    decoder.close();
    file.flushSync();
  } finally {
    file.closeSync();
  }
}

class _FileSink implements Sink<List<int>> {
  final RandomAccessFile file;
  _FileSink(this.file);

  @override
  void add(List<int> data) => file.writeFromSync(data);

  @override
  void close() {}
}
