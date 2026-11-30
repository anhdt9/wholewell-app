/// Màn Tìm trong thư viện thực phẩm bổ sung (NIH DSLD offline). Chọn một sản phẩm thì trả chi tiết của nó cho màn mở
/// nó; chọn "Chụp ảnh bảng thành phần" thì trả null.
library;

import 'package:app_core/app_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/common_widgets.dart';
import '../view_models/dsld_search_view_model.dart';

class DsldSearchScreen extends StatefulWidget {
  const DsldSearchScreen({super.key, required this.viewModel});

  final DsldSearchViewModel viewModel;

  @override
  State<DsldSearchScreen> createState() => _DsldSearchScreenState();
}

class _DsldSearchScreenState extends State<DsldSearchScreen> {
  final _ctrl = TextEditingController();

  DsldSearchViewModel get _vm => widget.viewModel;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _pick(DsldProductSummary item) async {
    await _vm.pick.execute(item.dsldId);
    if (!mounted) return;
    final detail = switch (_vm.pick.result) {
      Ok<DsldProductDetail?>(:final value) => value,
      _ => null,
    };
    if (detail != null) Navigator.of(context).pop(detail);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.dsldSearchTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _ctrl,
              autofocus: true,
              decoration: InputDecoration(prefixIcon: const Icon(LucideIcons.search), hintText: l10n.dsldSearchHint),
              onChanged: _vm.searchAsTyped,
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: Listenable.merge([_vm, _vm.pick]),
              builder: (context, _) => _results(context, l10n),
            ),
          ),
        ],
      ),
    );
  }

  Widget _results(BuildContext context, AppLocalizations l10n) {
    final vm = _vm;
    if (!vm.available) {
      return Center(
        child: Padding(padding: const EdgeInsets.all(24), child: Text(l10n.dsldUnavailable)),
      );
    }
    if (vm.searching || vm.pick.running) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            LoadingSkeletonBox(height: 56),
            SizedBox(height: AppSpacing.sm),
            LoadingSkeletonBox(height: 56),
            SizedBox(height: AppSpacing.sm),
            LoadingSkeletonBox(height: 56),
          ],
        ),
      );
    }
    if (!vm.searched) {
      return Center(
        child: Padding(padding: const EdgeInsets.all(24), child: Text(l10n.dsldSearchPrompt)),
      );
    }
    final results = vm.results;
    if (results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.dsldNoResults),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.dsldScanLabel)),
            ],
          ),
        ),
      );
    }
    return ListView.separated(
      itemCount: results.length + 1,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, i) {
        if (i == results.length) {
          return ListTile(
            title: Text(l10n.dsldNotFoundScan),
            trailing: const Icon(LucideIcons.camera),
            onTap: () => Navigator.of(context).pop(),
          );
        }
        final item = results[i];
        final sub = [
          if (item.brandName.isNotEmpty) item.brandName,
          if (item.servingSize.isNotEmpty) item.servingSize,
        ].join(' · ');
        return ListTile(
          title: Text(item.productName),
          subtitle: sub.isEmpty ? null : Text(sub),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () => _pick(item),
        );
      },
    );
  }
}
