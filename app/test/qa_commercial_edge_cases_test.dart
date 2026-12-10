import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/design_system/tokens.dart';
import 'package:wholewell/ui/food/widgets/food_portion_screen.dart';
import 'package:wholewell/data/services/barcode_service.dart';
import 'package:wholewell/config/bootstrap.dart';
import 'package:wholewell/ui/body_metrics_fields.dart';

import 'helpers/pump_app.dart';

class _SlowWorkoutRepo extends InMemoryJournalRepository {
  @override
  Future<int> addWorkout(DateTime startAt, WorkoutEntry w) async {
    await Future<void>.delayed(const Duration(milliseconds: 80));
    return super.addWorkout(startAt, w);
  }

  @override
  Future<DoseResult> recordDose(DoseInput d) async {
    await Future<void>.delayed(const Duration(milliseconds: 80));
    return super.recordDose(d);
  }
}

class _ThrowingBarcodeService extends FakeBarcodeService {
  @override
  Future<String?> scanOnce() async => throw StateError('scanner failure');

  @override
  Future<String?> detectFromImages(List<String> imagePaths) async => throw StateError('image decode failure');
}

class _ThrowingOcrService implements OcrService {
  @override
  Future<OcrImagePickResult> captureLabelImage() async => throw StateError('camera error');

  @override
  Future<OcrImagePickResult> pickLabelImageFromGallery() async => const OcrImagePickResult(paths: ['/fake/a.jpg']);

  @override
  Future<OcrLabelResult> recognizeLabelFromImage(String imagePath) async => throw StateError('ocr error');

  @override
  Future<OcrLabelResult> recognizeLabelFromImages(List<String> paths) async => throw StateError('ocr error');

  @override
  Future<void> openAppSettings() async {}

  @override
  Future<List<String>> retrieveLostImages() async => const [];

  @override
  Future<void> deleteImages(Iterable<String> paths) async {}

  @override
  Future<void> purgeTempImages() async {}

  @override
  Future<void> dispose() async {}
}

Future<AppBootstrap> _makeReadyState(
  ReferencePack pack, {
  JournalRepository? repo,
  FakeNotificationService? scheduler,
}) async {
  final state = testApp(pack: pack, repo: repo ?? InMemoryJournalRepository(), notifications: scheduler);
  await state.start();
  await state.completeFirstConsent(ageYears: 28, caution: false);
  await state.saveOnboardingBodyProfile(
    const Profile(ageYears: 28, sex: Sex.male, heightCm: 172, weightKg: 68, activityLevel: ActivityLevel.active),
  );
  return state;
}

/// Mọi trường gửi xuống phần Android cho một khung giờ nhắc (như `syncSchedules` dựng `PbReminderSlot`).
String _payload(ScheduledReminderSlot s) => [
  s.timeOfDayMinutes,
  for (final e in s.entries) (e.scheduleId, e.validFrom, e.validTo, e.name, e.weekdays),
].toString();

