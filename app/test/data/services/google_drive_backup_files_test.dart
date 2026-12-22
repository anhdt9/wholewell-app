// Tải bản sao lưu lên Google Drive (kiểm toán S24 22/12/2026, mục 7): Drive đã nhận tệp thì là đã tải lên, kể cả khi
// bước dọn bản cũ mất mạng; mất kết nối trước khi biết kết quả tạo tệp thì tìm tệp theo tên trước khi báo lỗi. Lớp Drive
// thật (`GoogleDriveBackupFiles`, `googleapis`), HTTP giả, không cần tài khoản.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wholewell/data/services/drive/google_auth.dart';
import 'package:wholewell/data/services/drive/google_drive.dart';

/// Drive giả trong bộ nhớ (`appDataFolder`). [failList]: lấy danh sách mất mạng. [loseCreateResponse]: tạo tệp xong
/// thì mất câu trả lời. [rejectCreate]: Drive từ chối tạo tệp (hết dung lượng).
class _FakeDrive {
  final files = <String, Map<String, Object?>>{};
  final calls = <String>[];
  bool failList = false;
  bool loseCreateResponse = false;
  bool rejectCreate = false;
  int _next = 0;

  void addOld(String id, int day) => files[id] = {
    'id': id,
    'name': 'old-$id.wwbackup',
    'modifiedTime': DateTime.utc(2026, 12, day).toIso8601String(),
    'size': '10',
  };

  static http.Response _json(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});

  Future<http.Response> handle(http.Request r) async {
    final path = r.url.path;
    if (r.method == 'POST' && path.endsWith('/upload/drive/v3/files')) {
      calls.add('create');
      if (rejectCreate) {
        return _json({
          'error': {'code': 403, 'message': 'The user has exceeded their Drive storage quota'},
        }, 403);
      }
      final name = RegExp('"name":"([^"]+)"').firstMatch(r.body)!.group(1);
      final id = 'copy${++_next}';
      files[id] = {
        'id': id,
        'name': name,
        'modifiedTime': DateTime.utc(2026, 12, 22, 10, _next).toIso8601String(),
        'size': '3',
      };
      if (loseCreateResponse) throw http.ClientException('Connection closed before full header was received', r.url);
      return _json(files[id]!);
    }
    if (r.method == 'GET' && path.endsWith('/drive/v3/files')) {
      final q = r.url.queryParameters['q'];
      calls.add(q == null ? 'list' : 'list $q');
      if (failList) throw http.ClientException('Failed host lookup', r.url);
      final want = q == null ? null : RegExp("name = '(.*)'").firstMatch(q)!.group(1);
      final list = [
        for (final f in files.values)
          if (want == null || f['name'] == want) f,
      ]..sort((a, b) => (b['modifiedTime']! as String).compareTo(a['modifiedTime']! as String));
      return _json({'files': list});
    }
    if (r.method == 'DELETE') {
      final id = path.split('/').last;
      calls.add('delete $id');
      files.remove(id);
      return http.Response('', 204);
    }
    return http.Response('not found', 404);
  }
}

void main() {
  final bytes = Uint8List.fromList([1, 2, 3]);
  final auth = FakeGoogleAuth(
    initialUser: const GoogleAuthAccount(id: 'u1', email: 'test@example.com'),
  );
  final files = GoogleDriveBackupFiles(auth: auth);

  _FakeDrive withThreeOld() => _FakeDrive()
    ..addOld('old1', 1)
    ..addOld('old2', 2)
    ..addOld('old3', 3);

  Future<T> onDrive<T>(_FakeDrive fake, Future<T> Function() body) =>
      http.runWithClient(body, () => MockClient(fake.handle));

  test('bình thường: trả tệp vừa tạo, chỉ giữ 3 bản gần nhất', () async {
    final fake = withThreeOld();
    final info = await onDrive(fake, () => files.upload(bytes));
    expect(info.id, 'copy1');
    expect(fake.calls, ['create', 'list', 'delete old1']);
    expect(fake.files.keys, unorderedEquals(['old2', 'old3', 'copy1']));
  });

  test('tạo tệp xong, lấy danh sách để dọn bị mất mạng: vẫn là đã tải lên, bản cũ để lần sau dọn', () async {
    final fake = withThreeOld()..failList = true;
    final info = await onDrive(fake, () => files.upload(bytes));
    expect(info.id, 'copy1');
    expect(fake.files.keys, unorderedEquals(['old1', 'old2', 'old3', 'copy1']));

    // Lần tải lên sau (mạng đã có): dọn cả bản thừa còn lại.
    fake.failList = false;
    final next = await onDrive(fake, () => files.upload(bytes));
    expect(next.id, 'copy2');
    expect(fake.files.keys, unorderedEquals(['old3', 'copy1', 'copy2']));
  });

  test('Drive đã nhận tệp nhưng mất câu trả lời: tìm theo tên thấy thì là đã tải lên, không tạo thêm bản', () async {
    final fake = withThreeOld()..loseCreateResponse = true;
    final info = await onDrive(fake, () => files.upload(bytes));
    expect(info.id, 'copy1');
    expect(fake.calls.where((c) => c == 'create'), hasLength(1));
    expect(fake.calls[1], startsWith("list name = 'wholewell-"));
    expect(fake.files.keys, unorderedEquals(['old2', 'old3', 'copy1']));
  });

  test('mất câu trả lời và chưa hỏi lại được Drive: báo lỗi ban đầu', () async {
    final fake = withThreeOld()
      ..loseCreateResponse = true
      ..failList = true;
    await expectLater(onDrive(fake, () => files.upload(bytes)), throwsA(isA<http.ClientException>()));
  });

  test('Drive từ chối tạo tệp (câu trả lời rõ ràng): báo lỗi, không tìm theo tên, không dọn', () async {
    final fake = withThreeOld()..rejectCreate = true;
    await expectLater(onDrive(fake, () => files.upload(bytes)), throwsA(isA<drive.DetailedApiRequestError>()));
    expect(fake.calls, ['create']);
    expect(fake.files.keys, unorderedEquals(['old1', 'old2', 'old3']));
  });
}
