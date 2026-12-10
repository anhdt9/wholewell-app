// DiaryViewModel (PR 6.4): dữ liệu của ngày đang xem, đổi ngày, xóa theo hàng đợi, calo buổi tập.
import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/data/repositories/journal_day_repository.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/ui/diary/view_models/diary_view_model.dart';

import '../../../../testing/fakes/fake_food_repository.dart';
import '../../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../../testing/fakes/fake_schedule_repositories.dart';
import '../../../../testing/fakes/fake_settings_repository.dart';
import '../../../helpers/pump_app.dart';

final _day = DateTime(2026, 11, 29);

DoseEntry dose(int id) => DoseEntry(
  id: id,
  at: _day.add(const Duration(hours: 8)),
  day: dayKey(_day),
  productId: null,
  name: 'Kẽm $id',
  kind: DoseKind.extra,
  servings: 1,
  packVersion: 'test',
  lines: const [],
  deductions: const [],
);

WorkoutRecord workout(int id, String code) =>
    WorkoutRecord(id, _day.add(const Duration(hours: 18)), dayKey(_day), WorkoutEntry(activityCode: code, minutes: 30));

/// Dữ liệu một ngày (món, lần uống, buổi tập).
DayJournalData data({List<DoseEntry> doses = const [], List<WorkoutRecord> workouts = const []}) =>
    DayJournalData(foods: const [], doses: doses, workouts: workouts, last7: const [], workouts7: const []);

/// Đặt dữ liệu của ngày vào bản giả; mặc định có hai lần uống nước (250 ml, 300 ml).
void seed(
  FakeJournalDayRepository journal, {
  List<DoseEntry> doses = const [],
  List<WorkoutRecord> workouts = const [],
  List<WaterRecord>? waters,
}) {
  journal
    ..setDay(_day, data(doses: doses, workouts: workouts))
    ..setWater(
      _day,
      waters ??
          [
            WaterRecord(1, _day.add(const Duration(hours: 9)), 250),
            WaterRecord(2, _day.add(const Duration(hours: 10)), 300),
          ],
    );
}

({DiaryViewModel vm, FakeJournalDayRepository journal, InMemoryViewedDayRepository viewed}) _make({
  SettingsData settings = SettingsData.empty,
}) {
  final journal = FakeJournalDayRepository();
  final viewed = InMemoryViewedDayRepository(initialDay: _day);
  final vm = DiaryViewModel(
    viewedDay: viewed,
    journalDay: journal,
    settings: FakeSettingsRepository(settings),
    food: FakeFoodRepository(),
    supplements: FakeSupplementRepository(),
    pack: testPack,
  );
  addTearDown(vm.dispose);
  return (vm: vm, journal: journal, viewed: viewed);
}

void main() {
  test(
    'recent: lần ghi mới nhất trước, tối đa n; entryCount đủ loại; đổi ngày qua ViewModel (today-diary-merge)',
    () async {
      final (:vm, :journal, :viewed) = _make();
      seed(journal, doses: [dose(1)], workouts: [workout(5, '17200')]);
      vm.activate();
      await pumpEventQueue();
      // Bổ sung 08:00, nước 09:00 và 10:00, buổi tập 18:00.
      expect(vm.entryCount, 4);
      final recent = vm.recent(3);
      expect(recent, hasLength(3));
      expect(recent[0], isA<DiaryWorkoutItem>());
      expect((recent[1] as DiaryWaterItem).entry.id, 2);
      expect((recent[2] as DiaryWaterItem).entry.id, 1);
      expect(vm.day, _day);
      vm.setDay(_day.subtract(const Duration(days: 1)));
      expect(viewed.day, _day.subtract(const Duration(days: 1)));
    },
  );

  test('chỉ nghe sau activate; đổi ngày đang xem thì nghe ngày mới', () {
    final (:vm, :journal, :viewed) = _make();
    seed(journal, doses: [dose(1)]);
    expect(journal.watchedDays, isEmpty);
    expect(vm.doses, isEmpty);

    vm.activate();
    expect(journal.watchedDays, [_day]);
    expect(vm.doses.single.id, 1);
    expect(vm.waterTotalMl, 550);

    final yesterday = _day.subtract(const Duration(days: 1));
    viewed.setDay(yesterday);
    expect(journal.watchedDays, [yesterday]);
    expect(vm.doses, isEmpty);
  });

  test('xóa ngay có Hoàn tác (ui-dong-bo): ẩn tức thì; Hoàn tác trả lại; xóa lỗi thì hiện lại', () async {
    final (:vm, :journal, viewed: _) = _make();
    final code = testPack.activities.keys.first;
    seed(journal, doses: [dose(1), dose(2)], workouts: [workout(5, code)]);
    vm.activate();

    final deleting = vm.deleteEntry((kind: JournalEntryKind.dose, id: 1));
    expect(vm.doses.map((d) => d.id), [2], reason: 'ẩn trước cả khi CSDL xóa xong');
    final undo = ((await deleting) as Ok<UndoableDelete?>).value!;
    expect(journal.deleted, ['dose:1']);
    expect(vm.doses.map((d) => d.id), [2]);

    expect((await undo.undo()) is Ok, isTrue);
    expect(journal.restored, ['dose:1']);
    expect(vm.doses.map((d) => d.id), [2, 1], reason: 'mới nhất trước; cùng giờ thì mục ghi sau trước');

    journal.nextDeleteError = const StorageException('đầy', full: true);
    expect((await vm.deleteEntry((kind: JournalEntryKind.workout, id: 5))) is Err, isTrue);
    expect(vm.workouts.single.id, 5);
    expect(vm.failedDeletes, 1);
  });

  test('buổi tập: tên theo gói; calo chỉ có khi đã có hồ sơ cơ thể', () {
    final code = testPack.activities.keys.first;
    final none = _make().vm..activate();
    expect(none.activityName(code), testPack.activities[code]!.nameVi);
    expect(none.activityName('khong-co'), 'khong-co');
    expect(none.kcalFor(WorkoutEntry(activityCode: code, minutes: 30)), isNull);

    const profile = Profile(
      ageYears: 30,
      sex: Sex.male,
      heightCm: 170,
      weightKg: 65,
      activityLevel: ActivityLevel.active,
    );
    final withProfile = _make(settings: const SettingsData(profile: profile)).vm..activate();
    final w = WorkoutEntry(activityCode: code, minutes: 30);
    expect(withProfile.kcalFor(w), workoutKcal(testPack, profile, w));
  });
}
