import 'dart:io';
import 'dart:math';

import 'package:dsld_library/dsld_library.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:wholewell/platform/bundled_db_asset_store.dart';

class _MemoryBundle extends CachingAssetBundle {
  final Map<String, Uint8List> assets;
  int loads = 0;
  _MemoryBundle(this.assets);

  @override
  Future<ByteData> load(String key) async {
    loads++;
    final a = assets[key];
    if (a == null) throw StateError('Không có asset $key');
    return ByteData.sublistView(a);
  }
}

void main() {
  late Directory dir;
  // 3 MB dữ liệu giả, đủ nhiều khối 1 MB.
  final raw = Uint8List.fromList(List.generate(3 * 1024 * 1024 + 17, (i) => Random(i ~/ 4096).nextInt(256)));

  setUp(() => dir = Directory.systemTemp.createTempSync('bundled_db_'));
  tearDown(() => dir.deleteSync(recursive: true));

  /// SHA-256 của [raw] (ghi ra tệp tạm rồi tính như kho tệp).
  Future<String> rawSha() async {
    final f = File('${dir.path}/raw.bin')..writeAsBytesSync(raw);
    final sha = await computeFileSha256(f.path);
    f.deleteSync();
    return sha;
  }

  test('asset .gz được giải nén theo luồng ra đúng nội dung, ghi dấu đã kiểm, xóa bản phiên bản cũ', () async {
    File('${dir.path}/dsld_library_old.db').writeAsStringSync('cũ');
    File('${dir.path}/dsld_library_old.db.sha256').writeAsStringSync('cũ');
    final sha = await rawSha();
    final bundle = _MemoryBundle({'assets/dsld_library.db.gz': Uint8List.fromList(gzip.encode(raw))});
    final store = BundledDbAssetStore.dsldLibrary(supportDir: dir, bundle: bundle);

    final path = await store.prepareDatabaseFile(libraryVersion: 'v2', expectedSha256: sha);

    expect(path, endsWith('dsld_library_v2.db'));
    expect(File(path).readAsBytesSync(), raw);
    expect(File('$path.sha256').readAsStringSync(), '$sha ${raw.length}');
    expect(File('${dir.path}/dsld_library_old.db').existsSync(), isFalse);
    expect(File('${dir.path}/dsld_library_old.db.sha256').existsSync(), isFalse);
    expect(File('$path.tmp').existsSync(), isFalse);
  });

  test('rà soát 03/12 H1: tệp đã ghi dấu thì không đọc asset, không băm lại', () async {
    final sha = await rawSha();
    final bundle = _MemoryBundle({'assets/food_library.db': raw});
    final store = BundledDbAssetStore.foodLibrary(supportDir: dir, bundle: bundle);

    final path = await store.prepareDatabaseFile(libraryVersion: 'v1', expectedSha256: sha);
    expect(File(path).readAsBytesSync(), raw);

    // Đổi một byte, giữ kích thước: còn dấu thì không băm lại nên không phát hiện (bằng chứng là không băm).
    final changed = Uint8List.fromList(raw)..[0] ^= 0xff;
    File(path).writeAsBytesSync(changed);
    await store.prepareDatabaseFile(libraryVersion: 'v1', expectedSha256: sha);
    expect(bundle.loads, 1);
    expect(File(path).readAsBytesSync(), changed);
  });

  test('rà soát 03/12 H1: tệp chưa có dấu mà sai hash thì giải nén lại một lần', () async {
    final sha = await rawSha();
    final bundle = _MemoryBundle({'assets/food_library.db': raw});
    final store = BundledDbAssetStore.foodLibrary(supportDir: dir, bundle: bundle);
    final path = '${dir.path}/food_library_v1.db';
    File(path).writeAsStringSync('hỏng');

    expect(await store.prepareDatabaseFile(libraryVersion: 'v1', expectedSha256: sha), path);
    expect(bundle.loads, 1);
    expect(File(path).readAsBytesSync(), raw);
    expect(File('$path.sha256').existsSync(), isTrue);

    // Tệp có sẵn đúng hash nhưng chưa có dấu (bản cài cũ): băm một lần, ghi dấu, không đọc asset.
    File('$path.sha256').deleteSync();
    await store.prepareDatabaseFile(libraryVersion: 'v1', expectedSha256: sha);
    expect(bundle.loads, 1);
    expect(File('$path.sha256').readAsStringSync(), '$sha ${raw.length}');
  });

  test('asset sai hash: báo hỏng, không để lại tệp', () async {
    final bundle = _MemoryBundle({'assets/food_library.db': raw});
    final store = BundledDbAssetStore.foodLibrary(supportDir: dir, bundle: bundle);
    await expectLater(
      store.prepareDatabaseFile(libraryVersion: 'v1', expectedSha256: '0' * 64),
      throwsA(isA<FoodLibraryIntegrityException>()),
    );
    expect(File('${dir.path}/food_library_v1.db').existsSync(), isFalse);
    expect(File('${dir.path}/food_library_v1.db.sha256').existsSync(), isFalse);
  });

  test('lỗi khi chuẩn bị tệp báo đúng loại lỗi của từng thư viện', () async {
    final empty = _MemoryBundle({});
    await expectLater(
      BundledDbAssetStore.foodLibrary(
        supportDir: dir,
        bundle: empty,
      ).prepareDatabaseFile(libraryVersion: 'v1', expectedSha256: 'x'),
      throwsA(isA<FoodLibraryIntegrityException>()),
    );
    await expectLater(
      BundledDbAssetStore.dsldLibrary(
        supportDir: dir,
        bundle: empty,
      ).prepareDatabaseFile(libraryVersion: 'v1', expectedSha256: 'x'),
      throwsA(isA<DsldLibraryIntegrityException>()),
    );
  });
}
