// Vận động theo tuần (đặc tả và thiết kế activity-weekly): màn Vận động, thẻ ở Hôm nay, công tắc ở Tôi → Hiển thị.
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:wholewell/data/repositories/settings_repository.dart';
import 'package:wholewell/domain/activity_weeks.dart';
import 'package:wholewell/ui/activity/view_models/activity_weekly_view_model.dart';
import 'package:wholewell/ui/activity/widgets/activity_weekly_screen.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/today/widgets/activity_week_card.dart';

import '../../../testing/fakes/fake_journal_day_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

/// Thứ tư 16/12/2026: tuần này là 14/12–20/12.
final _now = DateTime(2026, 12, 16, 9);

const _moderate = '17200'; // 4,8 MET
const _vigorous = '12030'; // 8,5 MET
const _strength = '02054'; // 3,5 MET, tăng cơ
const _light = '17152'; // 2,8 MET

var _id = 0;
WorkoutRecord _w(DateTime at, String code, double minutes) {
  final day = '${at.year}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}';
  return WorkoutRecord(++_id, at, day, WorkoutEntry(activityCode: code, minutes: minutes, day: day));
}

ActivityWeeklyViewModel _vm(
  FakeJournalDayRepository journal, {
  SettingsData settings = SettingsData.empty,
  ReferencePack? pack,
}) {
  final vm = withClock(
    Clock.fixed(_now),
    () => ActivityWeeklyViewModel(
      journalDay: journal,
      settings: FakeSettingsRepository(settings),
      pack: pack ?? testPack,
    ),
  );
  addTearDown(vm.dispose);
  return vm;
}

/// Gói giả: khoảng khuyến nghị khác gói thật, để kiểm chữ đọc số từ gói.
ReferencePack _otherPack() {
  final j = jsonDecode(File('assets/reference_pack.json').readAsStringSync()) as Map<String, dynamic>;
  final pag = j['pag'] as Map<String, dynamic>;
  pag['weeklyModerateMin'] = [160, 320];
  pag['weeklyVigorousMin'] = [80, 160];
  pag['strengthDaysPerWeek'] = 3;
  return ReferencePack.fromJson(j);
}

