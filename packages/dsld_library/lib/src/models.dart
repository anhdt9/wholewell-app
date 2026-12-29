/// Mô hình dữ liệu cho thư viện thực phẩm bổ sung NIH DSLD.
library;

class DsldLibraryIntegrityException implements Exception {
  final String message;
  const DsldLibraryIntegrityException(this.message);

  @override
  String toString() => 'DsldLibraryIntegrityException: $message';
}

class DsldLibraryMeta {
  final String libraryVersion;
  final String dsldRelease;
  final String builtAt;
  final int productCount;
  final int factCount;
  final String sha256;

  const DsldLibraryMeta({
    required this.libraryVersion,
    required this.dsldRelease,
    required this.builtAt,
    required this.productCount,
    required this.factCount,
    required this.sha256,
  });
}

class DsldProductSummary {
  final int dsldId;
  final String barcode;
  final String productName;
  final String brandName;
  final String servingSize;
  final String supplementForm;

  const DsldProductSummary({
    required this.dsldId,
    required this.barcode,
    required this.productName,
    required this.brandName,
    required this.servingSize,
    required this.supplementForm,
  });
}

class DsldFact {
  final String ingredient;
  final String category;
  final String amount;
  final String unit;

  /// Nhóm của giá trị hằng ngày trên nhãn (vd. người lớn), rỗng khi nhãn không ghi.
  final String dvGroup;

  /// Dạng ghi trên nhãn của dòng (vd. "Cholecalciferol"), nhiều dạng nối bằng dấu phẩy; rỗng khi nhãn không ghi.
  final String form;

  /// Cấp của hàng trên nhãn: 0 là hàng chính; từ 1 là hàng con, một phần của hàng gần nhất phía trên có cấp nhỏ hơn.
  final int level;

  /// Lượng khác (cột khẩu phần khác, nhóm giá trị hằng ngày khác) của cùng hàng trên nhãn với dòng đứng trước.
  final bool sameRow;

  /// Khẩu phần của lượng này khi bảng ghi nhiều cột khẩu phần (vd. "2 Tablet(s)"); rỗng khi bảng chỉ có một.
  final String serving;

  /// % giá trị hằng ngày mà nhãn ghi thay cho lượng ("8", "<2"); rỗng khi dòng có lượng, hay nhãn ghi 0% hoặc không ghi %.
  final String percent;

  const DsldFact({
    required this.ingredient,
    required this.category,
    required this.amount,
    required this.unit,
    required this.dvGroup,
    this.form = '',
    this.level = 0,
    this.sameRow = false,
    this.serving = '',
    this.percent = '',
  });
}

class DsldProductDetail {
  final int dsldId;
  final String barcode;
  final String productName;
  final String brandName;
  final String servingSize;
  final String supplementForm;
  final String suggestedUse;
  final String otherIngredients;
  final List<DsldFact> facts;

  /// Số lượng tịnh trên nhãn (vd. 60) và đơn vị như DSLD ghi (vd. "Capsule(s)"); null khi nhãn không ghi.
  final double? netQuantity;
  final String? netUnit;

  /// Khẩu phần mà các lượng của bảng tính theo, khi khác [servingSize]: nhãn ghi uống 1-3 viên thì [servingSize] là "1
  /// Tablet(s)" mà bảng ghi lượng của "3 Tablet(s)". Rỗng khi không khác, hay khi bảng có nhiều cột khẩu phần
  /// ([DsldFact.serving]).
  final String amountServing;

  const DsldProductDetail({
    required this.dsldId,
    required this.barcode,
    required this.productName,
    required this.brandName,
    required this.servingSize,
    required this.supplementForm,
    required this.suggestedUse,
    required this.otherIngredients,
    required this.facts,
    this.netQuantity,
    this.netUnit,
    this.amountServing = '',
  });
}
