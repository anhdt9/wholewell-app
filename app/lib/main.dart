import 'dart:async';
import 'dart:convert';
import 'dart:io' show File;

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/journal_db.dart';
import 'package:path_provider/path_provider.dart';

import 'config/app_locale.dart';
import 'config/dependencies.dart';
import 'l10n/app_localizations.dart';
import 'data/services/library_isolates.dart';
import 'platform/android_db_key_store.dart';
import 'routing/app_router.dart';
import 'platform/google_drive_backup.dart';
import 'platform/bundled_db_asset_store.dart';
import 'platform/perf_probe.dart';
import 'state/app_scope.dart';
import 'state/app_state.dart';
import 'ui/design_system/tokens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  PerfProbe.start();
  final pack = ReferencePack.fromJsonString(await rootBundle.loadString('assets/reference_pack.json'));
  final manifest = jsonDecode(await rootBundle.loadString('assets/food_library_manifest.json')) as Map<String, dynamic>;
  final dsldManifest =
      jsonDecode(await rootBundle.loadString('assets/dsld_library_manifest.json')) as Map<String, dynamic>;
  final AppState state;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    // Android: filesDir (không vào sao lưu tự động, xem AndroidManifest).
    final dir = await getApplicationSupportDirectory();
    final libVersion = manifest['libraryVersion'] as String;
    final libSha = manifest['sha256'] as String;
    final dsldVersion = dsldManifest['libraryVersion'] as String;
    final dsldSha = dsldManifest['dbSha256'] as String;
    const serverClientId = String.fromEnvironment(
      'GOOGLE_SERVER_CLIENT_ID',
      defaultValue: '387812227388-frfaonnafq9mrct4pcr12pau2vpbpli5.apps.googleusercontent.com',
    );
    final googleAuth = GoogleSignInAuth(serverClientId: serverClientId.isEmpty ? null : serverClientId);
    final pendingDeleteStore = FileDrivePendingDeleteStore(File('${dir.path}/drive_pending_delete.json'));
    state = AppState(
      pack: pack,
      opener: DbOpener(files: DbFiles(dir), keys: const AndroidDbKeyStore()),
      openFoodLibrary: () => IsolateFoodLibraryRepository.open(
        store: BundledDbAssetStore.foodLibrary(supportDir: dir),
        libraryVersion: libVersion,
        expectedSha256: libSha,
      ),
      openDsldLibrary: () => IsolateDsldLibraryRepository.open(
        store: BundledDbAssetStore.dsldLibrary(supportDir: dir),
        libraryVersion: dsldVersion,
        expectedSha256: dsldSha,
      ),
      notificationScheduler: AndroidNotificationScheduler(),
      googleAuth: googleAuth,
      driveBackupProvider: GoogleDriveBackupProvider(auth: googleAuth),
      drivePendingDeleteStore: pendingDeleteStore,
    );
  } else {
    // iOS (Keychain, Application Support) làm khi có bản iOS.
    state = AppState.unsupportedPlatform(pack: pack);
  }
  PerfProbe.mark('run_app');
  runApp(WholeWellApp(state: state));
  unawaited(state.start());
}

class WholeWellApp extends StatefulWidget {
  final AppState state;
  const WholeWellApp({super.key, required this.state});

  @override
  State<WholeWellApp> createState() => _WholeWellAppState();
}

class _WholeWellAppState extends State<WholeWellApp> {
  late final AppLifecycleListener _lifecycle;
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final _navKey = GlobalKey<NavigatorState>();
  late GoRouter _router = _buildRouter();

  GoRouter _buildRouter() => buildAppRouter(session: widget.state.sessionRepository, navigatorKey: _navKey);

  @override
  void initState() {
    super.initState();
    // Máy đang khóa: đọc lại khóa khi app trở lại; đã mở thì kiểm tự tăng tuổi & ngày đang xem.
    _lifecycle = AppLifecycleListener(
      onPause: () => widget.state.onAppBackgrounded(),
      onHide: () {
        PerfProbe.dumpFrameStats('to_background');
        widget.state.onAppBackgrounded();
      },
      onResume: () {
        final atRoot = !(_navKey.currentState?.canPop() ?? false);
        unawaited(widget.state.onAppResume(atRootScreen: atRoot));
      },
    );
    widget.state.addListener(_onState);
  }

  void _onState() {
    final s = widget.state;
    final ctx = _messenger.currentContext;
    if (ctx == null) return;
    final l10n = AppLocalizations.of(ctx);
    if (s.saveFailed) {
      s.clearSaveFailed();
      _messenger.currentState?.showSnackBar(SnackBar(content: Text(l10n.saveFailedSnack)));
    }
    if (s.readFailed) {
      s.clearReadFailed();
      _messenger.currentState?.showSnackBar(
        SnackBar(
          content: Text(l10n.readFailedSnack),
          action: SnackBarAction(label: l10n.retryAction, onPressed: s.reload),
        ),
      );
    }
  }

  @override
  void didUpdateWidget(WholeWellApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.state, widget.state)) return;
    // App thật không đổi `AppState`; test dựng lại app với trạng thái khác.
    oldWidget.state.removeListener(_onState);
    widget.state.addListener(_onState);
    _router.dispose();
    _router = _buildRouter();
  }

  @override
  void dispose() {
    widget.state.removeListener(_onState);
    _lifecycle.dispose();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return AppDependencies(
      journalDb: state.journalDb,
      sessionRepository: state.sessionRepository,
      viewedDay: state.viewedDay,
      journalDayRepository: state.journalDayRepository,
      scheduleRepository: state.scheduleRepository,
      supplementRepository: state.supplementRepository,
      customFoodRepository: state.customFoodRepository,
      settingsRepository: state.settingsRepository,
      child: AppScope(
        state: state,
        child: MaterialApp.router(
          title: 'WholeWell',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: _messenger,
          theme: buildWholeWellTheme(Brightness.light),
          darkTheme: buildWholeWellTheme(Brightness.dark),
          locale: appLocale,
          supportedLocales: appSupportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          routerConfig: _router,
        ),
      ),
    );
  }
}
