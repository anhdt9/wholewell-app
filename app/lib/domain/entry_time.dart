/// Giờ của một mục nhật ký (rà soát UX 04/12/2026, mục 5). Hàm thuần, dùng chung cho các ViewModel và màn.
library;

import 'package:clock/clock.dart';

/// Giờ người dùng chọn nằm sau lúc hiện tại: nhật ký chỉ ghi việc đã làm. Giữ nguyên giờ cũ [kept] của mục đang sửa
/// thì không tính, kể cả khi giờ máy đã đổi.
bool isFutureEntryTime(DateTime at, {DateTime? kept, DateTime? now}) => at != kept && at.isAfter(now ?? clock.now());
