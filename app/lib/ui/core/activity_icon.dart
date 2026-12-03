/// Icon theo loại hoạt động của buổi tập (đặc tả ui-batch-3, mục B). Chỉ là cách trình bày, nhóm theo mã hoạt động
/// của 2024 Adult Compendium có trong gói; mã không có trong bảng dùng icon chung.
library;

import 'package:flutter/widgets.dart' show IconData;

import '../design_system/tokens.dart' show Symbols;

const _byCode = <String, IconData>{
  '17080': Symbols.hiking,
  '02050': Symbols.fitness_center,
  '02054': Symbols.fitness_center,
  '02020': Symbols.exercise,
  '02022': Symbols.exercise,
  '02024': Symbols.exercise,
  '02150': Symbols.accessibility_new,
  '02160': Symbols.accessibility_new,
  '02105': Symbols.accessibility_new,
  '02101': Symbols.accessibility_new,
  '15670': Symbols.self_improvement,
  '02048': Symbols.bolt,
  '02035': Symbols.bolt,
  '02040': Symbols.bolt,
  '02210': Symbols.bolt,
  '02214': Symbols.bolt,
  '02071': Symbols.rowing,
  '02068': Symbols.repeat,
  '15605': Symbols.sports_score,
  '15610': Symbols.sports_score,
  '15720': Symbols.sports_volleyball,
  '15020': Symbols.sports_soccer,
  '15030': Symbols.sports_soccer,
  '15675': Symbols.sports_soccer,
  '15660': Symbols.sports_soccer,
  '15055': Symbols.sports_soccer,
};

/// Icon của hoạt động [code]: theo mã, rồi theo nhóm hai chữ số đầu (đi bộ, chạy, đạp xe, bơi), còn lại icon chung.
IconData activityIcon(String code) {
  final exact = _byCode[code];
  if (exact != null) return exact;
  return switch (code.length >= 2 ? code.substring(0, 2) : code) {
    '17' => Symbols.steps,
    '12' => Symbols.sprint,
    '01' => Symbols.directions_bike,
    '18' => Symbols.pool,
    _ => Symbols.directions_run,
  };
}

/// Tên hoạt động để hiển thị: không cho xuống dòng giữa đơn vị "km/h" (ký tự nối không rộng).
String activityLabel(String name) => name.replaceAll('km/h', 'km⁠/⁠h');
