// Dữ liệu cho phần đo khi ghi của `tools/perf/run_perf.py --write-rounds N` (rà soát Flutter 08/12/2026, mục 4; chủ dự
// án chọn 15/12/2026: chỉ chạy trên máy ảo bản dev). Nhật ký của app đã xong hồ sơ để mở thẳng Hôm nay, thêm N sản
// phẩm, mỗi sản phẩm một lịch đã tới giờ (cách nhau 5 phút, trong khung "Đã uống"), để mỗi lượt đo bấm "Đã uống" một lần.
//
// Không có đuôi _test nên `flutter test integration_test` không chạy tệp này; chỉ run_perf.py gọi, kèm
// `--dart-define=WW_PERF_SLOTS=N`. Chưa có nhật ký thì tạo mới; có rồi thì thêm vào, và đánh dấu bỏ qua các lần đã qua
// giờ hôm nay chưa đánh dấu (không xóa gì).
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart' show Profile, Sex;
import 'package:integration_test/integration_test.dart';
import 'package:journal_db/journal_db.dart';

import '../device_flows/flow_common.dart';

/// Số lịch cần tạo, bằng số lượt đo.
const _slots = int.fromEnvironment('WW_PERF_SLOTS', defaultValue: 3);

/// Khoảng cách giữa hai lịch; lịch sớm nhất cách bây giờ `_slots * _gapMinutes` phút, phải còn trong khung 2 giờ.
const _gapMinutes = 5;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  test('nhật ký đã xong hồ sơ, có $_slots lịch đã tới giờ', () async {
    expect(_slots * _gapMinutes, lessThanOrEqualTo(110), reason: 'lịch sớm nhất phải còn trong khung "Đã uống"');
    final now = clock.now();
    final nowMinutes = now.hour * 60 + now.minute;
    expect(nowMinutes, greaterThan(_slots * _gapMinutes), reason: 'gần nửa đêm: lịch sớm nhất rơi vào hôm qua');

    final opener = await appOpener();
    final DriftJournalRepository repo;
    if (opener.files.db.existsSync()) {
      repo = await openAppJournal();
    } else {
      final created = await opener.createNew(
        const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 35, sex: Sex.male, caution: false),
      );
      expect(created, isA<Opened>());
      repo = (created as Opened).repository;
    }
    if (await repo.loadProfile() == null) {
      await repo.saveProfile(const Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65));
    }
    if (await repo.loadHideCalories() == null) await repo.saveHideCalories(false);
    await repo.saveOnboardingStep(OnboardingStep.done);

    // Thẻ lần uống kế tiếp hiện lần chưa đánh dấu sớm nhất: lần đã qua giờ của dữ liệu có sẵn (bản dev trên máy ảo) sẽ
    // hiện "Đánh dấu" thay vì "Đã uống". Đánh dấu bỏ qua các lần đó (chỉ hôm nay, lịch có giờ cố định).
    final day = today();
    final marked = {for (final o in await repo.occurrencesOn(day)) o.scheduleId};
    for (final s in await repo.schedulesOn(day)) {
      if (!s.anytime && s.runsOn(day) && s.timeOfDay <= nowMinutes && !marked.contains(s.id)) {
        await repo.skipOccurrence(OccurrenceRef(s.id, day));
      }
    }

    for (var i = 0; i < _slots; i++) {
      final pid = await repo.addProduct('Đo hiệu năng ${i + 1}', CountUnit.tablet, 1);
      await repo.addBox(pid, boxTablets);
      await repo.addSchedule(pid, nowMinutes - _gapMinutes * (_slots - i), 1, validFrom: day);
    }
    await repo.close();
    report('perf_slots', _slots);
  });
}
