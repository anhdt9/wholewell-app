// Kho dùng chung trong nhà (đặc tả kho-dung-chung, thiết kế kho-dung-chung): bật, thêm người nhà, giờ uống của người
// nhà, lịch sử uống sửa được ngày cũ, lối vào ở tab Tôi, tab Bổ sung, Chi tiết sản phẩm.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/domain/household.dart';
import 'package:wholewell/routing/app_router.dart';
import 'package:wholewell/ui/core/floating_tab_bar.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/household/widgets/member_form_screen.dart';

import '../../helpers/pump_app.dart';

final _now = DateTime(2026, 12, 20, 21);
const _today = '2026-12-20';

Future<AppBootstrap> _state() async {
  final state = testApp(repo: memoryJournalRepository());
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.female, heightCm: 160, weightKg: 55, activityLevel: ActivityLevel.active),
  );
  return state;
}

/// Canxi D3: mỗi viên 100 mcg vitamin D (2 viên một lần thì vượt giới hạn an toàn 100 mcg của người lớn).
Future<int> _product(AppBootstrap state) => state.createProductWithIngredientsAndBox(
  name: 'Canxi D3',
  countUnit: CountUnit.tablet,
  unitsPerServing: 1,
  ingredients: const [
    IngredientDraft(
      nutrientId: 'vitD',
      form: 'unknown',
      amountPerServing: 100,
      unit: 'ug',
      labelAmount: 100,
      labelUnit: 'ug',
      isCompound: false,
      origin: IngredientOrigin.manual,
      confirmed: true,
    ),
  ],
  initialBoxRemaining: 40,
);

const _mom = HouseholdMemberInput(
  name: 'Mẹ',
  color: 1,
  profile: HouseholdMemberProfile(
    ageYears: 62,
    ageEnteredOn: _today,
    sex: Sex.female,
    caution: true,
    cautionAnsweredOn: _today,
  ),
);

Future<double> _remaining(AppBootstrap state, int productId) async =>
    (await state.journal.boxesOf(productId)).fold<double>(0, (sum, b) => sum + b.remaining);

GoRouter _router(WidgetTester tester) => GoRouter.of(tester.element(find.byType(FloatingTabBar)));

