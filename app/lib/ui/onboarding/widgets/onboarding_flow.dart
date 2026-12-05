import 'package:app_core/app_core.dart';
import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/pending_delete_outcome.dart';
import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/pending_drive_delete_card.dart';
import '../../common/restore_source_picker.dart';
import '../../common/wipe_confirm_dialog.dart';
import '../view_models/onboarding_view_model.dart';
import 'consent_view.dart';
import 'eligibility_view.dart';
import 'not_eligible_view.dart';
import 'welcome_view.dart';

/// Luồng lần đầu trước khi có CSDL (`Chào mừng` -> `Điều kiện` -> `Chưa dùng được` / `Đồng ý`), route `/welcome`.
class OnboardingFlow extends StatelessWidget {
  const OnboardingFlow({super.key, required this.viewModel});

  final OnboardingViewModel viewModel;

  @override
  Widget build(BuildContext context) => _ConsentFlow(viewModel: viewModel);
}

/// Luồng nâng cấp bắt buộc cho CSDL có `khung-tam-0`, route `/upgrade-consent` (ViewModel có `upgrade: true`).
class UpgradeConsentFlow extends StatelessWidget {
  const UpgradeConsentFlow({super.key, required this.viewModel});

  final OnboardingViewModel viewModel;

  @override
  Widget build(BuildContext context) => _ConsentFlow(viewModel: viewModel);
}

enum _Step { welcome, eligibility, notEligible, consent }

class _ConsentFlow extends StatefulWidget {
  const _ConsentFlow({required this.viewModel});

  final OnboardingViewModel viewModel;

  @override
  State<_ConsentFlow> createState() => _ConsentFlowState();
}

class _ConsentFlowState extends State<_ConsentFlow> {
  late _Step _step = _vm.upgrade ? _Step.eligibility : _Step.welcome;
  final _ageCtl = TextEditingController();
  Sex? _sex;

  /// Giữ khi đổi giới tính qua lại; chỉ được xét khi đang chọn Nữ.
  bool? _pregnantOrLactating;
  bool? _caution;
  bool _agreed = false;
  bool _busy = false;
  bool _prefilled = false;
  bool _ageInvalid = false;
  bool _submitFailed = false;

  OnboardingViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _vm.addListener(_prefill);
    _prefill();
  }

  /// Nâng cấp: điền sẵn tuổi và giới tính đã khai một lần, khi cache cài đặt đọc xong.
  void _prefill() {
    if (!_vm.upgrade || _prefilled || !_vm.settingsLoaded) return;
    _prefilled = true;
    final age = _vm.consentAgeYears;
    setState(() {
      if (age != null && _ageCtl.text.isEmpty) _ageCtl.text = '$age';
      _sex ??= _vm.knownSex;
    });
  }

  @override
  void dispose() {
    _vm.removeListener(_prefill);
    _ageCtl.dispose();
    super.dispose();
  }

  void _toConsent() => setState(() {
    _agreed = false;
    _submitFailed = false;
    _step = _Step.consent;
  });

  Future<void> _confirm() async {
    final age = OnboardingViewModel.parseAge(_ageCtl.text);
    final sex = _sex;
    final caution = _caution;
    if (age == null || sex == null || caution == null || !_agreed) return;
    setState(() {
      _busy = true;
      _submitFailed = false;
    });
    await _vm.submitConsent.execute((ageYears: age, sex: sex, caution: caution));
    if (!mounted) return;
    setState(() {
      _busy = false;
      _submitFailed = !_vm.submitConsent.completed;
    });
  }

  Future<void> _wipeOldData() async {
    final confirmed = await showWipeConfirmDialog(context);
    if (!confirmed || !mounted) return;
    setState(() {
      _busy = true;
      _submitFailed = false;
    });
    await _vm.wipeAll.execute();
    if (mounted) setState(() => _busy = false);
  }

  /// Không đồng ý: lần đầu thì về Chào mừng; nâng cấp thì hỏi rút đồng ý và xóa dữ liệu cũ.
  Future<void> _decline() async {
    final l10n = AppLocalizations.of(context);
    final chosen = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        content: Text(l10n.onbDeclineBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.onbDeclineStay)),
          TextButton(
            style: _vm.upgrade ? TextButton.styleFrom(foregroundColor: Theme.of(ctx).colorScheme.error) : null,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(_vm.upgrade ? l10n.onbWithdrawAndWipe : l10n.onbGoWelcome),
          ),
        ],
      ),
    );
    if (chosen != true || !mounted) return;
    if (_vm.upgrade) {
      await _wipeOldData();
    } else {
      setState(() {
        _agreed = false;
        _submitFailed = false;
        _step = _Step.welcome;
      });
    }
  }

  Future<PendingDeleteOutcome> _retryPendingDelete() async {
    await _vm.resolvePendingDriveDelete.execute(true);
    return switch (_vm.resolvePendingDriveDelete.result) {
      Ok<PendingDeleteOutcome>(:final value) => value,
      _ => PendingDeleteOutcome.failed,
    };
  }

  Future<PendingDeleteOutcome> _confirmPendingDelete(bool confirm) async {
    await _vm.confirmPendingDriveDelete.execute(confirm);
    return switch (_vm.confirmPendingDriveDelete.result) {
      Ok<PendingDeleteOutcome>(:final value) => value,
      _ => PendingDeleteOutcome.failed,
    };
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Nút Quay lại lùi từng bước; ở bước đầu (Chào mừng, hoặc Điều kiện khi nâng cấp) thì thoát app như mặc định
    // (đặc tả audit-ux-2026-12, mục B).
    canPop: _previousStep == null,
    onPopInvokedWithResult: (didPop, _) {
      final previous = _previousStep;
      if (didPop || previous == null || _busy) return;
      setState(() => _step = previous);
    },
    child: ListenableBuilder(listenable: _vm, builder: (context, _) => _buildStep(context)),
  );

  /// Bước trước của [_step] khi bấm Quay lại; null khi đang ở bước đầu.
  _Step? get _previousStep => switch (_step) {
    _Step.welcome => null,
    _Step.eligibility => _vm.upgrade ? null : _Step.welcome,
    _Step.notEligible || _Step.consent => _Step.eligibility,
  };

  Widget _buildStep(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final upgrade = _vm.upgrade;
    switch (_step) {
      case _Step.welcome:
        return WelcomeView(
          onStart: () => setState(() => _step = _Step.eligibility),
          onRestore: _vm.canRestore ? () => showRestoreSourcePicker(context, base: AppRoutes.welcome) : null,
          pendingDeleteCard: _vm.pendingDriveDelete
              ? PendingDriveDeleteCard(
                  needsReauth: _vm.pendingDriveDeleteNeedsReauth,
                  wrongAccount: _vm.pendingDriveDeleteWrongAccount,
                  onRetry: _retryPendingDelete,
                  onConfirm: _confirmPendingDelete,
                  onDismiss: () => _vm.resolvePendingDriveDelete.execute(false),
                )
              : null,
        );
      case _Step.eligibility:
        final age = OnboardingViewModel.parseAge(_ageCtl.text);
        final sex = _sex;
        final asksPregnancy = OnboardingViewModel.asksPregnancy(sex);
        final canContinue =
            age != null && sex != null && (!asksPregnancy || _pregnantOrLactating != null) && _caution != null;
        return EligibilityView(
          stepLabel: upgrade ? null : l10n.onbStep(1, 3),
          title: upgrade ? l10n.onbEligibilityTitle : null,
          onBack: upgrade ? null : () => setState(() => _step = _Step.welcome),
          ageCtl: _ageCtl,
          ageError: _ageInvalid ? l10n.onbAgeInvalid : null,
          onAgeChanged: (v) => setState(() => _ageInvalid = OnboardingViewModel.ageTextInvalid(v)),
          sex: sex,
          onSexChanged: (v) => setState(() => _sex = v),
          askPregnancy: asksPregnancy,
          pregnantOrLactating: _pregnantOrLactating,
          onPregnantChanged: (v) => setState(() => _pregnantOrLactating = v),
          caution: _caution,
          onCautionChanged: (v) => setState(() => _caution = v),
          onContinue: !canContinue
              ? null
              : () => _vm.isEligible(ageYears: age, sex: sex, pregnantOrLactating: _pregnantOrLactating)
                    ? _toConsent()
                    : setState(() => _step = _Step.notEligible),
        );
      case _Step.notEligible:
        return NotEligibleView(
          isUpgrade: upgrade,
          busy: upgrade && _busy,
          mentionPregnancy: OnboardingViewModel.asksPregnancy(_sex),
          onBack: () => setState(() => _step = _Step.eligibility),
          onWipeAll: upgrade ? _wipeOldData : null,
        );
      case _Step.consent:
        return ConsentView(
          stepLabel: upgrade ? null : l10n.onbStep(2, 3),
          title: upgrade ? l10n.onbConsentTitle : null,
          onBack: () => setState(() => _step = _Step.eligibility),
          agreed: _agreed,
          onAgreedChanged: (v) => setState(() => _agreed = v),
          busy: _busy,
          errorText: _submitFailed ? l10n.saveFailedSnack : null,
          onAccept: _agreed ? _confirm : null,
          onDecline: _decline,
        );
    }
  }
}
