import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/diary/widgets/diary_screen.dart';
import 'package:wholewell/ui/me/widgets/profile_screen.dart';
import 'package:wholewell/ui/today/widgets/today_screen.dart';
import 'package:wholewell/ui/log/widgets/water_log_screen.dart';
import 'package:wholewell/ui/water/widgets/water_schedule_screen.dart';

import 'helpers/pump_app.dart';

const _cautionBanner =
    'Các mức trong app dành cho người khỏe mạnh. Với tình trạng của bạn, mức phù hợp có thể khác; hãy hỏi bác sĩ.';

/// Chờ (thời gian thật) tới khi [done] đúng, tối đa 5 giây: lần ghi chạy bất đồng bộ, chờ cố định thì chập chờn khi
/// máy bận.
Future<void> _until(Future<bool> Function() done) async {
  for (var i = 0; i < 250 && !await done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  final pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());

  Directory makeTempDir() {
    final dir = Directory.systemTemp.createTempSync('wholewell_v4_');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    return dir;
  }

  DbOpener makeOpener(Directory dir, FakeSecureKeyStore keys) =>
      DbOpener(files: DbFiles(dir), keys: keys, executorFactory: sameIsolateExecutor, retryDelay: Duration.zero);

  group('việc 4: điều kiện, đồng ý, khởi tạo CSDL và tiếp tục bước dở', () {
    testWidgets('không tạo CSDL/khóa trước khi đồng ý; <18/mang thai vào Chưa dùng được; nối lại 3/3 và vào Hôm nay', (
      tester,
    ) async {
      final dir = makeTempDir();
      final keys = FakeSecureKeyStore();
      final opener = makeOpener(dir, keys);
      final state = testAppWithOpener(opener, pack: pack);
      await tester.runAsync(state.start);
      addTearDown(() async {
        await state.journalDb.journal?.close();
        state.dispose();
      });

      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      // Chào mừng: có nút Bắt đầu và Khôi phục dữ liệu.
      expect(find.text('WholeWell'), findsOneWidget);
      expect(find.text('Khôi phục dữ liệu'), findsOneWidget);
      await tester.tap(find.text('Bắt đầu'));
      await tester.pumpAndSettle();

      // Điều kiện 1/3: Nam, tuổi 17 -> Chưa dùng được, không tạo tệp/khóa.
      expect(find.text('1/3'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '17');
      await tester.tap(find.text('Nam'));
      await tester.tap(find.text('Không'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();

      expect(find.textContaining('từ 18 tuổi'), findsOneWidget);
      expect(find.textContaining('mang thai'), findsNothing);
      expect(dir.listSync(), isEmpty);
      expect(keys.key, isNull);

      // Quay lại giữ nguyên câu trả lời cũ; sửa tuổi thành 35 để sang Đồng ý.
      await tester.tap(find.text('Quay lại'));
      await tester.pumpAndSettle();
      expect(find.text('17'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '35');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();

      // Màn Đồng ý 2/3: bấm Không đồng ý -> vẫn chưa có CSDL.
      expect(find.text('2/3'), findsOneWidget);
      expect(find.textContaining('xóa ở Tôi → Quyền riêng tư'), findsOneWidget);
      await tester.tap(find.text('Không đồng ý'));
      await tester.pumpAndSettle();
      expect(find.textContaining('App cần đồng ý này để tính toán'), findsOneWidget);
      await tester.tap(find.text('Xem lại'));
      await tester.pumpAndSettle();
      expect(dir.listSync(), isEmpty);
      expect(keys.key, isNull);

      // Đánh dấu đồng ý -> tạo CSDL với mvp-1 và sang 3/3.
      await tester.tap(find.byType(CheckboxRow));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('Đồng ý và tiếp tục'));
        await _until(() async => keys.key != null && state.journalDb.journal != null);
      });
      await tester.pumpAndSettle();

      expect(find.text('3/3'), findsOneWidget);
      expect(find.text('Xong'), findsOneWidget);
      // Giới tính đã chọn ở 1/3: lưu cùng đồng ý, 3/3 không hỏi lại.
      expect(find.byType(PillSegmented<Sex>), findsNothing);
      expect((await tester.runAsync(state.journalDb.journal!.loadConsentProfile))?.sex, Sex.male);
      expect(keys.key, isNotNull);
      expect(dir.listSync(), isNotEmpty);
      expect((await state.journalDb.journal!.latestHealthConsent())?.contentVersion, mvpConsentVersion);

      // Thoát ở 3/3 rồi mở lại: vào thẳng 3/3.
      await tester.runAsync(() => state.journalDb.journal!.close());
      final state2 = testAppWithOpener(opener, pack: pack);
      await tester.runAsync(state2.start);
      addTearDown(() async {
        await state2.journalDb.journal?.close();
        state2.dispose();
      });
      await pumpWholeWellApp(tester, state2);
      await tester.pumpAndSettle();
      expect(find.text('3/3'), findsOneWidget);
      expect(find.byType(PillSegmented<Sex>), findsNothing);

      // Nhập sai chiều cao (= 0) -> chặn; nhập 110 -> nhắc nhẹ nhưng bấm Xong vào thẳng Hôm nay (mặc định hiện số calo).
      await tester.enterText(find.widgetWithText(TextField, 'Chiều cao'), '0');
      await tester.enterText(find.widgetWithText(TextField, 'Cân nặng'), '55');
      await tester.pumpAndSettle();
      expect(find.text('Nhập chiều cao hợp lệ (1–300 cm).'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextField, 'Chiều cao'), '110');
      await tester.pumpAndSettle();
      expect(find.text('Kiểm tra lại chiều cao.'), findsOneWidget);
      final lowActive = find.widgetWithText(RadioRow<ActivityLevel>, 'Vận động nhẹ');
      await tester.ensureVisible(lowActive);
      await tester.pumpAndSettle();
      await tester.tap(lowActive);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('Xong'));
        await _until(() async => await state2.journalDb.journal!.loadOnboardingStep() == OnboardingStep.done);
      });
      await tester.pumpAndSettle();

      expect(find.byType(TodayScreen), findsOneWidget);
      expect((await tester.runAsync(state2.profile))?.sex, Sex.male);
      expect(await tester.runAsync(state2.hideCalories), isFalse);
      await scrollToTodayEnergy(tester);
      expect(find.text('Năng lượng'), findsOneWidget);

      // Mở Tôi -> Hiển thị -> tắt Hiện số calo (ẩn), rồi bật lại.
      await revealTabBar(tester);
      await tester.tap(tabItem('Tôi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hiển thị'));
      await tester.pumpAndSettle();
      // CSDL thật: chờ lần ghi qua SettingsRepository và lần nạp lại của DiaryController bằng thời gian thật.
      await tester.runAsync(() async {
        await tester.tap(find.widgetWithText(SwitchRow, 'Hiện số calo'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(await tester.runAsync(state2.hideCalories), isTrue);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(tabItem('Hôm nay'));
      await tester.pumpAndSettle();
      expect(find.text('Năng lượng'), findsNothing);

      await tester.tap(tabItem('Tôi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hiển thị'));
      await tester.pumpAndSettle();
      // CSDL thật: chờ lần ghi qua SettingsRepository và lần nạp lại của DiaryController bằng thời gian thật.
      await tester.runAsync(() async {
        await tester.tap(find.widgetWithText(SwitchRow, 'Hiện số calo'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(tabItem('Hôm nay'));
      await tester.pumpAndSettle();
      expect(find.text('Năng lượng'), findsOneWidget);
    });
  });

  group('việc 4: nâng cấp khung-tam-0', () {
    Future<DbOpener> seedKhungTam(Directory dir, FakeSecureKeyStore keys) async {
      final opener = makeOpener(dir, keys);
      final res = await opener.createNew(
        const ConsentInput(contentVersion: khungTamConsentVersion, ageYears: 35, caution: false),
      );
      final repo = (res as Opened).repository;
      await repo.saveProfile(const Profile(ageYears: 35, sex: Sex.female, heightCm: 160, weightKg: 55));
      await repo.saveHideCalories(false);
      await repo.saveOnboardingStep(OnboardingStep.done);
      await repo.addFood(
        FoodEntryInput(
          at: clock.now(),
          meal: Meal.lunch,
          name: 'Phở bò cũ',
          portionUnit: 'bát',
          portionQty: 1,
          addedSugarKnown: true,
          packVersion: pack.version,
          lines: const [
            IntakeLine(nutrientId: 'energyKcal', source: IntakeSource.food, amounts: {'energyKcal': 420}),
          ],
        ),
      );
      await repo.close();
      return opener;
    }

    testWidgets('khung-tam-0 hỏi lại Điều kiện + Đồng ý, giữ món cũ và bật chế độ thận trọng', (tester) async {
      final dir = makeTempDir();
      final keys = FakeSecureKeyStore();
      final opener = await tester.runAsync(() => seedKhungTam(dir, keys));
      final state = testAppWithOpener(opener!, pack: pack);
      await tester.runAsync(state.start);
      addTearDown(() async {
        await state.journalDb.journal?.close();
        state.dispose();
      });

      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      expect(find.text('Xác nhận điều kiện'), findsOneWidget);
      expect(find.text('35'), findsOneWidget);
      // Giới tính trong hồ sơ cũ được điền sẵn.
      expect(tester.widget<PillSegmented<Sex>>(find.byType(PillSegmented<Sex>)).selected, Sex.female);
      // Chọn Không mang thai, Có bệnh mạn tính -> Đồng ý.
      await tester.tap(find.text('Không').first);
      await tester.tap(find.text('Có').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();

      expect(find.text('Xác nhận đồng ý'), findsOneWidget);
      await tester.tap(find.byType(CheckboxRow));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('Đồng ý và tiếp tục'));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pumpAndSettle();

      expect(find.byType(TodayScreen), findsOneWidget);
      expect(await tester.runAsync(state.caution), isTrue);
      expect(find.text(_cautionBanner), findsOneWidget);
      await scrollToTodayEnergy(tester);
      expect(find.text('Mức calo tham chiếu'), findsOneWidget);
      expect(find.textContaining('Mức calo tham chiếu là mức giữ cân'), findsOneWidget);
      expect((await tester.runAsync(state.todayFoods))!.map((f) => f.name), ['Phở bò cũ']);
    });

    testWidgets('khung-tam-0 chọn đang mang thai -> Chưa dùng được có nút Xóa toàn bộ dữ liệu', (tester) async {
      final dir = makeTempDir();
      final keys = FakeSecureKeyStore();
      final opener = await tester.runAsync(() => seedKhungTam(dir, keys));
      final state = testAppWithOpener(opener!, pack: pack);
      await tester.runAsync(state.start);
      addTearDown(() async {
        await state.journalDb.journal?.close();
        state.dispose();
      });

      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Có').first);
      await tester.tap(find.text('Không').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Xóa toàn bộ dữ liệu'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'XÓA'), 'XÓA');
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('Xóa toàn bộ'));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pumpAndSettle();

      expect(find.text('WholeWell'), findsOneWidget);
      expect(dir.listSync(), isEmpty);
      expect(keys.key, isNull);
    });
  });

  group('việc 4: thận trọng, tự tăng tuổi và nước', () {
    testWidgets('CautionLabels đổi đầy đủ chuỗi (kể cả người 18 tuổi) và tắt/bật ở Hồ sơ', (tester) async {
      final repo = memoryJournalRepository(
        consent: const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 18, sex: Sex.male, caution: true),
      );
      await repo.saveProfile(const Profile(ageYears: 18, sex: Sex.female, heightCm: 160, weightKg: 52));
      await repo.saveHideCalories(false);
      await repo.saveOnboardingStep(OnboardingStep.done);

      final state = testApp(pack: pack, repo: repo);
      await state.start();
      addTearDown(state.dispose);

      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      expect(find.text(_cautionBanner), findsOneWidget);
      // Thẻ năng lượng nằm dưới danh sách vitamin: cuộn tới trước khi đọc.
      await scrollToTodayEnergy(tester);
      await tester.ensureVisible(find.text('Chưa có mức calo tham chiếu cho người 18 tuổi.', skipOffstage: false));
      await tester.pumpAndSettle();
      expect(find.text('Chưa có mức calo tham chiếu cho người 18 tuổi.'), findsOneWidget);

      // Mở Tôi -> Hồ sơ -> tắt câu thận trọng -> Lưu -> Hôm nay cập nhật ngay.
      await revealTabBar(tester);
      await tester.tap(tabItem('Tôi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hồ sơ'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Không'));
      await tester.tap(find.text('Không'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Lưu'));
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      await tester.tap(tabItem('Hôm nay'));
      await tester.pumpAndSettle();

      expect(find.text(_cautionBanner), findsNothing);
      await tester.ensureVisible(find.text('Chưa có mục tiêu calo cho người 18 tuổi.', skipOffstage: false));
      await tester.pumpAndSettle();
      expect(find.text('Chưa có mục tiêu calo cho người 18 tuổi.'), findsOneWidget);
    });

    testWidgets('tự tăng tuổi chạy khi start(), không chạy trước đó, xóa nhắc khi bấm Sửa/Lưu', (tester) async {
      final oldAnchor = dayKey(clock.now().subtract(const Duration(days: 380)));
      final repo = memoryJournalRepository(ageEnteredOn: oldAnchor);
      await repo.saveProfile(const Profile(ageYears: 35, sex: Sex.male, heightCm: 170, weightKg: 65));
      await repo.saveHideCalories(false);
      await repo.saveOnboardingStep(OnboardingStep.done);

      final state = testApp(pack: pack, repo: repo);
      // Chưa mở phiên thì chưa tự tăng tuổi; chỉ start() / quay lại tiền cảnh khi ready mới chạy.
      expect(await repo.loadAgeBumpedNotice(), isNull);
      expect((await state.profile())?.ageYears, 35);

      await state.start();
      addTearDown(state.dispose);

      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      expect(find.text('Tuổi trong hồ sơ đã được cập nhật thành 36.'), findsOneWidget);
      await tester.tap(find.text('Sửa'));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
      await closeDialog(tester);
      await tester.pumpAndSettle();
      expect(find.text('Tuổi trong hồ sơ đã được cập nhật thành 36.'), findsNothing);
    });

    testWidgets('nước: chạm thẻ Nước mở thời gian biểu, Bảng Ghi, ghi cho ngày cũ, lọc/sửa/xóa ở Nhật ký', (
      tester,
    ) async {
      final repo = memoryJournalRepository();
      await repo.saveProfile(const Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65));
      await repo.saveHideCalories(false);
      await repo.saveOnboardingStep(OnboardingStep.done);

      final state = testApp(pack: pack, repo: repo);
      await state.start();
      addTearDown(state.dispose);

      await pumpWholeWellApp(tester, state);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Chưa ghi'), 300, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      expect(find.text('Chưa ghi'), findsOneWidget);
      expect(find.textContaining('+200'), findsNothing, reason: 'không còn nút nước nhanh');

      // Chạm thẻ Nước -> thời gian biểu uống nước (đặc tả water-schedule, chủ dự án duyệt 10/12/2026) -> quay lại.
      await tester.tap(find.text('Chưa ghi'));
      await tester.pumpAndSettle();
      expect(find.byType(WaterScheduleScreen), findsOneWidget);
      expect(find.byType(WaterLogScreen), findsNothing);
      Navigator.of(tester.element(find.byType(WaterScheduleScreen))).pop();
      await tester.pumpAndSettle();

      // Ghi nước có chọn giờ: Bảng Ghi -> Nước -> 200 ml -> Lưu.
      await tester.tap(find.byTooltip('Ghi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nước').last);
      await tester.pumpAndSettle();
      expect(find.byType(WaterLogScreen), findsOneWidget);
      await tester.tap(find.widgetWithText(PillChip, '200'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('200 ml', skipOffstage: false));
      await tester.pumpAndSettle();
      expect(find.text('200 ml'), findsOneWidget);

      // Mở Bảng Ghi -> Nước -> kiểm lỗi 6000 ml -> chọn 150 ml -> Lưu.
      await tester.tap(find.byTooltip('Ghi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nước').last);
      await tester.pumpAndSettle();
      expect(find.byType(WaterLogScreen), findsOneWidget);

      await tester.enterText(find.byType(TextField), '6000');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Nhập lượng nước từ 1 đến 5.000 ml.'), findsOneWidget);

      await tester.tap(find.widgetWithText(PillChip, '150'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();

      // WaterLogScreen đã pop, quay về TodayScreen – cuộn vào viewport nếu cần.
      await tester.ensureVisible(find.text('350 ml', skipOffstage: false));
      await tester.pumpAndSettle();
      expect(find.text('350 ml'), findsOneWidget);

      // Hôm qua: thẻ Nước không chạm được (ui-fixes-batch-2, mục 2); ghi qua nút nổi "Sửa" -> Nước -> 150 ml -> Lưu.
      final yesterday = clock.now().subtract(const Duration(days: 1));
      await state.setDay(yesterday);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Chưa ghi', skipOffstage: false));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chưa ghi'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(WaterLogScreen), findsNothing);
      expect(find.byType(WaterScheduleScreen), findsNothing, reason: 'ngày cũ: thẻ Nước không chạm được');
      expect(find.byTooltip('Ghi'), findsNothing);
      await tester.tap(find.byTooltip('Ghi bù'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nước').last);
      await tester.pumpAndSettle();
      expect(find.byType(WaterLogScreen), findsOneWidget);
      await tester.tap(find.widgetWithText(PillChip, '150'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      final yWaters = await repo.waterOn(dayKey(yesterday));
      expect(yWaters.single.ml, 150);

      // Mở Nhật ký ngày -> lọc Nước -> chạm sửa thành 350 ml -> xóa.
      await openDiaryDay(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(DiaryScreen), matching: find.text('Nước')).first);
      await tester.pumpAndSettle();
      expect(find.text('Nước  150 ml (1 lần)'), findsOneWidget);

      await tester.tap(find.text('150 ml').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '350');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Nước  350 ml (1 lần)'), findsOneWidget);

      await tester.tap(find.text('350 ml').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xóa khỏi nhật ký'));
      await tester.pumpAndSettle();
      expect(find.text('Đã xóa 350 ml nước'), findsOneWidget, reason: 'không hỏi, có Hoàn tác (T2)');
      expect(find.text('Chưa ghi nước trong ngày này.'), findsOneWidget);
    });
  });
}
