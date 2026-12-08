// Quyết định của thẻ "Lần uống tới" ở ViewModel (đặc tả today-screen-refactor): ghi ngay hay chỉ làm mới thẻ khi chạm,
// thẻ ẩn hay hiện, theo giờ lúc chạm.
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/journal_db.dart' show InMemoryJournalRepository;
import 'package:journal_db/models.dart';
import 'package:wholewell/ui/today/view_models/today_view_model.dart';

import '../../helpers/pump_app.dart';

const _day = '2026-12-08';
const _eight = 8 * 60;

NextDoseSlot _slot({bool anytime = false, ScheduleWindowPhase phase = ScheduleWindowPhase.early}) => (
  items: [Schedule(1, 1, _eight, 1, '2026-12-01', null, anytime: anytime)],
  day: _day,
  timeOfDay: _eight,
  phase: phase,
);

DateTime _at(int h, int m, {int day = 8}) => DateTime(2026, 12, day, h, m);

Future<TodayViewModel> _vm() async {
  final state = testApp(pack: testPack, repo: InMemoryJournalRepository());
  addTearDown(state.dispose);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  return testTodayViewModel(state);
}

void main() {
  test(
    'chạm lúc: sớm hơn 1 giờ thì không ghi; trong 1 giờ trước ("Uống sớm?"), đúng khung thì ghi; quá khung thì không',
    () async {
      final vm = await _vm();
      final slot = _slot();
      expect(vm.canLogSlot(slot, _at(6, 59)), isFalse, reason: 'sớm hơn 1 giờ');
      expect(vm.canLogSlot(slot, _at(7, 0)), isTrue, reason: 'đúng 1 giờ trước: Uống sớm?');
      expect(vm.canLogSlot(slot, _at(7, 30)), isTrue);
      expect(vm.canLogSlot(slot, _at(8, 0)), isTrue, reason: 'đúng giờ');
      expect(vm.canLogSlot(slot, _at(10, 0)), isTrue, reason: 'còn trong khung 2 giờ');
      expect(vm.canLogSlot(slot, _at(10, 1)), isFalse, reason: 'quá khung: thẻ chỉ làm mới');
    },
  );

  test(
    'qua nửa đêm giữa lúc dựng thẻ và lúc chạm: không ghi; lịch không giờ: ghi lúc nào trong ngày cũng được',
    () async {
      final vm = await _vm();
      expect(vm.canLogSlot(_slot(), _at(0, 5, day: 9)), isFalse);
      final anytime = _slot(anytime: true, phase: ScheduleWindowPhase.inWindow);
      expect(vm.canLogSlot(anytime, _at(0, 1)), isTrue);
      expect(vm.canLogSlot(anytime, _at(23, 59)), isTrue);
      expect(vm.canLogSlot(anytime, _at(0, 1, day: 9)), isFalse);
    },
  );

  test('thẻ ẩn khi chưa tới 1 giờ trước giờ uống; trong khung luôn hiện', () async {
    final vm = await _vm();
    expect(vm.nextDoseHidden(_slot(), _at(6, 30)), isTrue);
    expect(vm.nextDoseHidden(_slot(), _at(7, 30)), isFalse);
    expect(vm.nextDoseHidden(_slot(phase: ScheduleWindowPhase.inWindow), _at(8, 30)), isFalse);
  });

  test('✕ ẩn thẻ của đúng lần đó khi chưa tới giờ; tới giờ thẻ hiện lại', () async {
    final vm = await _vm();
    expect(await vm.hideUpcomingDose(_day, _eight), isTrue);
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(vm.nextDoseHidden(_slot(), _at(7, 30)), isTrue);
    expect(vm.nextDoseHidden(_slot(phase: ScheduleWindowPhase.inWindow), _at(8, 30)), isFalse);
  });
}
