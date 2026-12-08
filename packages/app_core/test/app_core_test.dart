import 'dart:async';
import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Result', () {
    test('switch trên Ok và Err', () {
      String show(Result<int> r) => switch (r) {
        Ok(:final value) => 'ok $value',
        Err(:final error) => 'lỗi $error',
      };
      expect(show(const Result.ok(3)), 'ok 3');
      expect(show(const Result.error(ValidationException('âm'))), 'lỗi ValidationException: âm');
    });
  });

  group('Command', () {
    test('running trong lúc chạy, giữ kết quả, báo người nghe', () async {
      final gate = Completer<Result<int>>();
      final cmd = Command0<int>(() => gate.future);
      var notified = 0;
      cmd.addListener(() => notified++);

      final run = cmd.execute();
      expect(cmd.running, isTrue);
      expect(cmd.result, isNull);
      gate.complete(const Result.ok(7));
      await run;

      expect(cmd.running, isFalse);
      expect(cmd.completed, isTrue);
      expect((cmd.result! as Ok<int>).value, 7);
      expect(notified, 2);
    });

    test('bấm hai lần khi đang chạy thì chỉ chạy một lần', () async {
      var calls = 0;
      final gate = Completer<Result<void>>();
      final cmd = Command0<void>(() {
        calls++;
        return gate.future;
      });
      final a = cmd.execute();
      final b = cmd.execute();
      gate.complete(const Result.ok(null));
      await Future.wait([a, b]);
      expect(calls, 1);
    });

    test('thao tác ném Exception thì thành Err, clearResult xóa kết quả', () async {
      final cmd = Command1<int, int>((x) async => throw const StorageException('đầy', full: true));
      await cmd.execute(1);
      expect(cmd.error, isTrue);
      final err = (cmd.result! as Err<int>).error;
      expect(err, isA<StorageException>().having((e) => e.full, 'full', isTrue));
      cmd.clearResult();
      expect(cmd.result, isNull);
    });

    test('Command1 truyền đối số', () async {
      final cmd = Command1<int, int>((x) async => Result.ok(x * 2));
      await cmd.execute(21);
      expect((cmd.result! as Ok<int>).value, 42);
    });

    test('dispose khi đang chạy: xong việc không báo người nghe, không lỗi', () async {
      final gate = Completer<Result<int>>();
      final cmd = Command0<int>(() => gate.future);
      final run = cmd.execute();
      cmd.dispose();
      gate.complete(const Result.ok(1));
      await run;
      expect(cmd.running, isFalse);
    });
  });

  test('ErrorReporter: chưa gắn thì không làm gì; nơi ghi hỏng không ném lỗi ra ngoài', () {
    addTearDown(() => ErrorReporter.install(null));
    ErrorReporter.report(StateError('x'), null, source: 'a');
    final got = <String>[];
    ErrorReporter.install((e, st, source) => got.add('$source:${e.runtimeType}'));
    ErrorReporter.report(StateError('x'), StackTrace.current, source: 'b');
    expect(got, ['b:StateError']);
    ErrorReporter.install((e, st, source) => throw StateError('sink'));
    ErrorReporter.report(StateError('x'), null, source: 'c');
  });

  test('lib/ chỉ import flutter/foundation và tệp trong package (khung, không riêng WholeWell)', () {
    final directive = RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''', multiLine: true);
    final bad = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      for (final m in directive.allMatches(f.readAsStringSync())) {
        final uri = m[1]!;
        final ok = !uri.contains(':') || uri == 'package:flutter/foundation.dart';
        if (!ok) bad.add('${f.path}: $uri');
      }
    }
    expect(bad, isEmpty);
  });
}
