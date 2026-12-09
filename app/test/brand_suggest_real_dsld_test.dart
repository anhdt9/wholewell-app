// Gợi ý tên hãng với thư viện DSLD thật (đặc tả brand-suggest): kết quả đúng và thời gian tìm.
import 'dart:convert';
import 'dart:io';

import 'package:dsld_library/dsld_library.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late SqliteDsldLibraryRepository lib;
  late Directory dir;
  late String path;
  late String sha;

  setUpAll(() async {
    final manifest = jsonDecode(File('assets/dsld_library_manifest.json').readAsStringSync()) as Map<String, Object?>;
    dir = Directory.systemTemp.createTempSync('ww_dsld_brand_');
    path = '${dir.path}/dsld.db';
    sha = manifest['dbSha256']! as String;
    final out = File(path).openWrite();
    await File('assets/dsld_library.db.gz').openRead().transform(gzip.decoder).pipe(out);
    lib = await SqliteDsldLibraryRepository.openVerifiedPath(path: path, expectedSha256: sha);
  });

  tearDownAll(() {
    lib.close();
    dir.deleteSync(recursive: true);
  });

  Future<List<String>> brands(String q) async => [for (final m in await lib.searchBrands(q)) m.brand];

  test('ví dụ của chủ dự án: "SPORTS" ra Sports Research và SportsResearch; gõ thêm thì thu hẹp', () async {
    expect(await brands('SPORTS'), containsAll(['Sports Research', 'SportsResearch']));
    // Khớp đầu tên trước, rồi khớp đầu một từ ("SR Sports Research").
    expect(await brands('spórts res'), ['Sports Research', 'SR Sports Research']);
    expect(await brands('now'), containsAll(['NOW', 'NOW Foods']));
    expect(await brands('now'), isNot(contains('Now')), reason: '"NOW" và "Now" chỉ khác chữ hoa: giữ một');
    // "Nature's Truth" và "Nature’s Truth" chỉ khác dấu nháy: giữ một tên.
    expect(await brands('nature’s tru'), ["Nature's Truth"]);
    for (final q in ['sports', 'research', 'vitamin', 'na', 'garden of life']) {
      expect((await lib.searchBrands(q)).length, lessThanOrEqualTo(6), reason: q);
    }
  });

  test('thời gian: lần đầu đọc danh sách hãng, sau đó mỗi lần gõ dưới 100 ms', () async {
    // Kho mới: lần tìm đầu gồm cả đọc danh sách hãng.
    final fresh = await SqliteDsldLibraryRepository.openVerifiedPath(
      path: path,
      expectedSha256: sha,
      alreadyVerified: true,
    );
    addTearDown(fresh.close);
    final first = Stopwatch()..start();
    await fresh.searchBrands('so');
    first.stop();
    final queries = ['sp', 'spo', 'spor', 'sport', 'sports', 'sports r', 'research', 'vi', 'vitamin', 'garden of'];
    final each = Stopwatch()..start();
    for (final q in queries) {
      await fresh.searchBrands(q);
    }
    each.stop();
    final perQuery = each.elapsedMicroseconds / queries.length / 1000;
    // In ra để ghi vào trạng thái; máy CI chậm hơn máy thật nên chỉ chặn ở mức rộng.
    // ignore: avoid_print
    print('searchBrands: lần đầu ${first.elapsedMilliseconds} ms, mỗi lần gõ ${perQuery.toStringAsFixed(2)} ms');
    expect(perQuery, lessThan(100));
  });
}
