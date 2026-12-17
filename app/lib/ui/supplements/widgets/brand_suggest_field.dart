/// Ô "Tên sản phẩm" có danh sách gợi ý tên hãng ngay dưới ô (thiết kế brand-suggest, duyệt 09/12/2026).
///
/// Hiện danh sách khi ô có tiêu điểm và ViewModel có hãng gợi ý. Danh sách nằm trên lớp phủ, rộng bằng ô, che tạm các ô
/// bên dưới (không đẩy bố cục), cao tối đa tới mép trên bàn phím rồi cuộn bên trong. Chạm ra ngoài, nhấn Back (lần đầu)
/// hoặc ô mất tiêu điểm thì đóng; chọn một hãng thì ô thành "{hãng} ", bàn phím vẫn mở.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../view_models/product_info_view_model.dart';

class BrandSuggestField extends StatefulWidget {
  const BrandSuggestField({
    super.key,
    required this.controller,
    required this.viewModel,
    required this.decoration,
    this.onChanged,
  });

  final TextEditingController controller;
  final ProductInfoViewModel viewModel;
  final InputDecoration decoration;

  /// Người dùng sửa chữ (gõ hoặc chọn hãng).
  final ValueChanged<String>? onChanged;

  @override
  State<BrandSuggestField> createState() => _BrandSuggestFieldState();
}

class _BrandSuggestFieldState extends State<BrandSuggestField> {
  final _focus = FocusNode();
  final _overlay = OverlayPortalController();

  ProductInfoViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
    _vm.addListener(_sync);
  }

  @override
  void didUpdateWidget(BrandSuggestField old) {
    super.didUpdateWidget(old);
    if (!identical(old.viewModel, widget.viewModel)) {
      old.viewModel.removeListener(_sync);
      widget.viewModel.addListener(_sync);
    }
  }

  @override
  void dispose() {
    _vm.removeListener(_sync);
    _focus
      ..removeListener(_onFocusChange)
      ..dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_focus.hasFocus) {
      _vm.nameFocused(widget.controller.text);
    } else {
      _vm.dismissBrandSuggestions();
    }
    _sync();
  }

  void _sync() {
    if (!mounted) return;
    final show = _focus.hasFocus && _vm.brandSuggestions.isNotEmpty;
    if (show && !_overlay.isShowing) {
      _overlay.show();
    } else if (!show && _overlay.isShowing) {
      _overlay.hide();
    }
  }

  void _choose(String brand) {
    final text = _vm.chooseBrand(brand);
    widget.controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    widget.onChanged?.call(text);
  }

  /// Back lần đầu chỉ đóng danh sách, không đóng màn (không hỏi "Bỏ thay đổi?").
  Future<bool> _onBack() async {
    if (!_overlay.isShowing) return false;
    _vm.dismissBrandSuggestions();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final Widget field = OverlayPortal.overlayChildLayoutBuilder(
      controller: _overlay,
      overlayChildBuilder: _buildOverlay,
      child: TextField(
        controller: widget.controller,
        focusNode: _focus,
        decoration: widget.decoration,
        onChanged: (text) {
          widget.onChanged?.call(text);
          _vm.nameChanged(text);
        },
        // Chạm ra ngoài ô và danh sách (danh sách cùng nhóm vùng chạm với ô): đóng danh sách, ô giữ tiêu điểm.
        onTapOutside: (_) => _vm.dismissBrandSuggestions(),
      ),
    );
    // Nút Back của hệ thống qua Router (app dùng go_router); không có Router (vd. test dựng màn riêng) thì bỏ qua.
    if (Router.maybeOf(context) == null) return field;
    return BackButtonListener(onBackButtonPressed: _onBack, child: field);
  }

  /// Danh sách ngay dưới ô, rộng bằng ô, cao tối đa tới mép trên bàn phím (cách tính như `RawAutocomplete`).
  Widget _buildOverlay(BuildContext context, OverlayChildLayoutInfo info) {
    if (info.childPaintTransform.determinant() == 0) return const SizedBox.shrink();
    final fieldSize = info.childSize;
    final toField = info.childPaintTransform.clone()..invert();
    final visible = MediaQuery.paddingOf(context)
        .deflateRect(MediaQuery.viewInsetsOf(context).deflateRect(Offset.zero & info.overlaySize));
    final visibleInField = MatrixUtils.transformRect(toField, visible);
    final maxHeight = math.max(visibleInField.bottom - fieldSize.height - AppSpacing.xs, kMinInteractiveDimension);
    final transform = info.childPaintTransform.clone()..translateByDouble(0, fieldSize.height + AppSpacing.xs, 0, 1);
    return Transform(
      transform: transform,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: fieldSize.width,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            // Cùng nhóm vùng chạm với ô: chạm vào danh sách không tính là chạm ra ngoài. Không nhận tiêu điểm để bàn
            // phím vẫn mở khi chọn.
            child: TextFieldTapRegion(
              child: ExcludeFocus(
                child: ListenableBuilder(
                  listenable: _vm,
                  builder: (context, _) => _BrandList(suggestions: _vm.brandSuggestions, onChoose: _choose),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandList extends StatelessWidget {
  const _BrandList({required this.suggestions, required this.onChoose});

  final List<BrandSuggestion> suggestions;
  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final ds = context.dsColors;
    return Material(
      color: ds.raised,
      // Góc vừa (12 dp) của thang hình dạng M3; viền mảnh như các mặt nổi khác của app.
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        side: BorderSide(color: ds.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        children: [
          for (final s in suggestions) _BrandRow(suggestion: s, onTap: () => onChoose(s.brand)),
          // Nguồn của gợi ý: chỉ là tên hãng có trong thư viện, không phải quảng cáo.
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.sm),
            child: Text(l10n.brandSuggestSource, style: theme.textTheme.bodySmall?.copyWith(color: ds.textSecondary)),
          ),
        ],
      ),
    );
  }
}

class _BrandRow extends StatelessWidget {
  const _BrandRow({required this.suggestion, required this.onTap});

  final BrandSuggestion suggestion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = suggestion;
    final end = math.min(s.brand.length, s.matchStart + s.matchLength);
    final start = math.min(s.matchStart, end);
    return Semantics(
      button: true,
      label: AppLocalizations.of(context).brandSuggestItemSemantics(s.brand),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSize.row),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              // Tên dài thì xuống dòng, không cắt (chữ lớn).
              child: Text.rich(
                TextSpan(
                  style: theme.textTheme.bodyLarge,
                  children: [
                    TextSpan(text: s.brand.substring(0, start)),
                    TextSpan(
                      text: s.brand.substring(start, end),
                      // Phần khớp chữ đang gõ: cùng cỡ, đậm 600.
                      style: theme.textTheme.titleSmall,
                    ),
                    TextSpan(text: s.brand.substring(end)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
