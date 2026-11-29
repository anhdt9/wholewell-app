/// Màn Thông tin sản phẩm mở từ luồng thêm sản phẩm chưa chuyển sang MVVM (chuyển ở PR 6.7b): tạo ViewModel từ
/// `AppState` và hủy khi màn rời cây. Xóa ở PR 6.9.
library;

import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/app_scope.dart';
import '../supplements/view_models/product_info_view_model.dart';
import '../supplements/widgets/product_info_screen.dart';

class LegacyProductInfoScreen extends StatefulWidget {
  const LegacyProductInfoScreen({
    super.key,
    this.initialIngredients = const [],
    this.initialBarcode,
    this.initialName,
    this.initialBoxRemaining,
    this.initialUnitsPerServing,
    this.initialCountUnit,
  });

  final List<IngredientDraft> initialIngredients;
  final String? initialBarcode;
  final String? initialName;
  final double? initialBoxRemaining;
  final double? initialUnitsPerServing;
  final CountUnit? initialCountUnit;

  @override
  State<LegacyProductInfoScreen> createState() => _LegacyProductInfoScreenState();
}

class _LegacyProductInfoScreenState extends State<LegacyProductInfoScreen> {
  ProductInfoViewModel? _vm;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _vm ??= ProductInfoViewModel(
      supplements: AppScope.of(context).supplementRepository,
      ingredients: widget.initialIngredients,
      initialBarcode: widget.initialBarcode,
      initialName: widget.initialName,
      initialBoxRemaining: widget.initialBoxRemaining,
      initialUnitsPerServing: widget.initialUnitsPerServing,
      initialCountUnit: widget.initialCountUnit,
    );
  }

  @override
  void dispose() {
    _vm?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ProductInfoScreen(viewModel: _vm!);
}
