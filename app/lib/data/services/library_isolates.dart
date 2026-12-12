/// Thư viện món và thư viện DSLD chạy ở isolate nền (ADR 0008, PR 5a-4).
///
/// Giải nén tệp (qua `FoodLibraryAssetStore`/`DsldLibraryAssetStore`, cần asset của Flutter) chạy trên isolate giao
/// diện như trước, phần nặng đã ở `Isolate.run`; kho tệp kiểm SHA-256 một lần rồi ghi dấu (rà soát 03/12, H1). Mở
/// SQLite và mọi truy vấn FTS chạy ở isolate nền, nên
/// tìm trên 94 nghìn dòng không chặn khung hình. Tính dòng chất của món (`computeLines`) là phép tính nhỏ, chạy tại
/// chỗ.
library;

import 'dart:async';

import 'package:dsld_library/dsld_library.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';

import 'background_host.dart';

// Closure gửi sang isolate nền tạo ở hàm top-level, chỉ giữ tham số của lời gọi.

FutureOr<FoodLibraryRepository> Function() _openFood(String path, String sha, bool verified) =>
    () => SqliteFoodLibraryRepository.openVerifiedPath(path: path, expectedSha256: sha, alreadyVerified: verified);

FoodLibraryMeta _foodMeta(FoodLibraryRepository r) => r.meta;

BackgroundCall<FoodLibraryRepository, List<FoodSummary>> _foodSearch(String query, int limit) =>
    (r) => r.search(query, limit: limit);

BackgroundCall<FoodLibraryRepository, FoodDetail?> _foodById(String foodRef) =>
    (r) => r.getById(foodRef);

BackgroundCall<FoodLibraryRepository, List<RecipeIngredient>> _foodRecipeIngredients(String foodRef) =>
    (r) => r.recipeIngredients(foodRef);

Future<void> _closeFood(FoodLibraryRepository r) => r.close();

FutureOr<DsldLibraryRepository> Function() _openDsld(String path, String sha, bool verified) =>
    () => SqliteDsldLibraryRepository.openVerifiedPath(path: path, expectedSha256: sha, alreadyVerified: verified);

DsldLibraryMeta _dsldMeta(DsldLibraryRepository r) => r.meta;

BackgroundCall<DsldLibraryRepository, List<DsldProductDetail>> _dsldBarcode(String barcode) =>
    (r) => r.findByBarcode(barcode);

BackgroundCall<DsldLibraryRepository, List<DsldProductSummary>> _dsldSearch(String query, int limit) =>
    (r) => r.searchByName(query, limit: limit);

BackgroundCall<DsldLibraryRepository, List<DsldBrandMatch>> _dsldBrands(String query, int limit) =>
    (r) => r.searchBrands(query, limit: limit);

Future<void> _dsldPreloadBrands(DsldLibraryRepository r) => r.preloadBrands();

BackgroundCall<DsldLibraryRepository, DsldProductDetail?> _dsldDetail(int id) =>
    (r) => r.getDetail(id);

void _closeDsld(DsldLibraryRepository r) => r.close();

class IsolateFoodLibraryRepository implements FoodLibraryRepository {
  IsolateFoodLibraryRepository._(this._host, this.meta);

  final BackgroundHost<FoodLibraryRepository> _host;

  @override
  final FoodLibraryMeta meta;

  /// Chuẩn bị tệp qua [store] (kho tệp kiểm SHA-256 một lần và ghi dấu, rà soát 03/12 H1) rồi mở chỉ đọc ở isolate
  /// nền. Sai SHA-256 thì ném `FoodLibraryIntegrityException` như bản chạy tại chỗ.
  static Future<IsolateFoodLibraryRepository> open({
    required FoodLibraryAssetStore store,
    required String libraryVersion,
    required String expectedSha256,
  }) async {
    final path = await store.prepareDatabaseFile(libraryVersion: libraryVersion, expectedSha256: expectedSha256);
    return openVerifiedPath(path: path, expectedSha256: expectedSha256, alreadyVerified: true);
  }

  static Future<IsolateFoodLibraryRepository> openVerifiedPath({
    required String path,
    required String expectedSha256,
    bool alreadyVerified = false,
  }) async {
    final host = await BackgroundHost.spawn(
      _openFood(path, expectedSha256, alreadyVerified),
      debugName: 'food_library',
    );
    return IsolateFoodLibraryRepository._(host, await host.run(_foodMeta));
  }

  @override
  Future<List<FoodSummary>> search(String query, {int limit = 30}) =>
      _host.runLatest(#search, _foodSearch(query, limit), superseded: const []);

  @override
  Future<FoodDetail?> getById(String foodRef) => _host.run(_foodById(foodRef));

  @override
  Future<List<RecipeIngredient>> recipeIngredients(String foodRef) => _host.run(_foodRecipeIngredients(foodRef));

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
    return openVerifiedPath(path: path, expectedSha256: expectedSha256, alreadyVerified: true);
  }

  static Future<IsolateDsldLibraryRepository> openVerifiedPath({
    required String path,
    required String expectedSha256,
    bool alreadyVerified = false,
  }) async {
    final host = await BackgroundHost.spawn(
      _openDsld(path, expectedSha256, alreadyVerified),
      debugName: 'dsld_library',
    );
    final repo = IsolateDsldLibraryRepository._(host, await host.run(_dsldMeta));
    // Đọc sẵn danh sách hãng trên isolate nền (khoảng nửa giây một lần) để gợi ý tên hãng hiện ngay ở lần gõ đầu.
    unawaited(repo.preloadBrands().catchError((Object _) {}));
    return repo;
  }

  @override
  Future<List<DsldProductDetail>> findByBarcode(String barcode) => _host.run(_dsldBarcode(barcode));

  @override
  Future<List<DsldProductSummary>> searchByName(String query, {int limit = 30}) =>
      _host.runLatest(#search, _dsldSearch(query, limit), superseded: const []);

  @override
  Future<void> preloadBrands() => _host.run(_dsldPreloadBrands);

  /// Gõ nhanh thì lời gọi đang chờ bị thay bằng lời gọi mới (như [searchByName]).
  @override
  Future<List<DsldBrandMatch>> searchBrands(String query, {int limit = 6}) =>
      _host.runLatest(#brands, _dsldBrands(query, limit), superseded: const []);

  @override
  Future<DsldProductDetail?> getDetail(int dsldId) => _host.run(_dsldDetail(dsldId));

  @override
  void close() => unawaited(_host.close(_closeDsld));
}
