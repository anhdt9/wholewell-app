import 'package:material_ui/material_ui.dart';

/// Lưới 4 dp (thiết kế dai-tu-giao-dien, mục Khoảng cách). Lề màn [lg]; trên tiêu đề nhóm [lg]; giữa hai thẻ, đệm trong
/// thẻ [md]; đệm dọc của dòng, tiêu đề nhóm đến thẻ [sm]; đệm hộp thoại [xl].
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Đáy chừa cho danh sách dưới nút nổi mở rộng (nút 56 dp, lề 16 dp).
  static const double fabClearance = 88;
}

/// Bo góc (thiết kế dai-tu-giao-dien, mục Bo góc). Góc ngoài bằng góc trong cộng đệm: thẻ bo [card], đệm 12, phần tử
/// trong thẻ bo [inner].
abstract final class AppRadius {
  /// Phần tử trong thẻ: ô biểu tượng, khung máy quét, ảnh.
  static const double inner = 8;

  /// Thẻ nhóm, thẻ nội dung, thẻ lưu ý.
  static const double card = 20;

  /// Ô nhập, thông báo nhỏ, menu.
  static const double field = 12;

  /// Bảng đáy (góc trên), hộp thoại.
  static const double sheet = 28;

  /// Giữ tên cũ cho phần tự vẽ đang dùng ([inner]).
  static const double small = inner;

  static const BorderRadius smallRadius = BorderRadius.all(Radius.circular(small));
  static const BorderRadius cardRadius = BorderRadius.all(Radius.circular(card));
  static const BorderRadius fieldRadius = BorderRadius.all(Radius.circular(field));
  static const BorderRadius sheetRadius = BorderRadius.all(Radius.circular(sheet));
  static const BorderRadius pillRadius = BorderRadius.all(Radius.circular(999));
}

/// Cỡ của thành phần (thiết kế dai-tu-giao-dien, mục Cỡ). Vùng chạm tối thiểu [minTarget], không còn 48 dp của
/// Material 3 (chủ dự án quyết 10/12/2026).
abstract final class AppSize {
  /// Vùng chạm tối thiểu.
  static const double minTarget = 32;

  /// Biểu tượng trần trong thân, trong nút biểu tượng.
  static const double icon = 20;

  /// Biểu tượng ở thanh trên, thanh tab nổi.
  static const double barIcon = 22;

  /// Mũi tên ở đuôi dòng, đuôi thẻ.
  static const double chevron = 16;

  /// Nút biểu tượng đứng riêng.
  static const double iconButton = 36;

  /// Đuôi dòng thẳng một cột: nút biểu tượng ở đuôi lấn vào đệm cuối chừng này thì tâm biểu tượng trùng tâm mũi tên
  /// ([chevron]) của dòng khác. [iconInset]: như vậy cho biểu tượng trần [icon] (bút chì của dòng giá trị).
  static const double iconButtonInset = (iconButton - chevron) / 2;
  static const double iconInset = (icon - chevron) / 2;

  /// Phần trong suốt mỗi bên của nút ở thanh trên: lấn chừng này thì biểu tượng thẳng lề màn.
  static const double barIconInset = (iconButton - barIcon) / 2;

  /// Như [iconButtonInset], cho ô chọn ở đuôi dòng (ô chạm 40).
  static const double checkboxInset = (40 - chevron) / 2;

  /// Nút chính, phụ, viền.
  static const double button = 40;

  /// Nút chữ.
  static const double textButton = 36;

  /// Nút nhỏ trong dòng, trong thẻ; thẻ lọc.
  static const double smallButton = 32;

  /// Nút chọn.
  static const double segmented = 36;

  /// Ô nhập, ô tìm.
  static const double field = 44;

  /// Thanh trên của trang con, biểu mẫu.
  static const double appBar = 52;

  /// Khoảng từ đầu dòng (ô biểu tượng, biểu tượng, ô chọn) đến chữ của dòng danh sách.
  static const double rowGap = AppSpacing.md;

  /// Dòng một hàng không có đầu dòng.
  static const double row = 40;

  /// Ô biểu tượng đầu dòng (biểu tượng 18 bên trong); cũng là bề rộng cột đầu dòng.
  static const double iconBadge = 32;

  /// Ô biểu tượng lớn của trạng thái trống, lỗi (biểu tượng 24 bên trong).
  static const double iconBadgeLarge = 48;

  /// Vòng quay khi tải (nét 3) và trong nút đang xử lý (nét 2).
  static const double spinner = 24;
  static const double buttonSpinner = 16;
}

/// Màu vẽ trên ảnh camera (khung ngắm, nút đèn): không theo chế độ sáng tối vì nền là ảnh, không phải màn.
abstract final class AppCameraColors {
  /// Nét khung ngắm, biểu tượng nút đèn khi tắt, nền nút đèn khi bật.
  static const Color light = Color(0xFFFFFFFF);

  /// Vùng tối ngoài khung ngắm.
  static const Color shade = Color(0x66000000);

  /// Nền nút đèn khi tắt; biểu tượng khi bật.
  static const Color control = Color(0x8A000000);
  static const Color onLight = Color(0xDD000000);
}

/// Kiểu chữ số thẳng hàng cho số đo (kcal, mg, %, giờ…).
TextStyle tabularNumberStyle(TextStyle? base) {
  return (base ?? const TextStyle()).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}

/// Chữ nhấn mạnh trong đoạn văn (phần in đậm của văn bản dài): độ đậm 600 như kiểu tiêu đề nhỏ, giữ cỡ chữ và màu của
/// [base] (null thì kế thừa kiểu chữ của đoạn chứa nó).
TextStyle emphasisStyle(TextStyle? base) => (base ?? const TextStyle()).copyWith(fontWeight: FontWeight.w600);
