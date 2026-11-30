// Màn Hôm nay không chờ thư viện món (chủ dự án duyệt 29/11/2026): khởi động xong trước khi thư viện mở xong; tìm
// món lúc thư viện còn đang mở thì chờ, không trả danh sách rỗng.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_library/food_library.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:wholewell/state/app_state.dart';

import '../helpers/pump_app.dart';

void main() {
  test('khởi động không chờ thư viện món; tìm món chờ thư viện mở xong', () async {
    final dir = Directory.systemTemp.createTempSync('wholewell_startup_');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final keys = FakeSecureKeyStore();
    DbOpener opener() =>
        DbOpener(files: DbFiles(dir), keys: keys, executorFactory: sameIsolateExecutor, retryDelay: Duration.zero);
    final created = await opener().createNew(
      const ConsentInput(contentVersion: mvpConsentVersion, ageYears: 30, caution: false),
    ) as Opened;
    await created.repository.saveProfile(
      const Profile(ageYears: 30, sex: Sex.male, heightCm: 170, weightKg: 65, activityLevel: ActivityLevel.active),
    );
    await created.repository.saveOnboardingStep(OnboardingStep.done);
    await created.repository.saveHideCalories(false);
    await created.repository.close();

    final gate = Completer<void>();
    final state = AppState(
      pack: testPack,
      opener: opener(),
      openFoodLibrary: () async {
        await gate.future;
        return FakeFoodLibraryRepository(const []);
      },
    );
    addTearDown(state.dispose);
    addTearDown(() async => state.session.repo?.close());

    await state.start();
    expect(state.stage, SessionStage.ready, reason: 'đã vào màn Hôm nay dù thư viện món chưa mở xong');
    expect(state.foodLibrary, isNull);

    var searched = false;
    final search = state.foodRepository.searchLibrary('pho').ok.then((r) {
      searched = true;
      return r;
    });
    await pumpEventQueue();
    expect(searched, isFalse, reason: 'tìm món chờ thư viện, không trả rỗng ngay');

    gate.complete();
    expect(await search, isEmpty);
    expect(state.foodLibrary, isNotNull);
  });
}
