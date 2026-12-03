import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../core/date_time_format.dart';
import '../../design_system/tokens.dart';
import '../view_models/me_view_model.dart';
import 'display_settings_screen.dart';
import 'me_group_card.dart';
import '../../core/push_once.dart';

/// Tab Tôi: 4 nhóm thẻ (`Hồ sơ & Lịch sinh hoạt`, `Nhắc giờ & Hiển thị`, `Sao lưu`, `Quyền riêng tư & Nguồn`).
class MeScreen extends StatefulWidget {
  const MeScreen({super.key, required this.viewModel});

  final MeViewModel viewModel;

  @override
  State<MeScreen> createState() => _MeScreenState();
}

class _MeScreenState extends State<MeScreen> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.activate();
  }

  static String _mealSummary(AppLocalizations l10n, DayTimesSettings s) {
    final parts = <String>[
      if (s.hasBreakfast) l10n.meMealBreakfast(formatMinutesHhMm(s.breakfast)),
      if (s.hasLunch) l10n.meMealLunch(formatMinutesHhMm(s.lunch)),
      if (s.hasDinner) l10n.meMealDinner(formatMinutesHhMm(s.dinner)),
    ];
    return parts.isEmpty ? l10n.meMealSnacksOnly : parts.join(' · ');
  }

  static String _profileSummary(AppLocalizations l10n, Profile? p) {
    if (p == null) return l10n.meProfileEmpty;
    final h = p.heightCm.round();
    final w = p.weightKg.round();
    return p.sex == Sex.female
        ? l10n.meProfileSummaryFemale(p.ageYears, h, w)
        : l10n.meProfileSummaryMale(p.ageYears, h, w);
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    void push(String location) => context.pushOnce<void>(location);
    void pushScreen(Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        // Lần sao lưu gần nhất của cả tệp và Drive (đặc tả audit-decisions-2026-12, T1).
        final backup = vm.backupStatus;
        final lastBackup = backup.lastAt;
        return ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xl),
          children: [
            MeGroupCard(
              header: l10n.meGroupProfile,
              textTheme: t,
              cs: cs,
              items: [
                MeItem(
                  icon: LucideIcons.user,
                  title: l10n.meProfile,
                  subtitle: _profileSummary(l10n, vm.profile),
                  onTap: () => push(AppRoutes.profile),
                ),
                MeItem(
                  icon: LucideIcons.clock,
                  title: l10n.meDayTimes,
                  subtitle: _mealSummary(l10n, vm.dayTimes),
                  onTap: () => push(AppRoutes.dayTimes),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            MeGroupCard(
              header: l10n.meGroupReminders,
              textTheme: t,
              cs: cs,
              items: [
                MeItem(
                  icon: LucideIcons.bell,
                  title: l10n.meReminders,
                  subtitle: vm.notificationsEnabled ? l10n.meRemindersOn : l10n.meRemindersOff,
                  onTap: () => push(AppRoutes.reminders),
                ),
                MeItem(
                  icon: LucideIcons.eye,
                  title: l10n.meDisplay,
                  subtitle: vm.hideCalories ? l10n.meCaloriesHidden : l10n.meCaloriesShown,
                  onTap: () => pushScreen(DisplaySettingsScreen(viewModel: vm)),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            MeGroupCard(
              header: l10n.meGroupBackup,
              textTheme: t,
              cs: cs,
              items: [
                MeItem(
                  icon: LucideIcons.databaseBackup,
                  title: l10n.meBackup,
                  subtitle: lastBackup == null
                      ? l10n.meBackupNone
                      : l10n.meBackupLastAt(
                          fmtBackupDateTime(lastBackup),
                          backup.place == BackupPlace.drive ? l10n.meBackupPlaceDrive : l10n.meBackupPlaceFile,
                        ),
                  subtitleWarning: backup.shouldRemind,
                  onTap: () => context.pushOnce<void>(AppRoutes.backup),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            MeGroupCard(
              header: l10n.meGroupPrivacy,
              textTheme: t,
              cs: cs,
              items: [
                MeItem(icon: LucideIcons.lock, title: l10n.mePrivacy, onTap: () => push(AppRoutes.privacy)),
                MeItem(icon: LucideIcons.bookOpen, title: l10n.meSources, onTap: () => push(AppRoutes.sources())),
              ],
            ),
          ],
        );
      },
    );
  }
}
