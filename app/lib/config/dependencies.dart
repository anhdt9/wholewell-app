/// Lắp phụ thuộc ở gốc app bằng `provider` (ADR 0003, refactor-plan 3.2): service → repository. Router và
/// `AppCoordinator` thêm ở PR 5c, 5d.
///
/// `provider` chỉ để lắp phụ thuộc: builder của route đọc bằng `context.read()` rồi truyền vào ViewModel; không dùng
/// `context.watch` hay `Consumer` (widget nghe ViewModel bằng `ListenableBuilder`). Tới PR 6.9, service và repository
/// do `AppState` tạo và hủy, nên ở đây gắn bằng `.value` (provider không hủy chúng). ViewModel thì luôn tạo bằng
/// `ChangeNotifierProvider(create:)`, không dùng `.value`.
library;

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../data/repositories/journal_day_repository.dart';
import '../data/repositories/schedule_repository.dart';
import '../data/repositories/supplement_repository.dart';
import '../data/repositories/custom_food_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/session_repository.dart';
import '../data/repositories/viewed_day_repository.dart';
import '../data/services/journal_db_service.dart';

class AppDependencies extends StatelessWidget {
  const AppDependencies({
    super.key,
    required this.journalDb,
    required this.sessionRepository,
    required this.viewedDay,
    required this.journalDayRepository,
    required this.scheduleRepository,
    required this.supplementRepository,
    required this.customFoodRepository,
    required this.settingsRepository,
    required this.child,
  });

  final JournalDbService journalDb;
  final SessionRepository sessionRepository;
  final ViewedDayRepository viewedDay;
  final JournalDayRepository journalDayRepository;
  final ScheduleRepository scheduleRepository;
  final SupplementRepository supplementRepository;
  final CustomFoodRepository customFoodRepository;
  final SettingsRepository settingsRepository;
  final Widget child;

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      Provider<JournalDbService>.value(value: journalDb),
      ListenableProvider<SessionRepository>.value(value: sessionRepository),
      ListenableProvider<ViewedDayRepository>.value(value: viewedDay),
      Provider<JournalDayRepository>.value(value: journalDayRepository),
      Provider<ScheduleRepository>.value(value: scheduleRepository),
      Provider<SupplementRepository>.value(value: supplementRepository),
      Provider<CustomFoodRepository>.value(value: customFoodRepository),
      Provider<SettingsRepository>.value(value: settingsRepository),
    ],
    child: child,
  );
}
