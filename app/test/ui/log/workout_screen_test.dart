// Màn buổi tập.
// (Tách từ `audit_ux_2026_12_04_test.dart` khi đặt tên test theo tính năng, 14/12/2026.)
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/data/repositories/viewed_day_repository.dart';
import 'package:wholewell/domain/number_format.dart';
import 'package:wholewell/ui/common/common_widgets.dart';
import 'package:wholewell/ui/core/activity_icon.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/log/view_models/workout_log_view_model.dart';
import 'package:wholewell/ui/log/widgets/workout_log_screen.dart';

import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_activity_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

const _profile = Profile(
  ageYears: 30,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 55,
  activityLevel: ActivityLevel.lowActive,
);

/// 29/11/2026 lúc 09:30.
final _now = DateTime(2026, 11, 29, 9, 30);

Future<AppBootstrap> _state() async {
  final state = testApp();
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(_profile);
  addTearDown(state.dispose);
  return state;
}

WorkoutLogViewModel _workoutVm(
  FakeJournalDayRepository repo, {
  WorkoutRecord? editing,
  SettingsData settings = const SettingsData(profile: _profile),
  DateTime? day,
  bool pickOnly = false,
}) {
  final vm = WorkoutLogViewModel(
    journalDay: repo,
    activities: FakeActivityRepository(),
    viewedDay: InMemoryViewedDayRepository(initialDay: day ?? _now),
    settings: FakeSettingsRepository(settings),
    pack: testPack,
    editing: editing,
    pickOnly: pickOnly,
  );
  addTearDown(vm.dispose);
  return vm;
}

List<Activity> get _acts => testPack.activities.values.toList();

String _name(Activity a) => activityLabel(a.nameVi);

int _kcal(Activity a, double minutes) =>
    workoutKcal(testPack, _profile, WorkoutEntry(activityCode: a.code, minutes: minutes)).round();

List<String> _radioCodes(WidgetTester tester) => [
  for (final t in tester.widgetList<RadioRow<String>>(find.byType(RadioRow<String>))) t.value,
];

Finder _radio(Activity a) => find.byWidgetPredicate((w) => w is RadioRow<String> && w.value == a.code);

Finder get _anyMet => find.textContaining('MET');

/// Lời thường thay chữ MET khi không có calo (rà soát UX 09/12/2026, U6).
String _effort(String met) => 'gắng sức gấp $met lần lúc ngồi yên';

