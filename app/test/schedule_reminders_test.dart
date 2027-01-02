import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/config/bootstrap.dart';

import 'helpers/pump_app.dart';

Future<AppBootstrap> _makeReadyState({required ReferencePack pack, FakeNotificationService? scheduler}) async {
  final repo = memoryJournalRepository();
  final state = testApp(pack: pack, repo: repo, notifications: scheduler);
  await state.start();
  await state.completeFirstConsent(ageYears: 30, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active),
  );
  return state;
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  testWidgets('Đặt lịch lần đầu -> Giờ trong ngày -> Bảng cảnh báo lịch -> Đồng ý Nhắc giờ -> Xóa lịch', (
    tester,
  ) async {
    final scheduler = FakeNotificationService();
    final state = await _makeReadyState(pack: pack, scheduler: scheduler);

    await state.createProductWithIngredientsAndBox(
      name: 'Magie Cao',
      countUnit: CountUnit.tablet,
      unitsPerServing: 1,
      ingredients: const [
        IngredientDraft(
          nutrientId: 'magnesium',
          form: 'unknown',
          amountPerServing: 400,
          unit: 'mg',
          labelAmount: 400,
          labelUnit: 'mg',
          origin: IngredientOrigin.manual,
          confirmed: true,
        ),
      ],
      initialBoxRemaining: 30,
    );

    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    await tester.tap(tabItem('Bổ sung'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Magie Cao'));
    await tester.pumpAndSettle();

    expect(find.text('Chưa có lịch uống'), findsOneWidget);
    // Chưa có lịch: nút ghim đáy cũng là "Đặt lịch" (đặc tả ux-thao-tac-2026-12-18, mục 3).
    await tester.tap(find.widgetWithText(FilledButton, 'Đặt lịch'));
    await tester.pumpAndSettle();

    // Lần đầu: qua Giờ trong ngày trước.
    expect(find.text('Giờ trong ngày'), findsOneWidget);
    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();

    // Sang Đặt lịch -> Lưu -> vượt UL 350 mg -> Bảng cảnh báo lịch.
    expect(find.text('Đặt lịch'), findsOneWidget);
    expect(find.text('Magie Cao'), findsOneWidget);
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();

    expect(find.text('Lịch này vượt giới hạn an toàn'), findsOneWidget);
    await tester.tap(find.text('Vẫn lưu'));
    await tester.pumpAndSettle();

    // Lần đầu: màn đồng ý Nhắc giờ (checkbox chưa đánh sẵn).
    expect(find.text('Nhắc giờ'), findsOneWidget);
    await tester.tap(find.text('Tôi đồng ý bật thông báo nhắc giờ trên máy này'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bật nhắc giờ'));
    await tester.pumpAndSettle();

    expect(scheduler.syncedSlots, hasLength(1));
    expect(await state.todaySchedules(), hasLength(1));

    // Sửa lịch vừa tạo -> Xóa lịch này.
    final schedTile = find.textContaining('Mỗi ngày 1 viên');
    expect(schedTile, findsOneWidget);
    await tester.tap(schedTile);
    await tester.pumpAndSettle();

    expect(find.text('Xóa lịch này'), findsOneWidget);
    await tester.tap(find.text('Xóa lịch này'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa lịch'));
    await tester.pumpAndSettle();

    expect(await state.todaySchedules(), isEmpty);
  });

  testWidgets('Xóa lịch đã đánh dấu hôm nay: báo từ ngày mai, dòng lịch còn đến hết hôm nay (lỗi 05/12/2026)', (
    tester,
  ) async {
    final state = await _makeReadyState(pack: pack);
    await state.saveDayTimesSettings(const DayTimesSettings(dayTimesConfirmed: true));
    await state.grantNotificationConsent('notif-1');
    final pid = await state.createProductWithIngredientsAndBox(
      name: 'Kẽm 15',
      countUnit: CountUnit.tablet,
      unitsPerServing: 1,
      ingredients: const [],
    );
    final today = dayKey(clock.now());
    // Lịch có từ hôm qua: lịch bắt đầu hôm nay rồi bỏ cùng ngày thì ghi "Chỉ hôm nay" (đặc tả planner, đợt 2).
    final sid = await state.addSchedule(
      pid,
      8 * 60,
      1,
      validFrom: dayKey(clock.now().subtract(const Duration(days: 1))),
    );
    await state.journal.skipOccurrence(OccurrenceRef(sid, today));

    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    await tester.tap(tabItem('Bổ sung'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kẽm 15'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mỗi ngày 1 viên lúc 08:00'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa lịch này'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa lịch'));
    await tester.pumpAndSettle();

    expect(find.text('Lịch kết thúc từ ngày mai.'), findsOneWidget);
    expect(find.text('Còn đến hết hôm nay'), findsOneWidget);
    expect(await state.todaySchedules(), hasLength(1));
    expect(await state.journal.schedulesOn(nextDay(today)), isEmpty);
  });

  testWidgets('Hôm nay hiện SafetyNote lưu ý lịch thu gọn được, TipCard Bạn có biết & công tắc Tôi -> Hiển thị', (
    tester,
  ) async {
    final state = await _makeReadyState(pack: pack);
    // Xác nhận sẵn Giờ trong ngày và bật đồng ý thông báo.
    await state.saveDayTimesSettings(const DayTimesSettings(dayTimesConfirmed: true));
    await state.grantNotificationConsent('notif-1');

    // Sản phẩm 1: Canxi carbonat 600 mg lúc 07:00 (cùng bữa sáng -> chỉ dính quy tắc 1: >500mg).
    // Sản phẩm 2: Vitamin D 25 µg -> đủ chất cho TipCard quy tắc 5 ("Chất béo trong bữa...").
    final caId = await state.createProductWithIngredientsAndBox(
      name: 'Canxi Carbonat 600',
      countUnit: CountUnit.tablet,
      unitsPerServing: 1,
      ingredients: const [
        IngredientDraft(
          nutrientId: 'calcium',
          form: 'calcium_carbonate',
          amountPerServing: 600,
          unit: 'mg',
          labelAmount: 1500,
          labelUnit: 'mg',
          isCompound: true,
          origin: IngredientOrigin.manual,
          confirmed: true,
        ),
      ],
      initialBoxRemaining: 20,
    );
    await state.createProductWithIngredientsAndBox(
      name: 'Vitamin D3',
      countUnit: CountUnit.softgel,
      unitsPerServing: 1,
      ingredients: const [
        IngredientDraft(
          nutrientId: 'vitD',
          form: 'unknown',
          amountPerServing: 25,
          unit: 'ug',
          labelAmount: 1000,
          labelUnit: 'iu',
          origin: IngredientOrigin.manual,
          confirmed: true,
        ),
      ],
      initialBoxRemaining: 20,
    );
    await state.addSchedule(caId, 420, 1, validFrom: dayKey(state.day));

    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();

    // Lưu ý lịch quy tắc 1 hiện trên Hôm nay; "Đã hiểu" thì ẩn hẳn thẻ (alerts-improve-1, mục D).
    expect(find.text('Canxi hấp thu tốt nhất khi mỗi lần không quá 500 mg.'), findsOneWidget);
    await tester.tap(find.text('Đã hiểu'));
    await tester.pumpAndSettle();
    expect(find.text('Canxi hấp thu tốt nhất khi mỗi lần không quá 500 mg.'), findsNothing);

    // TipCard "Bạn có biết" hiện vì không có cảnh báo vượt UL.
    await tester.scrollUntilVisible(find.text('Bạn có biết'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Bạn có biết'), findsOneWidget);

    // Bấm Xem nguồn › -> mở màn Nguồn số liệu.
    await tester.ensureVisible(find.text('Xem nguồn ›'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xem nguồn ›'));
    await tester.pumpAndSettle();
    expect(find.text('Nguồn số liệu'), findsOneWidget);
    await pageBack(tester);
    await tester.pumpAndSettle();

    // Sang Tôi -> Hiển thị tắt thẻ Bạn có biết. Đã cuộn xuống nên thanh tab đang ẩn: cuộn lên cho hiện lại.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 200));
    await tester.pumpAndSettle();
    await tester.tap(tabItem('Tôi'));
    await tester.pumpAndSettle();
    expect(find.text('Giờ trong ngày'), findsOneWidget);
    expect(find.text('Nhắc giờ'), findsOneWidget);
    await tester.tap(find.text('Hiển thị'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bạn có biết'));
    await tester.pumpAndSettle();
    await pageBack(tester);
    await tester.pumpAndSettle();

    await tester.tap(tabItem('Hôm nay'));
    await tester.pumpAndSettle();
    expect(find.text('Bạn có biết'), findsNothing);
  });

  testWidgets('Cold start từ nút Đã uống trên thông báo -> Sheet xác nhận -> Hỏi hộp hết hạn -> Báo UL', (
    tester,
  ) async {
    await withClock(Clock.fixed(DateTime(2026, 12, 19, 8, 5)), () async {
      final repo = memoryJournalRepository();
      final scheduler = FakeNotificationService(
        pendingAction: const NotificationAction(
          kind: NotificationActionKind.markTaken,
          timeOfDayMinutes: 480,
          scheduleIds: [4],
        ),
      );
      final state = testApp(pack: pack, repo: repo, notifications: scheduler);
      await state.start();
      await state.completeFirstConsent(ageYears: 30, caution: false);
      await state.saveOnboardingBodyProfile(
        const Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active),
      );

      // Sản phẩm chỉ còn hộp ĐÃ HẾT HẠN và vượt UL Magie (400 mg > 350 mg).
      final createdPid = await repo.addProduct('Magie Hết Hạn', CountUnit.tablet, 1);
      expect(createdPid, isPositive);
      await repo.saveProductIngredients(createdPid, const [
        IngredientDraft(
          nutrientId: 'magnesium',
          form: 'unknown',
          amountPerServing: 400,
          unit: 'mg',
          labelAmount: 400,
          labelUnit: 'mg',
          origin: IngredientOrigin.manual,
          confirmed: true,
        ),
      ]);
      await repo.addBox(createdPid, 10, expiryMonth: '2020-01');
      final sid = await repo.addSchedule(createdPid, 480, 1, validFrom: '2026-11-01');
      // Thông báo mang ngày của lần nhắc; không mang thì chạy test trước 08:00 sẽ tính cho hôm qua.
      scheduler.pendingAction = NotificationAction(
        kind: NotificationActionKind.markTaken,
        timeOfDayMinutes: 480,
        scheduleIds: [sid],
        day: dayKey(clock.now()),
      );

      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      // Sheet Xác nhận lần nhắc tự mở ngay khi vào app (cold start).
      expect(find.text('Đến giờ uống · 08:00'), findsOneWidget);
      await tester.tap(find.text('Ghi đã chọn (1)'));
      await tester.pumpAndSettle();

      // Hỏi Trừ vào hộp đã hết hạn?
      expect(find.text('Trừ vào hộp đã hết hạn?'), findsOneWidget);
      await tester.tap(find.text('Không trừ'));
      await tester.pumpAndSettle();

      // Ghi trong app, vượt giới hạn: hiện Bảng cảnh báo, không bắn thêm thông báo hệ thống; gỡ thông báo của giờ đó.
      expect(find.text('Vừa vượt giới hạn an toàn'), findsOneWidget);
      expect(scheduler.ulAlertCount, 0);
      expect(scheduler.canceledWindows, [480]);
    });
  });

  testWidgets('startOver, archiveProduct xóa/đồng bộ lịch nhắc và xem ngày hôm qua vẫn ghi đúng hôm nay', (
    tester,
  ) async {
    final scheduler = FakeNotificationService();
    final state = await _makeReadyState(pack: pack, scheduler: scheduler);
    await state.grantNotificationConsent('notif-1');
    await state.saveDayTimesSettings(const DayTimesSettings(dayTimesConfirmed: true));

    final pid = await state.createProductWithIngredientsAndBox(
      name: 'Kẽm 15',
      countUnit: CountUnit.tablet,
      unitsPerServing: 1,
      ingredients: const [
        IngredientDraft(
          nutrientId: 'zinc',
          form: 'unknown',
          amountPerServing: 15,
          unit: 'mg',
          labelAmount: 15,
          labelUnit: 'mg',
          origin: IngredientOrigin.manual,
          confirmed: true,
        ),
      ],
      initialBoxRemaining: 10,
    );
    await state.addSchedule(pid, 480, 1, validFrom: dayKey(clock.now()));
    // Lỗi 3: chuyển ngày đang xem về hôm qua, mở Bổ sung -> Lần uống hôm nay vẫn thấy lịch của hôm nay.
    await state.setDay(clock.now().subtract(const Duration(days: 1)));
    expect(await state.actualTodaySchedules(), hasLength(1));

    // AppCoordinator của app đồng bộ nhắc giờ theo lịch hôm nay thật.
    await pumpWholeWellApp(tester, state);
    await tester.pumpAndSettle();
    expect(scheduler.syncedSlots, hasLength(1));

    await tester.tap(tabItem('Bổ sung'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hôm nay (đã uống 0/1)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Kẽm 15'), findsOneWidget);

    // Lỗi 2: lưu trữ sản phẩm đồng bộ lại scheduler -> syncedSlots rỗng.
    await pageBack(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kẽm 15'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Lưu trữ sản phẩm'), 200, scrollable: find.byType(Scrollable).last);
    // Cuộn tới khi dòng nằm trọn trong thân màn, không bị nút ghim đáy che.
    await tester.ensureVisible(find.text('Lưu trữ sản phẩm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu trữ sản phẩm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu trữ'));
    await tester.pumpAndSettle();
    expect(scheduler.syncedSlots, isEmpty);

    // Lỗi 1: thêm lại lịch và gọi startOver() / withdrawConsentAndReset() -> xóa hết lịch nhắc Android.
    final pid2 = await state.createProductWithIngredientsAndBox(
      name: 'Vitamin C',
      countUnit: CountUnit.tablet,
      unitsPerServing: 1,
      ingredients: const [],
    );
    await state.addSchedule(pid2, 720, 1, validFrom: dayKey(clock.now()));
    await tester.pump();
    expect(scheduler.syncedSlots, hasLength(1));

    await state.withdrawConsentAndReset();
    expect(scheduler.syncedSlots, isEmpty);
  });
}
