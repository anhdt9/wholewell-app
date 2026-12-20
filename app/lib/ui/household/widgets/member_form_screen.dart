/// Màn Thêm người nhà, Sửa thông tin (thiết kế kho-dung-chung): nhập nhanh trên một màn.
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:go_router/go_router.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart' show householdMemberColors, maxHouseholdMemberName;
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../view_models/member_form_view_model.dart';
import 'household_widgets.dart';

class MemberFormScreen extends StatefulWidget {
  const MemberFormScreen({super.key, required this.viewModel});

  final MemberFormViewModel viewModel;

  @override
  State<MemberFormScreen> createState() => _MemberFormScreenState();
}

class _MemberFormScreenState extends State<MemberFormScreen> {
  late final TextEditingController _name;
  late final TextEditingController _age;
  final _ageFocus = FocusNode();
  bool _saving = false;
  bool _filled = false;

  MemberFormViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: _vm.name);
    _age = TextEditingController(text: _vm.ageText);
  }

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _ageFocus.dispose();
    super.dispose();
  }

  /// Điền ô chữ khi dữ liệu sửa vừa đọc xong.
  void _syncFields() {
    if (_filled || !_vm.loaded) return;
    _filled = true;
    if (_name.text != _vm.name) _name.text = _vm.name;
    if (_age.text != _vm.ageText) _age.text = _vm.ageText;
  }

  Future<void> _save() async {
    if (_saving || !_vm.validate()) return;
    setState(() => _saving = true);
    try {
      await _vm.save.execute();
      if (!mounted) return;
      final r = _vm.save.result;
      if (r is! Ok<int>) {
        setState(() => _saving = false);
        await showSaveFailedDialog(context);
        return;
      }
      if (_vm.isEdit) {
        Navigator.of(context).pop(true);
      } else {
        // Thêm xong: mở Thời gian biểu của người vừa thêm để đặt lịch ngay; quay lại là tab của người đó.
        unawaited(GoRouter.of(context).pushReplacement(AppRoutes.householdTimetableOf(r.value)));
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _vm;
    _syncFields();
    return FormDialog(
      title: vm.isEdit ? l10n.householdEditTitle : l10n.householdAddMember,
      onConfirm: _save,
      busy: _saving,
      hasChanges: () => !vm.isEdit && vm.hasChanges,
      body: vm.loadFailed
          ? ErrorState(message: l10n.loadFailed, actionLabel: l10n.retryAction, onAction: vm.retryLoad)
          : !vm.loaded
          ? const DelayedProgress()
          : _form(context, l10n),
    );
  }

  Widget _form(BuildContext context, AppLocalizations l10n) {
    final vm = _vm;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final shownName = vm.name.trim();
    String? err(MemberFormError e, String text) => vm.hasError(e) ? text : null;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  key: const ValueKey('member-name'),
                  controller: _name,
                  autofocus: !vm.isEdit,
                  maxLength: maxHouseholdMemberName,
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => _ageFocus.requestFocus(),
                  onChanged: vm.setName,
                  decoration: InputDecoration(
                    labelText: l10n.householdName,
                    counterText: '',
                    errorText:
                        err(MemberFormError.name, l10n.householdErrName) ??
                        err(MemberFormError.duplicate, l10n.householdErrDuplicate),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: TextField(
                  key: const ValueKey('member-age'),
                  controller: _age,
                  focusNode: _ageFocus,
                  keyboardType: TextInputType.number,
                  onChanged: vm.setAgeText,
                  decoration: InputDecoration(
                    labelText: l10n.householdAge,
                    errorText: err(MemberFormError.age, l10n.householdErrAge),
                    errorMaxLines: 3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          PillSegmented<Sex>(
            segments: [
              PillSegment(value: Sex.male, label: l10n.householdMale),
              PillSegment(value: Sex.female, label: l10n.householdFemale),
            ],
            selected: vm.sex,
            onChanged: vm.setSex,
          ),
          if (vm.hasError(MemberFormError.sex)) FieldErrorText(l10n.householdErrSex),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (var i = 0; i < householdMemberColors; i++)
                Semantics(
                  button: true,
                  selected: vm.color == i,
                  label: l10n.householdColor(i + 1),
                  excludeSemantics: true,
                  child: InkResponse(
                    onTap: () => vm.setColor(i),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xs),
                      child: IconBadge(
                        vm.color == i ? AppDuotone.checkCircle : AppDuotone.profile,
                        tone: memberTone(context, i),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (vm.sex == Sex.female) ...[
            const SizedBox(height: AppSpacing.lg),
            YesNoField(question: l10n.householdPregnant, value: vm.pregnant, onChanged: vm.setPregnant),
            if (vm.hasError(MemberFormError.pregnant)) FieldErrorText(l10n.householdErrChoice),
          ],
          if (vm.showNotChecked) ...[
            const SizedBox(height: AppSpacing.md),
            NoticeCard(message: l10n.householdNotChecked(shownName.isEmpty ? l10n.householdAddMember : shownName)),
          ] else if (vm.eligible || vm.age == null) ...[
            const SizedBox(height: AppSpacing.lg),
            YesNoField(question: l10n.householdCaution, value: vm.caution, onChanged: vm.setCaution),
            if (vm.hasError(MemberFormError.caution)) FieldErrorText(l10n.householdErrChoice),
          ],
          if (!vm.isEdit) ...[
            const SizedBox(height: AppSpacing.lg),
            CheckboxRow(
              title: shownName.isEmpty ? l10n.householdConsentNoName : l10n.householdConsent(shownName),
              value: vm.consent,
              onChanged: vm.setConsent,
              flush: true,
              isError: vm.hasError(MemberFormError.consent),
            ),
            if (vm.hasError(MemberFormError.consent)) FieldErrorText(l10n.householdErrConsent),
          ],
          const SizedBox(height: AppSpacing.md),
          Text(l10n.householdFormNote, style: muted),
        ],
      ),
    );
  }
}
