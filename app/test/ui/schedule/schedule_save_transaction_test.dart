// Lưu lịch kèm đổi thời gian biểu là một giao dịch.
// (Tách từ `audit_flutter_best_practices_2026_12_09_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/data/repositories/schedule_repository.dart';
import 'package:wholewell/data/services/journal_db_service.dart';
import 'package:wholewell/ui/schedule/view_models/edit_schedule_view_model.dart';

import '../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

const _today = '2026-12-09';

/// Nhật ký drift thật (giao dịch rollback thật, khóa ngoại bật); đóng khi test xong.
Future<DriftJournalRepository> _drift() async {
  final dir = Directory.systemTemp.createTempSync('ww_audit_0912_');
  addTearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  final r = await DbOpener(
    files: DbFiles(dir),
    keys: FakeSecureKeyStore(),
    executorFactory: sameIsolateExecutor,
    retryDelay: Duration.zero,
  ).createNew(const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 30, caution: false));
  final repo = (r as Opened).repository;
  addTearDown(repo.close);
  return repo;
}

/// Chờ tới khi [done] (cache đọc CSDL xong), tối đa 2 giây.
Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 200 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(done(), isTrue, reason: 'chưa đọc xong');
}

void main() {
  group('9.1: lưu lịch kèm đổi thời gian biểu là một giao dịch', () {
    // Sản phẩm không có trong CSDL: dòng lịch vi phạm khóa ngoại nên lần lưu lỗi ở bước cuối.
    const missing = Product(999, 'Kẽm', CountUnit.tablet, 1);

    Future<(DriftJournalRepository, EditScheduleViewModel, int)> setUp() async {
      final j = await _drift();
      final morning = await j.createScheduleSet('Sáng', today: _today);
      final evening = await j.createScheduleSet('Tối', today: _today);
      await j.setScheduleSetEnabled(morning, true, today: _today);
      final schedules = CachedScheduleRepository(MemoryJournalDbService(j));
      addTearDown(schedules.dispose);
      final vm = EditScheduleViewModel(
        schedules: schedules,
        supplements: FakeSupplementRepository(),
        settings: FakeSettingsRepository(),
        pack: testPack,
        product: missing,
      );
      addTearDown(vm.dispose);
      // CSDL mới đã có thời gian biểu mặc định (đang tắt sau khi bật "Sáng").
      await _until(() => vm.choiceSets.length == 3);
      return (j, vm, evening);
    }

    Future<Map<String, bool>> sets(JournalRepository j) async => {
      for (final s in await j.scheduleSets()) s.name: s.enabled,
    };

    test('chọn thời gian biểu đang tắt, lưu lỗi: thời gian biểu đang chạy vẫn chạy', () async {
      await withClock(Clock.fixed(DateTime(2026, 12, 9, 9)), () async {
        final (j, vm, evening) = await setUp();
        vm.chooseSet(evening);
        await vm.save.execute(1);
        expect(vm.save.result, isA<Err<void>>());
        expect(await sets(j), {'Thời gian biểu của tôi': false, 'Sáng': true, 'Tối': false});
      });
    });

    test('"Thời gian biểu mới", lưu lỗi: không tạo thời gian biểu, cái đang chạy vẫn chạy', () async {
      await withClock(Clock.fixed(DateTime(2026, 12, 9, 9)), () async {
        final (j, vm, _) = await setUp();
        vm.chooseSet(null);
        await vm.save.execute(1);
        expect(vm.save.result, isA<Err<void>>());
        expect(await sets(j), {'Thời gian biểu của tôi': false, 'Sáng': true, 'Tối': false});
      });
    });
  });
}
