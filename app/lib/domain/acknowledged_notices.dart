/// Loại lưu ý lịch người dùng đã bấm "Đã hiểu" (chủ dự án yêu cầu 02/01/2027): mỗi loại chỉ lên Hôm nay tới lần bấm đầu
/// tiên, sau đó chỉ còn trong chuông, kể cả khi đổi lịch hay sản phẩm.
library;

/// Mã quy tắc đã hiểu, đọc từ giá trị đã lưu [raw]: "{quy tắc}|{quy tắc}". Bản trước lưu kèm giờ và sản phẩm
/// ("{quy tắc}@{giờ}@{mã sản phẩm}|…"): chỉ lấy phần quy tắc, nên lưu ý đã hiểu trước đây không hiện lại.
Set<String> acknowledgedNoticeRules(String? raw) => {
  for (final part in (raw ?? '').split('|'))
    if (part.split('@').first case final id when id.isNotEmpty) id,
};

/// Giá trị lưu sau khi đã hiểu thêm [ruleIds].
String acknowledgeNoticeRules(String? raw, Iterable<String> ruleIds) =>
    ({...acknowledgedNoticeRules(raw), ...ruleIds}.toList()..sort()).join('|');
