/// ViewModel của màn Thông tin sản phẩm (PR 6.7a): kiểm ô nhập, thêm sản phẩm (kèm thành phần đã xác nhận và hộp đang
/// mở) hoặc sửa thông tin sản phẩm đang có.
library;

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/supplement_repository.dart';
import '../../../domain/expiry_month.dart';

enum ProductInfoError { nameRequired, servingsInvalid, boxRemainingNegative, expiryInvalid, boxRemainingMissing }

/// Chữ trong các ô của màn.
typedef ProductInfoInput = ({
  String name,
  String barcode,
  CountUnit countUnit,
  String unitsPerServing,
  String boxRemaining,
  String boxExpiry,
});

class ProductInfoViewModel extends ChangeNotifier {
  ProductInfoViewModel({
    required SupplementRepository supplements,
    this.editing,
    this.ingredients = const [],
    this.initialName,
    this.initialBarcode,
    this.initialBoxRemaining,
    this.initialUnitsPerServing,
    this.initialCountUnit,
    this.servingNeedsInput = false,
  }) : _supplements = supplements {
    save = Command1(_save);
  }

  final SupplementRepository _supplements;

  /// Sản phẩm đang sửa; null khi thêm mới.
  final Product? editing;

  /// Thành phần đã xác nhận, lưu cùng sản phẩm mới.
  final List<IngredientDraft> ingredients;
  final String? initialName;
  final String? initialBarcode;
  final double? initialBoxRemaining;
  final double? initialUnitsPerServing;
  final CountUnit? initialCountUnit;

  /// Nhãn ghi khẩu phần theo thìa, không ghi số gam: ô số đơn vị để trống, người dùng tự nhập.
  final bool servingNeedsInput;

  /// Lưu; kết quả là mã sản phẩm mới, null khi sửa.
  late final Command1<int?, ProductInfoInput> save;

  bool get isEdit => editing != null;

  static double? _parse(String raw) {
    final v = double.tryParse(raw.trim().replaceAll(',', '.'));
    return v == null || !v.isFinite ? null : v;
  }

  /// Lỗi đầu tiên của ô nhập; null khi hợp lệ.
  ProductInfoError? validate(ProductInfoInput input) {
    if (input.name.trim().isEmpty) return ProductInfoError.nameRequired;
    final ups = _parse(input.unitsPerServing);
    if (ups == null || ups <= 0) return ProductInfoError.servingsInvalid;
    if (!isEdit) {
      final hasRemaining = input.boxRemaining.trim().isNotEmpty;
      if (hasRemaining) {
        final rem = _parse(input.boxRemaining);
        if (rem == null || rem < 0) return ProductInfoError.boxRemainingNegative;
      }
      final expiry = parseExpiryMmYyyy(input.boxExpiry);
      if (!expiry.ok) return ProductInfoError.expiryInvalid;
      // Hạn dùng gắn với hộp: không có số còn lại thì không lưu được hạn (rà soát UX 04/12/2026, mục 6).
      if (!hasRemaining && expiry.yyyyMm != null) return ProductInfoError.boxRemainingMissing;
    }
    return null;
  }

  Future<Result<int?>> _save(ProductInfoInput input) async {
    final error = validate(input);
    if (error != null) return Result.error(FormatException(error.name));
    final name = input.name.trim();
    final ups = _parse(input.unitsPerServing)!;
    final barcode = input.barcode.trim().isEmpty ? null : input.barcode.trim();
    final ex = editing;
    if (ex != null) {
      final r = await _supplements.updateProduct(
        ex.id,
        name: name,
        countUnit: input.countUnit,
        unitsPerServing: ups,
        barcode: barcode,
      );
      return switch (r) {
        Ok() => const Result.ok(null),
        Err(:final error) => Result.error(error),
      };
    }
    final hasBox = input.boxRemaining.trim().isNotEmpty;
    final r = await _supplements.addProduct(
      name: name,
      countUnit: input.countUnit,
      unitsPerServing: ups,
      barcode: barcode,
      ingredients: ingredients,
      initialBoxRemaining: hasBox ? _parse(input.boxRemaining) : null,
      initialBoxExpiryMonth: hasBox ? parseExpiryMmYyyy(input.boxExpiry).yyyyMm : null,
    );
    return switch (r) {
      Ok(:final value) => Result.ok(value),
      Err(:final error) => Result.error(error),
    };
  }

  @override
  void dispose() {
    save.dispose();
    super.dispose();
  }
}