void main() {
  group('mục 16: màn buổi tập', () {
    testWidgets('Thêm: "Gần đây" ở đầu, mới nhất trước, không lặp bên dưới', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 6000));
      final recent = [_acts[3], _acts[1]];
      final repo = FakeJournalDayRepository()..recentActivities = [for (final a in recent) a.code];
      await pumpScreen(tester, WorkoutLogScreen(viewModel: _workoutVm(repo)));
      expect(find.text('Gần đây'), findsOneWidget);
      expect(find.text('Hoạt động khác'), findsOneWidget);
      final codes = _radioCodes(tester);
      expect(codes.take(2), [for (final a in recent) a.code]);
      expect(codes.toSet().length, codes.length, reason: 'không dòng nào lặp');
      expect(tester.getTopLeft(_radio(recent.last)).dy, lessThan(tester.getTopLeft(find.text('Hoạt động khác')).dy));
    });

    testWidgets('Thêm: chưa ghi buổi nào thì không có nhóm Gần đây; danh sách gần đây không đổi khi đang xem', (
      tester,
    ) async {
      final repo = FakeJournalDayRepository();
      await pumpScreen(tester, WorkoutLogScreen(viewModel: _workoutVm(repo)));
      expect(find.text('Gần đây'), findsNothing);
      // Nhóm "Hoạt động của bạn" luôn hiện (thiết kế custom-activity), nên còn tiêu đề "Hoạt động khác".
      expect(find.text('Hoạt động của bạn'), findsOneWidget);
      expect(find.text('Hoạt động khác'), findsOneWidget);
      repo.setRecentActivities([_acts[5].code]);
      await tester.pumpAndSettle();
      expect(find.text('Gần đây'), findsNothing);
    });

    testWidgets('Thêm: danh sách gần đây chưa đọc xong thì chờ, không chèn sau', (tester) async {
      final repo = FakeJournalDayRepository()
        ..recentActivities = [_acts[2].code]
        ..recentActivitiesLoading = true;
      await pumpScreen(tester, WorkoutLogScreen(viewModel: _workoutVm(repo)), settle: false);
      await tester.pump();
      expect(find.byType(RadioRow<String>), findsNothing);
      repo.finishRecentActivitiesLoading();
      await tester.pumpAndSettle();
      expect(find.text('Gần đây'), findsOneWidget);
      expect(_radioCodes(tester).first, _acts[2].code);
    });

    testWidgets(
      'dòng danh sách chỉ có calo theo số phút; hoạt động đang chọn hiện calo, chưa có calo thì nói mức gắng sức',
      (tester) async {
        final a = _acts.first;
        await pumpScreen(tester, WorkoutLogScreen(viewModel: _workoutVm(FakeJournalDayRepository())));
        expect(find.descendant(of: _radio(a), matching: find.text('${_kcal(a, 30)} kcal')), findsOneWidget);
        expect(_anyMet, findsNothing);

        await tester.enterText(find.widgetWithText(TextField, 'Thời lượng'), '60');
        await tester.pumpAndSettle();
        expect(find.descendant(of: _radio(a), matching: find.text('${_kcal(a, 60)} kcal')), findsOneWidget);

        await tester.tap(_radio(a));
        await tester.pumpAndSettle();
        expect(find.text('${_name(a)}: khoảng ${_kcal(a, 60)} kcal'), findsOneWidget);
        expect(_anyMet, findsNothing, reason: 'không hiện chữ MET');

        await tester.enterText(find.widgetWithText(TextField, 'Thời lượng'), '');
        await tester.pumpAndSettle();
        expect(find.textContaining('kcal'), findsNothing);
        expect(find.text('${_name(a)}: ${_effort(fmt(a.met))}'), findsOneWidget);
      },
    );

    testWidgets('ẩn calo: dòng danh sách không có phụ đề, hoạt động đang chọn chỉ còn mức gắng sức', (tester) async {
      final a = _acts.first;
      final vm = _workoutVm(
        FakeJournalDayRepository(),
        settings: const SettingsData(profile: _profile, hideCalories: true),
      );
      await pumpScreen(tester, WorkoutLogScreen(viewModel: vm));
      expect(tester.widget<RadioRow<String>>(_radio(a)).subtitle, isNull);
      await tester.tap(_radio(a));
      await tester.pumpAndSettle();
      expect(find.text('${_name(a)}: ${_effort(fmt(a.met))}'), findsOneWidget);
      expect(find.textContaining('kcal'), findsNothing);
    });

    testWidgets('calo theo MET của người 19–59 tuổi: người 18 và 60 tuổi có câu nhắc; 19, 59 tuổi, ẩn calo hay chưa có '
        'số phút thì không', (tester) async {
      const note = 'Calo ước tính theo số liệu của người 19–59\u00a0tuổi.';
      final a = _acts.first;
      for (final (age, hide, shown) in [
        (18, false, true),
        (19, false, false),
        (59, false, false),
        (60, false, true),
        (60, true, false),
      ]) {
        final vm = _workoutVm(
          FakeJournalDayRepository(),
          settings: SettingsData(
            profile: Profile(ageYears: age, sex: Sex.female, heightCm: 160, weightKg: 55),
            hideCalories: hide,
          ),
        );
        await pumpScreen(tester, WorkoutLogScreen(key: ValueKey((age, hide)), viewModel: vm));
        expect(find.text(note), findsNothing, reason: 'chưa chọn hoạt động');
        await tester.tap(_radio(a));
        await tester.pumpAndSettle();
        expect(find.text(note), shown ? findsOneWidget : findsNothing, reason: '$age tuổi, ẩn calo: $hide');
        if (!shown) continue;
        await tester.enterText(find.widgetWithText(TextField, 'Thời lượng'), '');
        await tester.pumpAndSettle();
        expect(find.text(note), findsNothing, reason: 'không còn số calo');
      }
    });

    testWidgets('sửa buổi tập của người 60 tuổi cũng có câu về tuổi; hoạt động tự thêm thì không', (tester) async {
      const note = 'Calo ước tính theo số liệu của người 19–59\u00a0tuổi.';
      const settings = SettingsData(profile: Profile(ageYears: 60, sex: Sex.female, heightCm: 160, weightKg: 55));
      final editing = WorkoutRecord(1, _now, '2026-11-29', WorkoutEntry(activityCode: _acts.first.code, minutes: 30));
      final vm = _workoutVm(FakeJournalDayRepository(), settings: settings, editing: editing);
      await pumpScreen(tester, WorkoutLogScreen(viewModel: vm));
      expect(find.text(note), findsOneWidget);

      final custom = WorkoutLogViewModel(
        journalDay: FakeJournalDayRepository(),
        activities: FakeActivityRepository([
          const CustomActivity(id: 1, name: 'Võ', kcalPerHour: 400, intensity: WorkoutIntensity.vigorous),
        ]),
        viewedDay: InMemoryViewedDayRepository(initialDay: _now),
        settings: FakeSettingsRepository(settings),
        pack: testPack,
      );
      addTearDown(custom.dispose);
      expect(custom.outsideMetAges(custom.activity('custom:1')!), isFalse, reason: 'calo do người dùng nhập');
      expect(custom.outsideMetAges(custom.activity(_acts.first.code)!), isTrue);
    });

    testWidgets('chọn hoạt động cho lịch tập: danh sách và kết quả tìm không có calo', (tester) async {
      await pumpScreen(tester, WorkoutLogScreen(viewModel: _workoutVm(FakeJournalDayRepository(), pickOnly: true)));
      expect(find.text('Chọn hoạt động'), findsOneWidget);
      expect(find.textContaining('kcal'), findsNothing);
      await tester.tap(find.byType(SearchBar));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(SearchBar).last, 'dap xe');
      await tester.pumpAndSettle();
      expect(find.textContaining('Đạp xe'), findsWidgets);
      expect(find.textContaining('kcal'), findsNothing);
    });

    testWidgets('lọc tại chỗ: ô phút và dòng tóm tắt vẫn thấy; chọn kết quả thì chọn và xóa chữ (bot-thao-tac-thua)', (
      tester,
    ) async {
      final repo = FakeJournalDayRepository();
      await pumpScreen(tester, WorkoutLogScreen(viewModel: _workoutVm(repo)));
      final first = _acts.first;
      final target = _acts.firstWhere((a) => a.code != first.code && _name(a).length > 3);
      await tester.tap(_radio(first));
      await tester.pumpAndSettle();
      final summary = find.textContaining('${_name(first)}: ');
      expect(summary, findsOneWidget);

      await tester.tap(find.byType(SearchBar));
      await tester.pumpAndSettle();
      expect(find.byType(ModalRoute<Object?>), findsNothing);
      await searchFor(tester, target.nameVi.split(' (').first);
      expect(find.text('Thời lượng'), findsOneWidget, reason: 'ô phút vẫn thấy');
      expect(summary, findsOneWidget, reason: 'dòng tóm tắt vẫn thấy');
      expect(find.text('Giờ'), findsNothing, reason: 'phần dưới chỉ còn kết quả');
      await tester.tap(find.descendant(of: find.byType(ListView), matching: find.text(_name(target))).first);
      await tester.pumpAndSettle();
      expect(find.textContaining('${_name(target)}: '), findsOneWidget, reason: 'đã chọn hoạt động mới');
      final field = tester.widget<EditableText>(find.byType(EditableText).last);
      expect(field.controller.text, '');
      expect(field.focusNode.hasFocus, isFalse);
      expect(find.text('Giờ'), findsOneWidget, reason: 'danh sách trở lại');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(repo.writes.single, startsWith('workout:add:${target.code}:'));
    });

    testWidgets('lọc tại chỗ: không khớp thì có "Thêm “chữ”"; quay lại khi có chữ chỉ xóa chữ; ✕ đóng màn', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => WorkoutLogScreen(viewModel: _workoutVm(FakeJournalDayRepository()))),
              ),
              child: const Text('Mở'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở'));
      await tester.pumpAndSettle();
      await searchFor(tester, 'zzqx');
      expect(find.text('Thêm “zzqx”'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutLogScreen), findsOneWidget, reason: 'quay lại đầu chỉ xóa chữ');
      expect(tester.widget<EditableText>(find.byType(EditableText).last).controller.text, '');
      expect(find.text('Thêm “zzqx”'), findsNothing);

      await searchFor(tester, 'zzqx');
      await closeDialog(tester);
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutLogScreen), findsNothing, reason: '✕ đóng màn cả khi ô có chữ');
    });

    testWidgets('chọn hoạt động cho lịch tập: lọc tại chỗ, chạm kết quả là chọn xong', (tester) async {
      String? picked;
      final target = _acts.firstWhere((a) => _name(a).length > 3);
      await pumpScreen(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => picked = await Navigator.of(context).push<String>(
                MaterialPageRoute(
                  builder: (_) => WorkoutLogScreen(viewModel: _workoutVm(FakeJournalDayRepository(), pickOnly: true)),
                ),
              ),
              child: const Text('Mở'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở'));
      await tester.pumpAndSettle();
      await searchFor(tester, target.nameVi.split(' (').first);
      await tester.tap(find.descendant(of: find.byType(ListView), matching: find.text(_name(target))).first);
      await tester.pumpAndSettle();
      expect(picked, target.code);
      expect(find.byType(WorkoutLogScreen), findsNothing);
    });

    testWidgets('Thêm: giờ mặc định là giờ hiện tại trên ngày đang xem; giờ chưa tới không lưu', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        final repo = FakeJournalDayRepository();
        await pumpScreen(tester, WorkoutLogScreen(viewModel: _workoutVm(repo)));
        expect(find.widgetWithText(ListTile, '09:30'), findsOneWidget);
        await tester.tap(_radio(_acts.first));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Giờ'));
        await tester.pumpAndSettle();
        await typePickedTime(tester, 10, 0);
        expect(find.text('Giờ này chưa tới.'), findsOneWidget);
        await tester.tap(find.text('Lưu'));
        await tester.pumpAndSettle();
        expect(repo.writes, isEmpty);

        await tester.tap(find.text('Giờ'));
        await tester.pumpAndSettle();
        await typePickedTime(tester, 7, 15);
        expect(find.text('Giờ này chưa tới.'), findsNothing);
        await tester.tap(find.text('Lưu'));
        await tester.pumpAndSettle();
        expect(repo.writes, ['workout:add:${_acts.first.code}:30.0@07:15']);
      });
    });

    WorkoutRecord record(DateTime at) =>
        WorkoutRecord(3, at, dayKey(at), WorkoutEntry(activityCode: _acts.first.code, minutes: 30));

    testWidgets('Sửa: biểu mẫu ngắn, thấy hoạt động đang chọn cả khi ẩn calo, "Xóa khỏi nhật ký" thấy ngay', (
      tester,
    ) async {
      usePhoneViewport(tester);
      final vm = _workoutVm(
        FakeJournalDayRepository(),
        editing: record(DateTime(2026, 11, 20, 18, 5)),
        settings: const SettingsData(profile: _profile, hideCalories: true),
      );
      await pumpScreen(tester, WorkoutLogScreen(viewModel: vm));
      expect(find.byType(RadioRow<String>), findsNothing);
      expect(find.widgetWithText(ListTile, _name(_acts.first)), findsOneWidget);
      expect(find.text('Hoạt động'), findsOneWidget);
      expect(find.widgetWithText(ListTile, '18:05'), findsOneWidget);
      expect(find.text('Gắng sức gấp ${fmt(_acts.first.met)} lần lúc ngồi yên'), findsOneWidget);
      expect(find.textContaining('kcal'), findsNothing);
      expect(find.text('Xóa khỏi nhật ký').hitTestable(), findsOneWidget);
    });

    testWidgets('Sửa: đổi hoạt động trong màn tìm, phút, giờ rồi Lưu', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        final other = _acts[4];
        final repo = FakeJournalDayRepository()..recentActivities = [other.code, _acts.first.code];
        final vm = _workoutVm(repo, editing: record(DateTime(2026, 11, 20, 18, 5)));
        await pumpScreen(tester, WorkoutLogScreen(viewModel: vm));
        expect(find.text('Khoảng ${_kcal(_acts.first, 30)} kcal'), findsOneWidget);

        await tester.tap(find.text('Hoạt động'));
        await tester.pumpAndSettle();
        expect(find.text('Gần đây'), findsOneWidget);
        expect(find.text('Hoạt động khác'), findsOneWidget);
        expect(find.widgetWithIcon(ListTile, AppIcons.check), findsOneWidget);
        await tester.enterText(find.byType(TextField).last, 'không có hoạt động này');
        await tester.pumpAndSettle();
        expect(find.text('Không có hoạt động khớp.'), findsOneWidget);
        await tester.enterText(find.byType(TextField).last, other.nameVi);
        await tester.pumpAndSettle();
        expect(find.text('Gần đây'), findsNothing, reason: 'đang gõ: một danh sách');
        await tester.tap(find.widgetWithText(ListTile, _name(other)).last);
        await tester.pumpAndSettle();

        await tester.enterText(find.widgetWithText(TextField, 'Thời lượng'), '45');
        await tester.tap(find.text('Giờ'));
        await tester.pumpAndSettle();
        await typePickedTime(tester, 7, 15);
        expect(find.text('Khoảng ${_kcal(other, 45)} kcal'), findsOneWidget);
        await tester.tap(find.text('Lưu'));
        await tester.pumpAndSettle();
        expect(repo.writes, ['workout:update:3:${other.code}:45.0@07:15']);
      });
    });

    testWidgets('Sửa: đổi giờ rồi đóng thì hỏi "Bỏ thay đổi?"; giờ chưa tới không lưu', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        final repo = FakeJournalDayRepository();
        final vm = _workoutVm(repo, editing: record(DateTime(2026, 11, 29, 8, 0)));
        await pumpScreen(tester, const Scaffold(), settle: false);
        tester
            .state<NavigatorState>(find.byType(Navigator))
            .push(MaterialPageRoute<void>(builder: (_) => WorkoutLogScreen(viewModel: vm)));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Giờ'));
        await tester.pumpAndSettle();
        await typePickedTime(tester, 11, 0);
        expect(find.text('Giờ này chưa tới.'), findsOneWidget);
        await tester.tap(find.text('Lưu'));
        await tester.pumpAndSettle();
        expect(repo.writes, isEmpty);

        await closeDialog(tester);
        await tester.pumpAndSettle();
        expect(find.text('Bỏ thay đổi?'), findsOneWidget);
      });
    });

    testWidgets('nhật ký thật: buổi vừa ghi hiện ở "Gần đây" khi mở lại màn', (tester) async {
      usePhoneViewport(tester, size: const Size(400, 6000));
      final state = await _state();
      await state.addWorkout(WorkoutEntry(activityCode: _acts[6].code, minutes: 20));
      await pumpApp(tester, state, testWorkoutLogScreen(state));
      expect(find.text('Gần đây'), findsOneWidget);
      expect(_radioCodes(tester).first, _acts[6].code);
    });
  });
}
