import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../body_metrics_fields.dart';
import '../../common/common_widgets.dart';
import '../view_models/profile_view_model.dart';
import 'wipe_data_dialog.dart';

/// Màn Hồ sơ (mở từ `Tôi -> Hồ sơ` hoặc nút `Sửa` ở dòng nhắc tuổi trên Hôm nay), route `/me/profile`.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.viewModel});

  final ProfileViewModel viewModel;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _ageCtl = TextEditingController();
  final _heightCtl = TextEditingController();
  final _weightCtl = TextEditingController();

  Sex _sex = Sex.female;
  ActivityLevel _level = ActivityLevel.lowActive;
  bool _caution = false;
  BodyMeasureValidation? _heightCheck;
  BodyMeasureValidation? _weightCheck;
  ProfileAgeIssue? _ageIssue;
  bool _inited = false;

  ProfileViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _vm.addListener(_prefill);
    _prefill();
  }

  /// Điền sẵn một lần, khi cache cài đặt đọc xong.
  void _prefill() {
    if (_inited || !_vm.loaded) return;
    _inited = true;
    _caution = _vm.caution;
    final p = _vm.profile;
    if (p == null) return;
    _ageCtl.text = '${p.ageYears}';
    _heightCtl.text = '${p.heightCm.round()}';
    _weightCtl.text = '${p.weightKg.round()}';
    _sex = p.sex;
    _level = p.activityLevel;
    _heightCheck = BodyMeasureValidation.validateHeight(_heightCtl.text);
    _weightCheck = BodyMeasureValidation.validateWeight(_weightCtl.text);
  }

  @override
  void dispose() {
    _vm.removeListener(_prefill);
    _ageCtl.dispose();
    _heightCtl.dispose();
    _weightCtl.dispose();
    super.dispose();
  }

  void _revalidateMeasures() {
    setState(() {
      _heightCheck = BodyMeasureValidation.validateHeight(_heightCtl.text);
      _weightCheck = BodyMeasureValidation.validateWeight(_weightCtl.text);
    });
  }

  Future<void> _save() async {
    final ageIssue = _vm.ageIssue(_ageCtl.text);
    final hc = BodyMeasureValidation.validateHeight(_heightCtl.text);
    final wc = BodyMeasureValidation.validateWeight(_weightCtl.text);
    setState(() {
      _ageIssue = ageIssue;
      _heightCheck = hc;
      _weightCheck = wc;
    });
    if (_vm.busy || ageIssue != null || !hc.isValid || !wc.isValid) return;

    final profile = Profile(
      ageYears: int.parse(_ageCtl.text.trim()),
      sex: _sex,
      heightCm: hc.value!,
      weightKg: wc.value!,
      activityLevel: _level,
    );
    final l10n = AppLocalizations.of(context);
    await _vm.save.execute((profile: profile, caution: _caution));
    if (!mounted) return;
    final ok = _vm.save.completed;
    _vm.save.clearResult();
    AppFeedback.showSnack(context, ok ? l10n.profileSaved : l10n.saveFailedSnack);
    if (ok) await Navigator.of(context).maybePop();
  }

  String? _ageText(AppLocalizations l10n) => switch (_ageIssue) {
    null => null,
    ProfileAgeIssue.invalid => l10n.profileAgeInvalid(_vm.minProfileAge),
    ProfileAgeIssue.tooYoung => l10n.profileAgeTooYoung(_vm.minProfileAge),
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_vm, _vm.save, _vm.wipeAll]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final busy = _vm.busy;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.meProfile)),
      body: !_vm.loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: _ageCtl,
                  enabled: !busy,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: l10n.onbAge, errorText: _ageText(l10n)),
                  onChanged: (_) => setState(() => _ageIssue = _vm.ageIssue(_ageCtl.text)),
                ),
                const SizedBox(height: 16),
                BodyMetricsFields(
                  sex: _sex,
                  onSexChanged: (s) => setState(() => _sex = s),
                  heightCtl: _heightCtl,
                  weightCtl: _weightCtl,
                  heightCheck: _heightCheck,
                  weightCheck: _weightCheck,
                  level: _level,
                  onLevelChanged: (l) => setState(() => _level = l),
                  onChanged: _revalidateMeasures,
                  enabled: !busy,
                  suggestedLevel: _vm.suggestedLevel,
                ),
                const SizedBox(height: 20),
                Text(l10n.onbCautionQuestion, style: t.bodyLarge),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(l10n.yesAction),
                      selected: _caution,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onSelected: busy ? null : (_) => setState(() => _caution = true),
                    ),
                    ChoiceChip(
                      label: Text(l10n.noAction),
                      selected: !_caution,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onSelected: busy ? null : (_) => setState(() => _caution = false),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: busy ? null : _save,
                  child: busy
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(l10n.saveAction),
                ),
                const SizedBox(height: 24),
                SurfaceCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.profilePregnancyNote),
                      const SizedBox(height: 8),
                      TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          foregroundColor: cs.error,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: busy
                            ? null
                            : () => confirmAndWipeAllData(context, driveEnabled: _vm.driveEnabled, wipe: _vm.wipeAll),
                        child: Text(l10n.wipeAllAction),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