void main() {
  group('Màn Vận động', () {
    testWidgets('tuần này: phút tương đương, vừa, mạnh, tăng cơ, câu mức khuyến nghị; buổi nhẹ ghi không tính', (
      tester,
    ) async {
      await withClock(Clock.fixed(_now), () async {
        final journal = FakeJournalDayRepository()
          ..weekWorkouts = [
            _w(DateTime(2026, 12, 14, 7), _moderate, 60),
            _w(DateTime(2026, 12, 15, 7), _vigorous, 30),
            _w(DateTime(2026, 12, 15, 18), _strength, 20),
            _w(DateTime(2026, 12, 16, 7), _strength, 20),
            _w(DateTime(2026, 12, 16, 8), _light, 30),
          ];
        await pumpScreen(tester, ActivityWeeklyScreen(viewModel: _vm(journal)));
        expect(journal.activityWeeksCalls, [(DateTime(2026, 12, 16), 5)]);
        expect(find.text('Tuần này · 14/12–20/12'), findsOneWidget);
        // 60 + 2 × 30 = 120; tập tạ chỉ tính ngày tập tăng cơ, không tính phút (chủ dự án duyệt 17/12/2026).
        expect(find.text('120 phút vận động vừa (tương đương)'), findsOneWidget);
        expect(find.text('Vừa 60 phút · Mạnh 30 phút'), findsOneWidget);
        expect(find.text('Tập tăng cơ 2 / 2 ngày'), findsOneWidget);
        expect(
          find.text(
            'Mức khuyến nghị cho người lớn: 150–300 phút vận động vừa mỗi tuần, hoặc 75–150 phút vận động mạnh, '
            'hoặc kết hợp hai mức tương đương. 1 phút mạnh tính bằng 2 phút vừa. Tập tăng cơ từ 2 ngày mỗi tuần.',
          ),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(RegExp('120 phút vận động vừa tương đương, mức khuyến nghị 150 đến 300 phút mỗi tuần')),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(find.textContaining('nhẹ · không tính vào phút'), 100);
        expect(find.textContaining('T4 16/12 · 30 phút · nhẹ · không tính vào phút'), findsOneWidget);
        expect(find.textContaining('20 phút · tăng cơ · không tính vào phút'), findsNWidgets(2));
      });
    });

    testWidgets('4 tuần trước: tuần trống ghi không có buổi tập; chạm một tuần mở danh sách tại chỗ', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        final journal = FakeJournalDayRepository()
          ..weekWorkouts = [_w(DateTime(2026, 12, 9, 7), _moderate, 90), _w(DateTime(2026, 12, 13, 23), _vigorous, 60)];
        await pumpScreen(tester, ActivityWeeklyScreen(viewModel: _vm(journal)));
        await tester.scrollUntilVisible(find.text('16/11–22/11'), 100);
        expect(find.text('4 tuần trước'), findsOneWidget);
        expect(find.text('07/12–13/12'), findsOneWidget);
        expect(find.text('210 phút · tăng cơ 0'), findsOneWidget);
        expect(find.text('Không có buổi tập'), findsNWidgets(3));
        expect(find.textContaining('T4 09/12'), findsNothing);
        await tester.tap(find.text('07/12–13/12'));
        await tester.pump(const Duration(milliseconds: 80));
        expect(find.byType(AnimatedExpand), findsWidgets);
        await tester.pumpAndSettle();
        expect(find.textContaining('T4 09/12 · 90 phút · vừa'), findsOneWidget);
        expect(find.textContaining('CN 13/12 · 60 phút · mạnh'), findsOneWidget);
        expect(
          tester.widget<AmbientTopGlow>(find.byType(AmbientTopGlow)).color,
          tester.element(find.byType(AmbientTopGlow)).dsColors.series5.color,
        );
      });
    });

    testWidgets(
      'chưa có buổi tập nào: trạng thái trống có nút Lịch tập; đọc lỗi: Thử lại; thận trọng có dòng nhắc chung',
      (tester) async {
        await withClock(Clock.fixed(_now), () async {
          final journal = FakeJournalDayRepository();
          await pumpScreen(tester, ActivityWeeklyScreen(viewModel: _vm(journal)));
          expect(find.text('Chưa có buổi tập nào. Ghi buổi tập bằng nút Ghi ở Hôm nay.'), findsOneWidget);
          // Vẫn vào được Lịch tập khi chưa ghi buổi tập nào (thiết kế planner, đợt 4).
          expect(find.text('Lịch tập'), findsOneWidget);

          final failing = FakeJournalDayRepository()..weekWorkoutsError = Exception('hỏng');
          await pumpScreen(tester, ActivityWeeklyScreen(viewModel: _vm(failing)));
          expect(find.text('Chưa đọc được buổi tập.'), findsOneWidget);
          expect(find.text('Thử lại'), findsOneWidget);

          final caution = FakeJournalDayRepository()..weekWorkouts = [_w(DateTime(2026, 12, 14, 7), _moderate, 10)];
          await pumpScreen(
            tester,
            ActivityWeeklyScreen(
              viewModel: _vm(
                caution,
                settings: const SettingsData(
                  consentProfile: (
                    ageYears: 40,
                    ageEnteredOn: '2026-01-01',
                    sex: Sex.female,
                    caution: true,
                    cautionAnsweredOn: '2026-01-01',
                  ),
                ),
              ),
            ),
          );
          expect(find.textContaining('Các mức trong app dành cho người khỏe mạnh.'), findsOneWidget);
        });
      },
    );

    testWidgets('số mức khuyến nghị đọc từ gói dữ liệu', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        final journal = FakeJournalDayRepository()..weekWorkouts = [_w(DateTime(2026, 12, 14, 7), _moderate, 10)];
        await pumpScreen(tester, ActivityWeeklyScreen(viewModel: _vm(journal, pack: _otherPack())));
        expect(
          find.textContaining('160–320 phút vận động vừa mỗi tuần, hoặc 80–160 phút vận động mạnh'),
          findsOneWidget,
        );
        expect(find.textContaining('Tập tăng cơ từ 3 ngày mỗi tuần.'), findsOneWidget);
        expect(find.text('Tập tăng cơ 0 / 3 ngày'), findsOneWidget);
        expect(find.text('320'), findsOneWidget, reason: 'nhãn vạch trên');
      });
    });
  });

  group('Thẻ Vận động tuần này', () {
    testWidgets('tuần chưa có buổi tập; tuần có buổi tập; tuần khác tuần này', (tester) async {
      await withClock(Clock.fixed(_now), () async {
        var opened = 0;
        final empty = activityWeeks(testPack, const [], _now, 1).single;
        await pumpScreen(tester, ActivityWeekCard(week: empty, isThisWeek: true, onOpen: () => opened++));
        expect(find.text('Vận động tuần này · 14/12–20/12'), findsOneWidget);
        expect(find.text('Chưa ghi buổi tập nào tuần này.'), findsOneWidget);
        await tester.tap(find.byType(ActivityWeekCard));
        expect(opened, 1);

        final week = activityWeeks(
          testPack,
          [_w(DateTime(2026, 12, 7, 7), _moderate, 45)],
          DateTime(2026, 12, 9),
          1,
        ).single;
        await pumpScreen(tester, ActivityWeekCard(week: week, isThisWeek: false, onOpen: () {}));
        expect(find.text('Vận động · 07/12–13/12'), findsOneWidget);
        expect(find.text('45 phút vận động vừa (tương đương)'), findsOneWidget);
        expect(find.text('Tập tăng cơ 0 / 2 ngày'), findsOneWidget);
      });
    });
  });
}