void main() {
  group('logic thuần', () {
    const s8 = Schedule(1, 10, 480, 1, '2026-12-01', null);
    const s20 = Schedule(2, 10, 1200, 1, '2026-12-01', null);

    test('tóm tắt hôm nay: chỉ đếm lần đã ghi đã uống (cùng số với kho), giờ kế tiếp', () {
      final t = memberToday([s8, s20], const [], DateTime(2026, 12, 20, 9));
      expect((t.done, t.total, t.next), (0, 2, 1200), reason: 'qua giờ nhưng chưa tự trừ kho thì chưa tính');
      final taken = memberToday(
        [s8, s20],
        const [Occurrence(1, _today, OccurrenceStatus.taken, 7)],
        DateTime(2026, 12, 20, 9),
      );
      expect((taken.done, taken.total, taken.next), (1, 2, 1200));
      final skipped = memberToday(
        [s8, s20],
        const [Occurrence(1, _today, OccurrenceStatus.skipped, null), Occurrence(2, _today, OccurrenceStatus.taken, 8)],
        DateTime(2026, 12, 20, 21),
      );
      expect((skipped.done, skipped.total, skipped.next), (1, 2, null));
    });

    test('lần tới giờ kế tiếp trong hôm nay để hẹn tự trừ kho', () {
      expect(nextDueAfter([s20, s8], DateTime(2026, 12, 20, 7, 55)), DateTime(2026, 12, 20, 8));
      expect(nextDueAfter([s20, s8], DateTime(2026, 12, 20, 8)), DateTime(2026, 12, 20, 20));
      expect(nextDueAfter([s20, s8], DateTime(2026, 12, 20, 21)), isNull);
    });

    test('dòng lịch sử: chưa tới giờ, đã uống, không uống; kho không đủ', () {
      final rows = memberDoseRows(
        day: _today,
        schedules: const [s20, s8],
        occurrences: const [Occurrence(1, _today, OccurrenceStatus.taken, 7)],
        doses: [
          DoseEntry(
            id: 7,
            at: DateTime(2026, 12, 20, 8),
            day: _today,
            productId: 10,
            name: null,
            kind: DoseKind.scheduled,
            servings: 1,
            packVersion: 'p',
            lines: const [],
            deductions: const [],
          ),
        ],
        unitsPerServing: const {10: 1},
        now: DateTime(2026, 12, 20, 9),
      );
      expect(
        [for (final r in rows) (r.schedule.id, r.state, r.outOfStock)],
        [(1, MemberDoseState.taken, true), (2, MemberDoseState.notYet, false)],
      );
    });

    test('lượng dùng: mỗi ngày, hay mỗi tuần khi theo thứ', () {
      const product = Product(10, 'Canxi', CountUnit.tablet, 2);
      expect(productUsage([s8, s20], product, _today), (units: 4.0, weekly: false));
      const weekly = Schedule(3, 10, 480, 1, '2026-12-01', null, weekdays: 1);
      expect(productUsage([weekly], product, _today), (units: 2.0, weekly: true));
    });
  });

  testWidgets('tab Tôi bật bằng công tắc; Kho dùng chung: thêm người nhà (báo lỗi khi thiếu), mở thời gian biểu, tab', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(412, 1400));
    await withClock(Clock.fixed(_now), () async {
      final state = await _state();
      addTearDown(state.dispose);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      await tester.tap(tabItem('Tôi'));
      await tester.pumpAndSettle();
      final toggle = find.byKey(const ValueKey('me-household-switch'));
      expect(find.descendant(of: toggle, matching: find.text('Kho dùng chung')), findsOneWidget);
      expect(find.text('Cả nhà dùng chung kho'), findsOneWidget);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect((await state.journal.householdSettings()).enabled, isTrue);
      expect(find.text('Thêm người nhà ở tab Bổ sung'), findsOneWidget);

      final router = _router(tester);
      // Kho còn trống: tab Bổ sung vẫn có dòng Kho dùng chung cạnh màn trống (rà soát luồng 21/12/2026, mục 4).
      await tester.tap(tabItem('Bổ sung'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa có sản phẩm bổ sung nào.'), findsOneWidget);
      expect(find.text('Đang bật · chưa có người nhà'), findsOneWidget);
      await expectA11yGuidelines(tester);
      await tester.tap(find.byKey(const ValueKey('household-row')));
      await tester.pumpAndSettle();
      // Màn không còn công tắc; chưa có người nhà thì giới thiệu và nút Thêm người nhà.
      expect(find.text('Dùng chung kho với người nhà'), findsNothing);
      expect(find.byType(SwitchRow), findsNothing);
      expect(find.textContaining('Bạn mua và nhập kho cho cả nhà'), findsOneWidget);
      await expectA11yGuidelines(tester);

      await tester.tap(find.byKey(const ValueKey('household-add-first')));
      await tester.pumpAndSettle();
      expect(find.byType(MemberFormScreen), findsOneWidget);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Nhập tên gọi.'), findsOneWidget);
      expect(find.text('Nhập tuổi từ 1 đến 120.'), findsOneWidget);
      expect(find.text('Chọn giới.'), findsOneWidget);
      expect(find.text('Cần người nhà đồng ý trước khi lưu.'), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('member-name')), 'Mẹ');
      await tester.enterText(find.byKey(const ValueKey('member-age')), '62');
      await tester.tap(find.text('Nữ'));
      await tester.pumpAndSettle();
      // Hai câu có/không: mang thai (Không), thận trọng (Có).
      await tester.tap(find.text('Không').first);
      await tester.tap(find.text('Có').last);
      await tester.tap(find.text('Mẹ đồng ý cho tôi nhập tuổi, giới và lịch uống của Mẹ.'));
      await tester.pumpAndSettle();
      await expectA11yGuidelines(tester);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();

      final m = (await state.journal.householdMembers()).single;
      expect((m.name, m.profile?.ageYears, m.profile?.sex, m.profile?.caution), ('Mẹ', 62, Sex.female, true));
      // Lưu xong mở thời gian biểu của người vừa thêm.
      expect(find.text('Thời gian biểu của Mẹ'), findsOneWidget);
      expect(find.text('Mẹ · Nữ 62'), findsOneWidget);
      expect(find.text('Chưa có giờ uống nào.'), findsOneWidget);
      expect(find.text('Thêm giờ cho Mẹ'), findsOneWidget);
      await expectA11yGuidelines(tester);

      // Quay lại: tab của Mẹ đang chọn, tab cuối "+".
      router.pop();
      await tester.pumpAndSettle();
      final mom = find.byKey(ValueKey('member-tab-${m.id}'));
      expect(tester.widget<PillChip>(mom).selected, isTrue);
      expect(find.byKey(const ValueKey('member-tab-add')), findsOneWidget);
      expect(_profileRow('Mẹ'), findsOneWidget);
      expect(find.byKey(const ValueKey('member-timetable-row')), findsOneWidget);
      expect(find.text('Lịch sử uống'), findsOneWidget);
      await expectA11yGuidelines(tester);
    });
  });

  testWidgets('dưới 18 tuổi: không so giới hạn, không lưu tuổi, giới', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 1400));
    await withClock(Clock.fixed(_now), () async {
      final state = await _state();
      addTearDown(state.dispose);
      await state.journal.setHouseholdEnabled(true);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      unawaited(_router(tester).push(AppRoutes.householdAdd));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('member-name')), 'Bé Na');
      await tester.enterText(find.byKey(const ValueKey('member-age')), '9');
      await tester.tap(find.text('Nam'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Không so giới hạn an toàn cho Bé Na'), findsOneWidget);
      expect(find.text('Dùng thuốc theo chỉ định của bác sĩ, hoặc bệnh mạn tính?'), findsNothing);
      await tester.tap(find.text('Bé Na đồng ý cho tôi nhập tuổi, giới và lịch uống của Bé Na.'));
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      final m = (await state.journal.householdMembers()).single;
      expect((m.name, m.profile), ('Bé Na', null));
    });
  });

  testWidgets('Thêm giờ cho người nhà: tiêu đề có tên, vượt giới hạn thì bảng mang tên người đó; lịch vào người nhà', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(412, 1400));
    await withClock(Clock.fixed(_now), () async {
      final state = await _state();
      addTearDown(state.dispose);
      await _product(state);
      await state.journal.setHouseholdEnabled(true);
      final id = await state.journal.addHouseholdMember(_mom);
      final member = (await state.journal.householdMembers()).single;
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      unawaited(_router(tester).push(AppRoutes.householdSlotFor(id), extra: member));
      await tester.pumpAndSettle();
      expect(find.text('Thêm giờ cho Mẹ'), findsOneWidget);
      await tester.tap(find.text('Canxi D3'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('slot-amount-0')), '2');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Lịch của Mẹ vượt giới hạn an toàn'), findsOneWidget);
      await tester.tap(find.text('Vẫn lưu'));
      await tester.pumpAndSettle();

      expect(await state.journal.schedulesOn(_today), isEmpty, reason: 'lịch của người nhà không vào lịch chủ máy');
      final own = await state.journal.forMember(id).schedulesOn(_today);
      expect([for (final s in own) (s.servings, s.setId)], [(2.0, member.setId)]);
    });
  });

  testWidgets(
    'Kho dùng chung: mỗi người một tab (dấu cảnh báo); thẻ Thời gian biểu mở lịch chỉ của người đó, các giờ liền nhau',
    (tester) async {
      usePhoneViewport(tester, size: const Size(412, 1400));
      await withClock(Clock.fixed(_now), () async {
        final state = await _state();
        addTearDown(state.dispose);
        final pid = await _product(state);
        await state.journal.setHouseholdEnabled(true);
        final mom = await state.journal.addHouseholdMember(const HouseholdMemberInput(name: 'Mẹ', color: 1));
        final dad = await state.journal.addHouseholdMember(
          HouseholdMemberInput(name: 'Bố', color: 2, profile: _mom.profile),
        );
        await state.journal.forMember(mom).addSchedule(pid, 480, 1, validFrom: _today);
        await state.journal.forMember(mom).addSchedule(pid, 1230, 1, validFrom: _today, weekdays: 0x15);
        // Lịch của Bố vượt giới hạn: tab có dấu cảnh báo.
        await state.journal.forMember(dad).addSchedule(pid, 600, 3, validFrom: _today);
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();

        final router = _router(tester);
        unawaited(router.push(AppRoutes.household));
        await tester.pumpAndSettle();
        // Mặc định tab người đầu tiên.
        final momTab = find.byKey(ValueKey('member-tab-$mom'));
        final dadTab = find.byKey(ValueKey('member-tab-$dad'));
        expect(tester.widget<PillChip>(momTab).selected, isTrue);
        expect(tester.widget<PillChip>(dadTab).dot, isTrue);
        expect(tester.widget<PillChip>(momTab).dot, isFalse);
        expect(_profileRow('Mẹ'), findsOneWidget);
        expect(_dose('08:00', 'Canxi D3', '1 viên'), findsOneWidget, reason: 'lịch sử uống của Mẹ');
        await expectA11yGuidelines(tester);

        // Đổi tab: lịch sử uống của Bố đã tải sẵn, hiện ngay ở khung hình đầu (không nháy).
        await tester.tap(dadTab);
        await tester.pump();
        expect(_dose('10:00', 'Canxi D3', '3 viên'), findsOneWidget);
        await tester.pumpAndSettle();
        expect(_profileRow('Bố'), findsOneWidget);
        expect(_profileRow('Mẹ'), findsNothing);
        expect(_dose('10:00', 'Canxi D3', '3 viên'), findsOneWidget);
        // Dòng cảnh báo nằm chung thẻ với dòng Thời gian biểu.
        final timetableCard = find.ancestor(
          of: find.byKey(const ValueKey('member-timetable-row')),
          matching: find.byType(GroupCard),
        );
        expect(
          find.descendant(of: timetableCard, matching: find.text('Lịch vượt giới hạn: Vitamin D')),
          findsOneWidget,
        );
        expect(find.byType(NoticeCard), findsNothing);

        await tester.tap(momTab);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('member-timetable-row')));
        await tester.pumpAndSettle();
        // Màn thời gian biểu: chỉ Mẹ, không có tab; một thẻ, giờ liền nhau.
        expect(find.byKey(ValueKey('member-tab-$dad')), findsNothing);
        expect(find.byType(GroupCard), findsOneWidget);
        final card = find.byType(GroupCard);
        for (final t in ['Thêm giờ cho Mẹ', '08:00', '20:30 · Thứ 2, 4, 6']) {
          expect(
            find.descendant(of: card, matching: find.text(t)),
            findsOneWidget,
            reason: t,
          );
        }
        expect(find.text('Mỗi ngày'), findsNothing, reason: 'không có tiêu đề nhóm giữa các giờ');
        expect(find.text('Thêm giờ cho Bố'), findsNothing);
        await expectA11yGuidelines(tester);

        router.pop();
        await tester.pumpAndSettle();
        unawaited(router.push(AppRoutes.householdTimetableOf(dad)));
        await tester.pumpAndSettle();
        expect(find.text('Thêm giờ cho Bố'), findsOneWidget);
        expect(find.textContaining('Lịch vượt giới hạn'), findsOneWidget);
      });
    },
  );

  testWidgets('Kho dùng chung: mở chọn sẵn tab; tab "+" mở Thêm người nhà, đủ 5 người thì không có; xóa người nhà', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(412, 1400));
    await withClock(Clock.fixed(_now), () async {
      final state = await _state();
      addTearDown(state.dispose);
      await state.journal.setHouseholdEnabled(true);
      final mom = await state.journal.addHouseholdMember(_mom);
      final dad = await state.journal.addHouseholdMember(const HouseholdMemberInput(name: 'Bố', color: 2));
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      final router = _router(tester);
      unawaited(router.push(AppRoutes.householdFor(member: dad)));
      // Hàng tab hiện ra rồi thì đứng yên khi phần dưới (lịch sử uống) tải xong: không xô xuống.
      final dadTab = find.byKey(ValueKey('member-tab-$dad'));
      for (var i = 0; i < 50 && dadTab.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final firstTop = tester.getTopLeft(dadTab).dy;
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(dadTab).dy, firstTop);
      expect(tester.widget<PillChip>(dadTab).selected, isTrue);
      expect(_profileRow('Bố'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('member-tab-add')));
      await tester.pumpAndSettle();
      expect(find.byType(MemberFormScreen), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();

      // Xóa người của tab đang chọn: về tab người đầu tiên.
      await tester.tap(find.byTooltip('Tùy chọn người nhà'));
      await tester.pumpAndSettle();
      // Mục xóa mang tên người của tab đang chọn.
      await tester.tap(find.text('Xóa Bố'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xóa'));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('member-tab-$dad')), findsNothing);
      expect(tester.widget<PillChip>(find.byKey(ValueKey('member-tab-$mom'))).selected, isTrue);

      for (final n in ['An', 'Bình', 'Chi', 'Dung']) {
        await state.journal.addHouseholdMember(HouseholdMemberInput(name: n, color: 3));
      }
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('member-tab-add')), findsNothing, reason: 'tối đa 5 người nhà');
    });
  });

  testWidgets('tab một người nhà: mặc định đã uống theo lịch; bỏ tích trả kho, Hoàn tác trừ lại; ngày trước', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(412, 1400));
    await withClock(Clock.fixed(_now), () async {
      final state = await _state();
      addTearDown(state.dispose);
      final pid = await _product(state);
      // Bật hôm qua, thêm người nhà sáng nay.
      await withClock(Clock.fixed(DateTime(2026, 12, 19, 7)), () async {
        await state.journal.setHouseholdEnabled(true);
      });
      final id = await withClock(Clock.fixed(DateTime(2026, 12, 20, 7)), () => state.journal.addHouseholdMember(_mom));
      await state.journal.forMember(id).addSchedule(pid, 480, 1, validFrom: '2026-12-19');
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      unawaited(_router(tester).push(AppRoutes.householdFor(member: id)));
      await tester.pumpAndSettle();
      expect(find.text('Nữ · 62 tuổi · Thận trọng'), findsOneWidget);
      expect(find.textContaining('Các mức trong app dành cho người khỏe mạnh'), findsOneWidget);
      // Người nhà thêm hôm nay: chỉ trừ từ hôm nay.
      expect(await _remaining(state, pid), 39);
      expect(_dose('08:00', 'Canxi D3', '1 viên'), findsOneWidget);
      // Cụm ‹ ngày › cùng hàng tiêu đề "Lịch sử uống", sát lề phải; nút cả ngày là dòng cuối thẻ lịch sử uống.
      final toggle = find.byKey(const ValueKey('member-day-toggle'));
      final next = find.byTooltip('Ngày sau');
      expect(tester.getCenter(find.text('Lịch sử uống')).dy, moreOrLessEquals(tester.getCenter(next).dy, epsilon: 1));
      expect(tester.getTopRight(next).dx, moreOrLessEquals(412 - AppSpacing.lg, epsilon: 1));
      final card = find.byKey(const ValueKey('member-history-card'));
      expect(find.descendant(of: card, matching: toggle), findsOneWidget);
      expect(tester.getTopLeft(toggle).dy, greaterThan(tester.getBottomLeft(find.byType(TimedCheckRow)).dy - 1));
      // Hồ sơ nằm ở dòng đầu thẻ trên cùng.
      expect(find.descendant(of: _profileRow('Mẹ'), matching: find.text('Nữ · 62 tuổi · Thận trọng')), findsOneWidget);
      await expectA11yGuidelines(tester);

      await tester.tap(_dose('08:00', 'Canxi D3', '1 viên'));
      await tester.pumpAndSettle();
      expect(find.text('Đã đánh dấu không uống · trả 1 viên Canxi D3 vào kho'), findsOneWidget);
      expect(await _remaining(state, pid), 40);
      // Không uống: ô không tích, không có dòng phụ "Không uống" (chữ đó chỉ còn ở nút cả ngày).
      expect(tester.widget<TimedCheckRow>(find.byType(TimedCheckRow)).value, isFalse);
      expect(find.descendant(of: find.byType(TimedCheckRow), matching: find.text('Không uống')), findsNothing);

      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect(await _remaining(state, pid), 39);

      expect(find.descendant(of: toggle, matching: find.text('Đánh dấu cả ngày: Không uống')), findsOneWidget);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text('Đã đánh dấu cả ngày không uống'), findsOneWidget);
      expect(await _remaining(state, pid), 40);
      expect(find.descendant(of: toggle, matching: find.text('Đánh dấu cả ngày: Đã uống')), findsOneWidget);
    });
  });

  testWidgets(
    'nút cả ngày lúc còn lần chưa tới giờ: báo số lần đã đổi và giờ còn giữ (rà soát luồng 21/12/2026, mục 7)',
    (tester) async {
      usePhoneViewport(tester, size: const Size(412, 1400));
      await withClock(Clock.fixed(DateTime(2026, 12, 20, 12)), () async {
        final state = await _state();
        addTearDown(state.dispose);
        final pid = await _product(state);
        await withClock(Clock.fixed(DateTime(2026, 12, 19, 7)), () async {
          await state.journal.setHouseholdEnabled(true);
        });
        final id = await withClock(
          Clock.fixed(DateTime(2026, 12, 20, 7)),
          () => state.journal.addHouseholdMember(_mom),
        );
        await state.journal.forMember(id).addSchedule(pid, 480, 1, validFrom: '2026-12-19');
        await state.journal.forMember(id).addSchedule(pid, 1200, 1, validFrom: '2026-12-19');
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();
        unawaited(_router(tester).push(AppRoutes.householdFor(member: id)));
        await tester.pumpAndSettle();
        expect(await _remaining(state, pid), 39, reason: 'chỉ lần 08:00 đã trừ');

        final toggle = find.byKey(const ValueKey('member-day-toggle'));
        expect(find.descendant(of: toggle, matching: find.text('Đánh dấu các lần đã qua: Không uống')), findsOneWidget);
        expect(find.textContaining('Đánh dấu cả ngày'), findsNothing);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(find.text('Đã bỏ 1 lần. Lịch 20:00 vẫn giữ nguyên.'), findsOneWidget);
        expect(find.descendant(of: toggle, matching: find.text('Đánh dấu các lần đã qua: Đã uống')), findsOneWidget);
        expect(find.textContaining('cả ngày không uống'), findsNothing);
        expect(await _remaining(state, pid), 40);

        // Hoàn tác chỉ đảo lần vừa đổi; lần 20:00 vẫn chưa tới giờ.
        await tester.tap(find.text('Hoàn tác'));
        await tester.pumpAndSettle();
        expect(await _remaining(state, pid), 39);
        final rows = tester.widgetList<TimedCheckRow>(find.byType(TimedCheckRow)).toList();
        expect([for (final r in rows) (r.time, r.value)], [('08:00', true), ('20:00', false)]);

        await tester.tap(toggle);
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(find.text('Đã đánh dấu 1 lần đã uống. Lịch 20:00 vẫn giữ nguyên.'), findsOneWidget);
      });
    },
  );

  testWidgets(
    'kho thiếu: chỉ trừ được 1 trong 2 viên thì bỏ tích báo trả 1 viên; lần không trừ được thì không báo trả',
    (tester) async {
      usePhoneViewport(tester, size: const Size(412, 1400));
      await withClock(Clock.fixed(_now), () async {
        final state = await _state();
        addTearDown(state.dispose);
        final pid = await state.createProductWithIngredientsAndBox(
          name: 'Magie',
          countUnit: CountUnit.tablet,
          unitsPerServing: 1,
          ingredients: const [],
          initialBoxRemaining: 1,
        );
        await withClock(Clock.fixed(DateTime(2026, 12, 20, 7)), () async {
          await state.journal.setHouseholdEnabled(true);
          final id = await state.journal.addHouseholdMember(_mom);
          await state.journal.forMember(id).addSchedule(pid, 480, 2, validFrom: _today);
          await state.journal.forMember(id).addSchedule(pid, 1200, 1, validFrom: _today);
        });
        final id = (await state.journal.householdMembers()).single.id;
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();
        unawaited(_router(tester).push(AppRoutes.householdFor(member: id)));
        await tester.pumpAndSettle();
        expect(await _remaining(state, pid), 0);

        await tester.tap(_dose('08:00', 'Magie', '2 viên'));
        await tester.pumpAndSettle();
        expect(find.text('Đã đánh dấu không uống · trả 1 viên Magie vào kho'), findsOneWidget);
        expect(await _remaining(state, pid), 1);

        await tester.tap(find.text('Hoàn tác'));
        await tester.pumpAndSettle();
        expect(await _remaining(state, pid), 0);
        // Lần 20:00 không trừ được viên nào (kho đã hết).
        await tester.tap(_dose('20:00', 'Magie', '1 viên'));
        await tester.pumpAndSettle();
        expect(find.text('Đã đánh dấu không uống'), findsOneWidget);
        expect(await _remaining(state, pid), 0);
        await tester.tap(_dose('20:00', 'Magie', '1 viên'));
        await tester.pumpAndSettle();
        expect(find.text('Đã đánh dấu đã uống · kho đã hết, không trừ được'), findsOneWidget);
      });
    },
  );

  testWidgets('sản phẩm chưa có hộp: lịch sử uống ghi "Chưa có hộp, không trừ được"', (tester) async {
    usePhoneViewport(tester, size: const Size(412, 1400));
    await withClock(Clock.fixed(_now), () async {
      final state = await _state();
      addTearDown(state.dispose);
      final pid = await state.journal.addProduct('Magie', CountUnit.tablet, 1);
      await withClock(Clock.fixed(DateTime(2026, 12, 20, 7)), () async {
        await state.journal.setHouseholdEnabled(true);
        final id = await state.journal.addHouseholdMember(_mom);
        await state.journal.forMember(id).addSchedule(pid, 480, 1, validFrom: _today);
      });
      final id = (await state.journal.householdMembers()).single.id;
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      unawaited(_router(tester).push(AppRoutes.householdFor(member: id)));
      await tester.pumpAndSettle();
      expect(find.textContaining('Chưa có hộp, không trừ được'), findsOneWidget);
      expect(find.textContaining('Kho đã hết'), findsNothing);

      await tester.tap(_dose('08:00', 'Magie', '1 viên'));
      await tester.pumpAndSettle();
      expect(find.text('Đã đánh dấu không uống'), findsOneWidget);
      await tester.tap(_dose('08:00', 'Magie', '1 viên'));
      await tester.pumpAndSettle();
      expect(find.text('Đã đánh dấu đã uống · chưa có hộp, không trừ được'), findsOneWidget);
    });
  });

  testWidgets('sửa tên sau 11 tháng: giữ mốc nhập tuổi, ngày trả lời thận trọng; tuổi vẫn tăng đúng hạn', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(412, 1400));
    await withClock(Clock.fixed(_now), () async {
      final state = await _state();
      addTearDown(state.dispose);
      await state.journal.setHouseholdEnabled(true);
      final id = await state.journal.addHouseholdMember(
        const HouseholdMemberInput(
          name: 'An',
          color: 2,
          profile: HouseholdMemberProfile(
            ageYears: 18,
            ageEnteredOn: '2026-01-20',
            sex: Sex.male,
            caution: false,
            cautionAnsweredOn: '2026-01-20',
          ),
        ),
      );
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      unawaited(_router(tester).push(AppRoutes.householdEdit(id)));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('member-name')), 'Anh An');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();

      final p = (await state.journal.householdMembers()).single.profile!;
      expect((p.ageYears, p.ageEnteredOn, p.cautionAnsweredOn), (18, '2026-01-20', '2026-01-20'));
      expect(p.ageAt(DateTime(2027, 1, 21)), 19);
    });
  });

  testWidgets('app mở qua giờ uống: tự trừ kho đúng giờ, lịch sử cùng số; về nền rồi mở lại không trừ thêm', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(412, 1400));
    var now = DateTime(2026, 12, 20, 7, 55);
    await withClock(Clock(() => now), () async {
      final state = await _state();
      addTearDown(state.dispose);
      final pid = await _product(state);
      await state.journal.setHouseholdEnabled(true);
      final id = await state.journal.addHouseholdMember(_mom);
      await state.journal.forMember(id).addSchedule(pid, 480, 1, validFrom: _today);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      unawaited(_router(tester).push(AppRoutes.household));
      await tester.pumpAndSettle();
      expect(await _remaining(state, pid), 40);
      expect(find.textContaining('Chưa tới giờ'), findsOneWidget);

      now = DateTime(2026, 12, 20, 8, 0, 1);
      await tester.pump(const Duration(minutes: 5, seconds: 1));
      await tester.pumpAndSettle();
      expect(await _remaining(state, pid), 39);
      expect(find.textContaining('Chưa tới giờ'), findsNothing);
      expect(tester.widget<TimedCheckRow>(find.byType(TimedCheckRow)).value, isTrue);

      for (final st in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        tester.binding.handleAppLifecycleStateChanged(st);
      }
      now = DateTime(2026, 12, 20, 9);
      for (final st in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(st);
      }
      await tester.pumpAndSettle();
      expect(await _remaining(state, pid), 39);
    });
  });

  group('qua ngày mới', () {
    Future<(AppBootstrap, int)> setUp(WidgetTester tester) async {
      final state = await _state();
      addTearDown(state.dispose);
      final pid = await _product(state);
      await withClock(Clock.fixed(DateTime(2026, 12, 20, 7)), () async {
        await state.journal.setHouseholdEnabled(true);
        final id = await state.journal.addHouseholdMember(_mom);
        await state.journal.forMember(id).addSchedule(pid, 480, 1, validFrom: _today);
      });
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();
      return (state, pid);
    }

    void background(WidgetTester tester) {
      for (final st in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        tester.binding.handleAppLifecycleStateChanged(st);
      }
    }

    void foreground(WidgetTester tester) {
      for (final st in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(st);
      }
    }

    testWidgets('màn Kho dùng chung mở qua 0 giờ: chưa tới giờ trước 08:00, đã uống sau 08:00, kho trừ một lần', (
      tester,
    ) async {
      usePhoneViewport(tester, size: const Size(412, 1400));
      var now = DateTime(2026, 12, 20, 20);
      await withClock(Clock(() => now), () async {
        final (state, pid) = await setUp(tester);
        unawaited(_router(tester).push(AppRoutes.household));
        await tester.pumpAndSettle();
        expect(find.textContaining('Chưa tới giờ'), findsNothing);
        expect(await _remaining(state, pid), 39);

        now = DateTime(2026, 12, 21, 0, 0, 1);
        await tester.pump(const Duration(hours: 4, seconds: 1));
        await tester.pumpAndSettle();
        expect(find.textContaining('Chưa tới giờ'), findsOneWidget);
        expect(await _remaining(state, pid), 39);

        now = DateTime(2026, 12, 21, 8, 0, 2);
        await tester.pump(const Duration(hours: 8, seconds: 1));
        await tester.pumpAndSettle();
        expect(find.textContaining('Chưa tới giờ'), findsNothing);
        expect(await _remaining(state, pid), 38);
      });
    });

    testWidgets('về nền qua đêm: mở lại 07:00 tab người nhà sang ngày mới; 08:00 trừ một lần', (tester) async {
      usePhoneViewport(tester, size: const Size(412, 1400));
      var now = DateTime(2026, 12, 20, 20);
      await withClock(Clock(() => now), () async {
        final (state, pid) = await setUp(tester);
        unawaited(_router(tester).push(AppRoutes.household));
        await tester.pumpAndSettle();
        expect(find.textContaining('Chưa tới giờ'), findsNothing);

        background(tester);
        now = DateTime(2026, 12, 21, 7);
        foreground(tester);
        await tester.pumpAndSettle();
        expect(find.textContaining('Chưa tới giờ'), findsOneWidget);

        background(tester);
        now = DateTime(2026, 12, 22, 7);
        foreground(tester);
        await tester.pumpAndSettle();
        expect(find.textContaining('Chưa tới giờ'), findsOneWidget, reason: 'đang xem hôm nay thì sang ngày mới');
        expect(await _remaining(state, pid), 38, reason: 'trừ bù đúng lần 08:00 ngày 21');

        now = DateTime(2026, 12, 22, 8, 0, 2);
        await tester.pump(const Duration(hours: 1, seconds: 1));
        await tester.pumpAndSettle();
        expect(await _remaining(state, pid), 37);
      });
    });
  });

  testWidgets('lối vào: tab Tôi có dòng, tab Bổ sung có dòng khi bật, Chi tiết sản phẩm có "Ai đang dùng"', (
    tester,
  ) async {
    usePhoneViewport(tester, size: const Size(412, 1600));
    await withClock(Clock.fixed(_now), () async {
      final state = await _state();
      addTearDown(state.dispose);
      final pid = await _product(state);
      await state.journal.setHouseholdEnabled(true);
      final id = await state.journal.addHouseholdMember(_mom);
      await state.journal.forMember(id).addSchedule(pid, 480, 1, validFrom: _today);
      await state.journal.addSchedule(pid, 480, 1, validFrom: _today);
      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      final router = _router(tester);
      await tester.tap(tabItem('Tôi'));
      await tester.pumpAndSettle();
      expect(find.text('Kho dùng chung'), findsOneWidget);
      expect(find.text('Tôi và 1 người nhà'), findsOneWidget);

      unawaited(router.push(AppRoutes.product(pid)));
      await tester.pumpAndSettle();
      expect(find.text('Ai đang dùng'), findsOneWidget);
      expect(find.text('Mẹ'), findsOneWidget);
      // Dòng "Bạn" cũng có ô biểu tượng như dòng người nhà, bố cục thẳng hàng.
      for (final name in ['Bạn', 'Mẹ']) {
        final row = find.ancestor(of: find.text(name), matching: find.byType(ListRow)).first;
        expect(find.descendant(of: row, matching: find.byType(IconBadge)), findsOneWidget);
      }
      expect(find.text('Ngày hết tính theo lịch của mọi người.'), findsOneWidget);

      // Chạm một người nhà: mở Kho dùng chung ở tab người đó.
      await tester.tap(find.text('Mẹ'));
      await tester.pumpAndSettle();
      expect(tester.widget<PillChip>(find.byKey(ValueKey('member-tab-$id'))).selected, isTrue);
      expect(_profileRow('Mẹ'), findsOneWidget);
    });
  });

  testWidgets(
    'tab Bổ sung: thẻ sản phẩm dùng chung ghi ai dùng bao nhiêu; lọc Dùng chung; màn Kho dùng chung không liệt kê sản phẩm',
    (tester) async {
      usePhoneViewport(tester, size: const Size(412, 1600));
      await withClock(Clock.fixed(_now), () async {
        final state = await _state();
        addTearDown(state.dispose);
        final pid = await _product(state);
        final own = await state.createProductWithIngredientsAndBox(
          name: 'Magie',
          countUnit: CountUnit.tablet,
          unitsPerServing: 1,
          ingredients: const [],
          initialBoxRemaining: 60,
        );
        await state.journal.setHouseholdEnabled(true);
        final id = await state.journal.addHouseholdMember(_mom);
        await state.journal.forMember(id).addSchedule(pid, 480, 2, validFrom: _today);
        await state.addSchedule(pid, 1200, 1, validFrom: _today);
        await state.addSchedule(own, 1200, 1, validFrom: _today);
        await pumpWholeWellApp(tester, state);
        await tester.pumpAndSettle();

        await tester.tap(tabItem('Bổ sung'));
        await tester.pumpAndSettle();
        expect(find.text('Mẹ 2 viên/ngày · Bạn 1 viên/ngày'), findsOneWidget);
        expect(find.text('Dùng chung (1)'), findsOneWidget);
        Finder card(String name) => find.ancestor(of: find.text(name), matching: find.byType(AppCard));
        expect(card('Magie'), findsOneWidget);
        await tester.ensureVisible(find.text('Dùng chung (1)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Dùng chung (1)'));
        await tester.pumpAndSettle();
        expect(card('Magie'), findsNothing);
        expect(card('Canxi D3'), findsOneWidget);

        unawaited(_router(tester).push(AppRoutes.household));
        await tester.pumpAndSettle();
        expect(find.textContaining('Sản phẩm dùng chung'), findsNothing);
        expect(find.textContaining('viên/ngày'), findsNothing);
      });
    },
  );
}

/// Một dòng lịch sử uống: giờ, tên sản phẩm, dòng phụ bắt đầu bằng lượng.
Finder _dose(String time, String name, String amount) => find.byWidgetPredicate(
  (w) => w is TimedCheckRow && w.time == time && w.title == name && (w.subtitle ?? '').startsWith(amount),
  description: '$time $name · $amount',
);

/// Dòng hồ sơ (dòng đầu thẻ trên cùng) ở tab của người nhà [name].
Finder _profileRow(String name) =>
    find.ancestor(of: find.text(name), matching: find.byKey(const ValueKey('member-profile-row')));