void main() {
  late ReferencePack pack;

  setUpAll(() {
    pack = ReferencePack.fromJsonString(File('assets/reference_pack.json').readAsStringSync());
  });

  group('QA thương mại hóa: Kiểm tra biên, NaN/Infinity, double-tap & bảo mật', () {
    test('BodyMeasureValidation từ chối NaN, Infinity, 0, âm và ngoài biên 1..300', () {
      for (final bad in ['', '   ', '0', '-10', 'NaN', 'Infinity', '-Infinity', '301', 'abc']) {
        expect(BodyMeasureValidation.validateHeight(bad).isValid, isFalse, reason: 'height "$bad"');
        expect(BodyMeasureValidation.validateWeight(bad).isValid, isFalse, reason: 'weight "$bad"');
      }
      expect(BodyMeasureValidation.validateHeight('172,5').isValid, isTrue);
      expect(BodyMeasureValidation.validateWeight('68.5').isValid, isTrue);
    });

    testWidgets('WaterLogScreen chặn NaN, Infinity, <= 0 và > 5000 ml', (tester) async {
      final state = await _makeReadyState(pack);
      addTearDown(state.dispose);

      await pumpApp(tester, state, testWaterLogScreen(state));

      // Chuyển sang nhập số tùy chỉnh bằng cách gõ vào ô text.
      final field = find.byType(TextField);
      for (final bad in ['NaN', 'Infinity', '0', '-50', '5001']) {
        await tester.enterText(field, bad);
        await tester.pump();
        await tester.tap(find.text('Lưu'));
        await tester.pump();
        expect(find.text('Nhập lượng nước từ 1 đến 5.000 ml.'), findsOneWidget, reason: 'bad="$bad"');
        expect(await state.todayWaters(), isEmpty);
      }
    });

    testWidgets('WorkoutLogScreen chống double-tap Lưu và chặn NaN/Infinity/0', (tester) async {
      final slowRepo = _SlowWorkoutRepo();
      final state = await _makeReadyState(pack, repo: slowRepo);
      addTearDown(state.dispose);

      await pumpApp(tester, state, testWorkoutLogScreen(state));

      // Chọn hoạt động đầu tiên.
      await tester.tap(find.byType(RadioRow<String>).first);
      await tester.pumpAndSettle();

      final minutesField = find.widgetWithText(TextField, 'Thời lượng');
      for (final bad in ['', 'NaN', 'Infinity', '0', '-15']) {
        await tester.enterText(minutesField, bad);
        await tester.pump();
        await tester.tap(find.text('Lưu'));
        await tester.pumpAndSettle();
        expect(find.text('Nhập số > 0'), findsOneWidget, reason: 'minutes="$bad" phải báo lỗi');
        expect(await state.todayWorkouts(), isEmpty);
      }

      // Nhập hợp lệ rồi tap Lưu liên tiếp 2 lần khi DB đang ghi chậm.
      await tester.enterText(minutesField, '45');
      await tester.pump();
      await tester.tap(find.text('Lưu'));
      await tester.pump();
      expect(find.text('Lưu'), findsNothing, reason: 'đang ghi: nút Lưu thành vòng quay, không bấm lần nữa được');
      await tester.pumpAndSettle();

      expect((await state.todayWorkouts()).length, 1);
      expect((await state.todayWorkouts()).single.minutes, 45);
    });

    testWidgets('FoodPortionScreen xóa trống hoặc nhập 0/NaN thì Lưu báo lỗi dưới ô, không lưu số cũ', (tester) async {
      final state = await _makeReadyState(pack);
      addTearDown(state.dispose);

      final custom = CustomFood(
        id: 1,
        name: 'Sữa tươi',
        portionUnit: 'ml',
        labelBasisQty: 100,
        labelBasisUnit: 'ml',
        createdAt: DateTime(2026, 11, 27),
        archived: false,
        lines: const [
          CustomFoodLine(nutrientId: 'energyKcal', labelAmount: 60, labelUnit: 'kcal', source: IntakeSource.food),
        ],
      );

      await pumpApp(
        tester,
        state,
        testPortionScreen(state, custom: custom, initialMeal: Meal.breakfast, initialAt: DateTime(2026, 11, 27, 7, 0)),
      );

      final qtyField = find.byType(TextField);
      for (final bad in ['', '0', '-5', 'NaN', 'Infinity']) {
        await tester.enterText(qtyField, bad);
        await tester.pump();
        await tester.tap(find.widgetWithText(TextButton, 'Lưu'));
        await tester.pumpAndSettle();
        expect(find.text('Nhập số > 0'), findsOneWidget, reason: 'qty="$bad" phải báo lỗi');
        expect(find.byType(FoodPortionScreen), findsOneWidget);
      }
      expect(await state.todayFoods(), isEmpty);
    });

    testWidgets('LabelFoodScreen từ chối NaN/Infinity/số âm trên các trường số', (tester) async {
      final state = await _makeReadyState(pack);
      addTearDown(state.dispose);

      await pumpApp(tester, state, testLabelFoodScreen(state, initialMeal: Meal.snack, initialName: 'Bánh thử'));

      final kcalField = find.widgetWithText(TextFormField, 'Năng lượng');
      await tester.enterText(kcalField, 'NaN');
      await tester.pump();
      await tester.tap(find.text('Lưu'));
      await tester.pump();
      expect(find.text('Nhập số ≥ 0'), findsOneWidget);
      expect(await state.todayFoods(), isEmpty);

      await tester.enterText(kcalField, 'Infinity');
      await tester.pump();
      await tester.tap(find.text('Lưu'));
      await tester.pump();
      expect(find.text('Nhập số ≥ 0'), findsOneWidget);
      expect(await state.todayFoods(), isEmpty);
    });

    test(
      'Gói dữ liệu + schedule slot bảo mật: payload nhắc giờ không mang tên chất; tên sản phẩm chỉ khi bật hiện tên',
      () async {
        final scheduler = FakeNotificationService();
        final state = await _makeReadyState(pack, scheduler: scheduler);
        addTearDown(state.dispose);

        final pid = await state.createProductWithIngredientsAndBox(
          name: 'Biochemical Secret Vitamin C 1000',
          countUnit: CountUnit.tablet,
          unitsPerServing: 1,
          ingredients: const [
            IngredientDraft(
              nutrientId: 'vitC',
              form: 'unknown',
              amountPerServing: 1000,
              unit: 'mg',
              labelAmount: 1000,
              labelUnit: 'mg',
              origin: IngredientOrigin.manual,
              confirmed: true,
            ),
          ],
          initialBoxRemaining: 30,
        );
        expect(pid, isNotNull);
        await state.addSchedule(pid, 7 * 60, 1.0, validFrom: dayKey(clock.now()));
        // Tắt hiện tên: payload không mang tên sản phẩm lẫn chất.
        await state.saveDayTimesSettings((await state.dayTimesSettings()).copyWith(reminderShowDetails: false));
        startTestCoordinator(state);
        await state.enableNotifications(consentVersion: 'notif-1');
        await pumpEventQueue();

        expect(scheduler.syncedSlots, hasLength(1));
        final hidden = _payload(scheduler.syncedSlots.single);
        expect(hidden, isNot(contains('Secret')));
        expect(hidden, isNot(contains('Vitamin')));
        expect(hidden, isNot(contains('1000')));

        // Bật hiện tên (mặc định): chỉ thêm tên sản phẩm, không có tên chất hay liều lượng.
        await state.saveDayTimesSettings((await state.dayTimesSettings()).copyWith(reminderShowDetails: true));
        await pumpEventQueue();
        final shown = _payload(scheduler.syncedSlots.single);
        expect(shown, contains('Biochemical Secret Vitamin C 1000'));
        expect(shown, isNot(contains('vitC')));
        expect(shown, isNot(contains('amount')));
      },
    );

    testWidgets('TodayDosesScreen chống double-tap Đã uống khi DB ghi chậm', (tester) async {
      final slowRepo = _SlowWorkoutRepo();
      final state = await _makeReadyState(pack, repo: slowRepo);
      addTearDown(state.dispose);

      final now = DateTime(2026, 11, 27, 8, 30);
      final pid = await state.createProductWithIngredientsAndBox(
        name: 'Vitamin D3',
        countUnit: CountUnit.tablet,
        unitsPerServing: 1,
        ingredients: const [
          IngredientDraft(
            nutrientId: 'vitD',
            form: 'unknown',
            amountPerServing: 25,
            unit: 'ug',
            labelAmount: 1000,
            labelUnit: 'IU',
            origin: IngredientOrigin.manual,
            confirmed: true,
          ),
        ],
        initialBoxRemaining: 30,
      );
      await state.addSchedule(pid, 8 * 60, 1, validFrom: dayKey(now));

      await pumpApp(tester, state, testTodayDosesScreen(state, now: now));

      await tester.tap(find.text('Đã uống'));
      await tester.pump();
      await tester.tap(find.text('Đã uống'), warnIfMissed: false);
      await tester.pumpAndSettle();

      final doses = await slowRepo.dosesBetween(dayKey(now), dayKey(now));
      expect(doses, hasLength(1));
    });

    testWidgets('ScanProductScreen nhả _busy khi quét ảnh/OCR ném ngoại lệ', (tester) async {
      final state = testApp(
        pack: pack,
        repo: InMemoryJournalRepository(),
        ocr: _ThrowingOcrService(),
        barcodeService: _ThrowingBarcodeService(),
      );
      await state.start();
      await state.completeFirstConsent(ageYears: 28, caution: false);
      await state.saveOnboardingBodyProfile(
        const Profile(ageYears: 28, sex: Sex.male, heightCm: 172, weightKg: 68, activityLevel: ActivityLevel.active),
      );
      addTearDown(state.dispose);

      await pumpApp(tester, state, testScanProductScreen(state));

      await tester.ensureVisible(find.text('Chụp ảnh nhãn (tên, thành phần)'));

      await tester.pumpAndSettle();

      await tester.tap(find.text('Chụp ảnh nhãn (tên, thành phần)'));
      await tester.pumpAndSettle();

      // Sau lỗi, thông báo lỗi hiển thị và nút không bị khóa kẹt.
      expect(find.text('Chưa chọn hoặc chụp được ảnh. Thử lại.'), findsOneWidget);
      final cameraRow = tester.widget<ListTile>(
        find.ancestor(of: find.text('Chụp ảnh nhãn (tên, thành phần)'), matching: find.byType(ListTile)),
      );
      expect(cameraRow.enabled, isTrue);

      // Thử chọn ảnh từ thư viện -> barcode scanner ném lỗi vẫn phục hồi trạng thái _busy.
      await tester.ensureVisible(find.text('Chọn ảnh từ thư viện'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chọn ảnh từ thư viện'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa chọn hoặc chụp được ảnh. Thử lại.'), findsOneWidget);
      final galleryRow = tester.widget<ListTile>(
        find.ancestor(of: find.text('Chọn ảnh từ thư viện'), matching: find.byType(ListTile)),
      );
      expect(galleryRow.enabled, isTrue);
    });
  });
}
