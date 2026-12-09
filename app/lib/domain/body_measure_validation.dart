/// Kiểm ô chiều cao, cân nặng: lỗi chặn (trống, `<= 0`, `> 300`) hoặc nhắc nhẹ ngoài khoảng hợp lý. Thuần Dart để
/// ViewModel dùng được (rà soát sâu 09/12/2026, P2-10); chữ của lời nhắn lấy từ ARB ở `ui/body_metrics_fields.dart`.
library;

/// Lời nhắn của ô chiều cao, cân nặng (chữ lấy từ ARB khi hiển thị).
enum BodyMeasureMessage { heightInvalid, heightCheck, weightInvalid, weightCheck }

class BodyMeasureValidation {
  final double? value;
  final BodyMeasureMessage? blockingError;
  final BodyMeasureMessage? softWarning;

  const BodyMeasureValidation({this.value, this.blockingError, this.softWarning});

  bool get isValid => value != null && blockingError == null;

  static BodyMeasureValidation validateHeight(String raw) {
    final t = raw.trim().replaceAll(',', '.');
    final v = double.tryParse(t);
    if (v == null || !v.isFinite || v <= 0 || v > 300) {
      return const BodyMeasureValidation(blockingError: BodyMeasureMessage.heightInvalid);
    }
    if (v < 120 || v > 220) {
      return BodyMeasureValidation(value: v, softWarning: BodyMeasureMessage.heightCheck);
    }
    return BodyMeasureValidation(value: v);
  }

  static BodyMeasureValidation validateWeight(String raw) {
    final t = raw.trim().replaceAll(',', '.');
    final v = double.tryParse(t);
    if (v == null || !v.isFinite || v <= 0 || v > 300) {
      return const BodyMeasureValidation(blockingError: BodyMeasureMessage.weightInvalid);
    }
    if (v < 30 || v > 250) {
      return BodyMeasureValidation(value: v, softWarning: BodyMeasureMessage.weightCheck);
    }
    return BodyMeasureValidation(value: v);
  }
}
