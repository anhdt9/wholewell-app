/// Một dòng thành phần đang sửa trên màn Xác nhận thành phần (từ nhãn đọc được, thư viện DSLD, nhập tay hoặc thành phần
/// đã lưu).
library;

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../label_ocr/label_row_region.dart';
import '../supplement_label_parser.dart';

class EditableIngredient {
  String? nutrientId;
  String? freeName;
  String form;
  double? labelAmount;

  /// `null` khi chưa biết đơn vị: người dùng phải chọn theo nhãn trước khi xác nhận.
  LabelUnit? labelUnit;
  bool isCompound;
  IngredientOrigin origin;
  bool confirmed;

  /// Số trên nhãn có thể là hàng nghìn hay phần thập phân (`1.000`); tắt khi người dùng xác nhận qua bảng sửa dòng.
  bool ambiguousAmount;

  /// Số có thể thiếu dấu thập phân (xem `ParsedIngredientLine.lostDecimal`); tắt khi người dùng xác nhận qua bảng sửa
  /// dòng.
  bool lostDecimal;

  /// Hàng trên nhãn có nhiều số hay nằm sát hàng khác: không chắc lượng này của chất này (đặc tả label-reading-accuracy);
  /// tắt khi người dùng xác nhận qua bảng sửa dòng.
  bool rowUncertain;

  /// Nhãn chỉ ghi tên hợp chất khoáng, không ghi lượng của chính chất (xem `ParsedIngredientLine.compoundNameOnly`): số
  /// này có thể là của cả hợp chất; tắt khi người dùng xác nhận qua bảng sửa dòng.
  bool compoundNameOnly;

  /// Thư viện nhãn ghi lượng khác nhau cho các nhóm đối tượng mà không có nhóm người lớn; tắt khi người dùng xác nhận
  /// qua bảng sửa dòng.
  bool groupsDiffer;

  /// Người dùng đã xác nhận riêng dòng này qua bảng sửa dòng dù danh sách có dòng khác cùng chất có thể là cùng lượng
  /// ([formsMayMatch], đặc tả audit-logic-2026-12, mục 3). Chưa xác nhận riêng thì dòng trùng là "cần kiểm".
  bool duplicateReviewed;

  /// Dòng folate µg DFE: lượng axit folic (µg mỗi khẩu phần) nhãn ghi kèm; null khi nhãn không ghi. Bảng sửa dòng bỏ số
  /// này khi người dùng đổi chất, đơn vị hay lượng.
  double? folicAcidUg;

  /// Số % in cạnh lượng trên nhãn (các cách đọc, xem `ParsedIngredientLine.labelPercents`), để bắt số đọc sai (đặc tả label-reading-accuracy, mục 4). Bảng sửa dòng không giữ
  /// số này: người dùng đã so với nhãn thì không kiểm nữa.
  List<double> labelPercents;

  /// Dạng trên nhãn, đúng chữ in trên nhãn (vd. "thiamine HCl"); chỉ để xem, cách tính theo [form] (đặc tả
  /// label-reading-accuracy, mục 3).
  String? labelForm;

  /// Cách đọc khác của cùng chữ số lượng (xem `ParsedIngredientLine.altAmounts`).
  List<double> altAmounts;

  /// Lượng đã đọc theo số % này trên nhãn (`LabelPercentCheck.pickReading`): dòng vẫn cần kiểm. Bảng sửa dòng không giữ.
  double? readByPercent;

  /// Vùng của hàng trên ảnh nhãn (dải ảnh hàng); null với dòng từ thư viện nhãn, dòng thêm tay, hay khi không biết vùng.
  /// Chỉ trong bộ nhớ, không lưu.
  LabelRowRegion? labelRegion;

  /// Chữ đọc được của hàng có [labelRegion], cho trình đọc màn hình của dải ảnh.
  String? labelRowText;

  /// Hai dòng cùng chất, dạng [a] và [b], có thể là một lượng ghi hai lần: cùng dạng, hay có dòng chưa rõ dạng (dòng
  /// tổng "Folate 667 mcg DFE" kèm dòng "L-Methylfolate 400 mcg"), hay beta-caroten ghi theo vitamin A và ghi theo khối
  /// lượng (DSLD 217249: 25.000 IU và 15 mg). Hai dạng đã rõ mà khác nhau (vd. vitamin A có sẵn và beta-caroten) là hai
  /// dòng hợp lệ.
  static bool formsMayMatch(String a, String b) =>
      a == b ||
      a == NutrientForm.unknown ||
      b == NutrientForm.unknown ||
      (_betaCarotene.contains(a) && _betaCarotene.contains(b));

  static const _betaCarotene = {NutrientForm.betaCarotene, NutrientForm.betaCaroteneMass};

  EditableIngredient({
    this.nutrientId,
    this.freeName,
    this.form = NutrientForm.unknown,
    this.labelAmount,
    this.labelUnit,
    this.isCompound = false,
    this.origin = IngredientOrigin.manual,
    this.confirmed = false,
    this.ambiguousAmount = false,
    this.lostDecimal = false,
    this.rowUncertain = false,
    this.compoundNameOnly = false,
    this.groupsDiffer = false,
    this.duplicateReviewed = false,
    this.folicAcidUg,
    this.labelPercents = const [],
    this.altAmounts = const [],
    this.readByPercent,
    this.labelForm,
    this.labelRegion,
    this.labelRowText,
  });

  /// [regions]: vùng trên ảnh của các hàng OCR (`OcrLabelResult.regions`).
  factory EditableIngredient.fromParsed(ParsedIngredientLine p, {List<LabelRowRegion?> regions = const []}) {
    return EditableIngredient(
      nutrientId: p.nutrientId,
      freeName: p.freeName,
      form: p.form,
      labelAmount: p.amount,
      labelUnit: p.unit,
      isCompound: p.compoundKind != CompoundKind.elemental,
      origin: IngredientOrigin.ocr,
      confirmed: false,
      ambiguousAmount: p.ambiguousAmount,
      lostDecimal: p.lostDecimal,
      rowUncertain: p.rowUncertain,
      compoundNameOnly: p.compoundNameOnly,
      folicAcidUg: p.folicAcidUg,
      labelPercents: p.labelPercents,
      altAmounts: p.altAmounts,
      labelForm: p.labelForm,
      labelRegion: LabelRowRegion.of(p.rawRows, regions),
      labelRowText: p.rawLine,
    );
  }

  factory EditableIngredient.fromSaved(ProductIngredient i) {
    final unit = LabelUnit.values.where((u) => u.name == i.labelUnit).firstOrNull;
    return EditableIngredient(
      nutrientId: i.nutrientId,
      freeName: i.freeName,
      form: i.form,
      labelAmount: i.labelAmount,
      labelUnit: unit,
      isCompound: i.isCompound,
      origin: i.origin,
      confirmed: unit != null && i.confirmed,
      folicAcidUg: i.folicAcidUg,
      labelForm: i.labelForm,
    );
  }
}
