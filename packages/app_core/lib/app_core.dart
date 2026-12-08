/// Khung dùng chung cho app Flutter theo Flutter App Architecture Guide (docs/adr/0002, 0006).
///
/// Chỉ import `package:flutter/foundation.dart`; không chứa gì riêng của WholeWell (GĐ8 tách thành khung).
library;

export 'src/app_exception.dart';
export 'src/command.dart';
export 'src/error_reporter.dart';
export 'src/result.dart';
