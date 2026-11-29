/// Thư viện món và thư viện DSLD chạy ở isolate nền (ADR 0008, PR 5a-4).
///
/// Giải nén tệp (qua `FoodLibraryAssetStore`/`DsldLibraryAssetStore`, cần asset của Flutter) chạy trên isolate giao
/// diện như trước, phần nặng đã ở `Isolate.run`. Kiểm SHA-256, mở SQLite và mọi truy vấn FTS chạy ở isolate nền, nên
/// tìm trên 94 nghìn dòng không chặn khung hình. Tính dòng chất của món (`computeLines`) là phép tính nhỏ, chạy tại
/// chỗ.
library;

import 'dart:async';

import 'package:dsld_library/dsld_library.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';

import 'background_host.dart';

// Closure gửi sang isolate nền tạo ở hàm top-level, chỉ giữ tham số của lời gọi.

FutureOr<FoodLibraryRepository> Function() _openFood(String path, String sha) =>
    () => SqliteFoodLibraryRepository.openVerifiedPath(path: path, expectedSha256: sha);

FoodLibraryMeta _foodMeta(FoodLibraryRepository r) => r.meta;

BackgroundCall<FoodLibraryRepository, List<FoodSummary>> _foodSearch(String query, int limit) =>
    (r) => r.search(query, limit: limit);

BackgroundCall<FoodLibraryRepository, FoodDetail?> _foodById(String foodRef) =>
    (r) => r.getById(foodRef);

Future<void> _closeFood(FoodLibraryRepository r) => r.close();

FutureOr<DsldLibraryRepository> Function() _openDsld(String path, String sha) =>
    () => SqliteDsldLibraryRepository.openVerifiedPath(path: path, expectedSha256: sha);

DsldLibraryMeta _dsldMeta(DsldLibraryRepository r) => r.meta;

BackgroundCall<DsldLibraryRepository, List<DsldProductDetail>> _dsldBarcode(String barcode) =>
    (r) => r.findByBarcode(barcode);

BackgroundCall<DsldLibraryRepository, List<DsldProductSummary>> _dsldSearch(String query, int limit) =>
    (r) => r.searchByName(query, limit: limit);

BackgroundCall<DsldLibraryRepository, DsldProductDetail?> _dsldDetail(int id) =>
    (r) => r.getDetail(id);

void _closeDsld(DsldLibraryRepository r) => r.close();

class IsolateFoodLibraryRepository implements FoodLibraryRepository {
  IsolateFoodLibraryRepository._(this._host, this.meta);

  final BackgroundHost<FoodLibraryRepository> _host;

  @override
  final FoodLibraryMeta meta;

  /// Chuẩn bị tệp qua [store] rồi kiểm SHA-256 và mở chỉ đọc ở isolate nền. Sai SHA-256 thì ném
  /// `FoodLibraryIntegrityException` như bản chạy tại chỗ.
  static Future<IsolateFoodLibraryRepository> open({
    required FoodLibraryAssetStore store,
    required String libraryVersion,
    required String expectedSha256,
  }) async {
    final path = await store.prepareDatabaseFile(libraryVersion: libraryVersion, expectedSha256: expectedSha256);
    return openVerifiedPath(path: path, expectedSha256: expectedSha256);
  }

  static Future<IsolateFoodLibraryRepository> openVerifiedPath({
    required String path,
    required String expectedSha256,
  }) async {
    final host = await BackgroundHost.spawn(_openFood(path, expectedSha256), debugName: 'food_library');
    return IsolateFoodLibraryRepository._(host, await host.run(_foodMeta));
  }

  @override
  Future<List<FoodSummary>> search(String query, {int limit = 30}) => _host.run(_foodSearch(query, limit));

  @override
  Future<FoodDetail?> getById(String foodRef) => _host.run(_foodById(foodRef));

  @override
  List<IntakeLine> computeLines(FoodDetail food, double grams, {required ReferencePack pack}) =>
      computeFoodIntakeLines(food, grams, pack: pack);

  @override
  Future<void> close() => _host.close(_closeFood);
}

class IsolateDsldLibraryRepository implements DsldLibraryRepository {
  IsolateDsldLibraryRepository._(this._host, this.meta);

  final BackgroundHost<DsldLibraryRepository> _host;

  @override
  final DsldLibraryMeta meta;

  static Future<IsolateDsldLibraryRepository> open({
    required DsldLibraryAssetStore store,
    required String libraryVersion,
    required String expectedSha256,
  }) async {
    final path = await store.prepareDatabaseFile(libraryVersion: libraryVersion, expectedSha256: expectedSha256);
    return openVerifiedPath(path: path, expectedSha256: expectedSha256);
  }

  static Future<IsolateDsldLibraryRepository> openVerifiedPath({
    required String path,
    required String expectedSha256,
  }) async {
    final host = await BackgroundHost.spawn(_openDsld(path, expectedSha256), debugName: 'dsld_library');
    return IsolateDsldLibraryRepository._(host, await host.run(_dsldMeta));
  }

  @override
  Future<List<DsldProductDetail>> findByBarcode(String barcode) => _host.run(_dsldBarcode(barcode));

  @override
  Future<List<DsldProductSummary>> searchByName(String query, {int limit = 30}) => _host.run(_dsldSearch(query, limit));

  @override
  Future<DsldProductDetail?> getDetail(int dsldId) => _host.run(_dsldDetail(dsldId));

  @override
  void close() => unawaited(_host.close(_closeDsld));
}
