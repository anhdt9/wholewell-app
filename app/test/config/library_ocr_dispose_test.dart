// Hủy AppBootstrap đóng thư viện món, DSLD và OCR.
// (Tách từ `audit_flutter_best_practices_2026_12_08_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:async';

import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:wholewell/data/services/dsld_library_service.dart';
import 'package:wholewell/data/services/food_library_service.dart';

import '../helpers/pump_app.dart';

class _CountingFoodLibrary extends FakeFoodLibraryRepository {
  _CountingFoodLibrary() : super(const []);

  int closes = 0;

  @override
  Future<void> close() async {
    closes++;
  }
}

class _CountingDsldLibrary extends FakeDsldLibraryRepository {
  int closes = 0;

  @override
  void close() => closes++;
}

class _CountingOcr extends FakeOcrService {
  int disposes = 0;

  @override
  Future<void> dispose() async {
    disposes++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('mục 3.1: giải phóng thư viện và OCR', () {
    test('hủy AppBootstrap đóng thư viện món, thư viện DSLD và OCR', () {
      final food = _CountingFoodLibrary();
      final dsld = _CountingDsldLibrary();
      final ocr = _CountingOcr();
      testApp(foodLibrary: food, dsldLibrary: dsld, ocr: ocr).dispose();
      expect((food.closes, dsld.closes, ocr.disposes), (1, 1, 1));
    });

    test('thư viện mở xong sau khi đã hủy: đóng luôn, không báo người nghe', () async {
      final food = FoodLibraryService();
      var notified = 0;
      food
        ..addListener(() => notified++)
        ..dispose();
      final lib = _CountingFoodLibrary();
      food.attach(lib);
      expect((lib.closes, notified), (1, 0));

      final dsld = DsldLibraryService();
      final opening = Completer<DsldLibraryRepository>();
      final done = dsld.ensureOpen(() => opening.future);
      dsld.dispose();
      final dl = _CountingDsldLibrary();
      opening.complete(dl);
      await done;
      expect((dl.closes, dsld.library), (1, null));
    });
  });
}
