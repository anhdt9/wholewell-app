/// Báo trước vượt giới hạn an toàn trong ngày khi thêm một lần uống hay một món (dùng chung cho màn ghi lần uống và
/// màn chọn khẩu phần; đặc tả alerts-improve-1, overlap-and-food-preview).
library;

import 'package:health_engine/health_engine.dart';

/// Cờ vượt giới hạn trong ngày (`checkUlDay` của engine) khi thêm lần uống hay món [lines] vào [dayItems]; chỉ giữ cờ của
/// chất mà [lines] góp vào theo đúng phạm vi giới hạn (`lineCountsTowardUl`).
List<UlFlag> ulPreviewFlags(
  ReferencePack pack,
  Profile profile,
  List<IntakeItem> dayItems, {
  required DateTime at,
  required List<IntakeLine> lines,
}) {
  final bySource = <IntakeSource, List<IntakeLine>>{};
  for (final l in lines) {
    (bySource[l.source] ??= []).add(l);
  }
  final added = [
    for (final e in bySource.entries) itemFromLines(label: 'preview', source: e.key, lines: e.value, at: at),
  ];
  return [
    for (final f in checkUlDay(pack, profile, [...dayItems, ...added]))
      if (pack.nutrients[f.nutrientId] case final def?
          when lines.any((l) => lineCountsTowardUl(def, source: l.source, amounts: l.amounts, ulAmounts: l.ulAmounts)))
        f,
  ];
}

/// [lines] có dòng góp vào giới hạn an toàn của một chất nào đó (không có thì không cần báo trước).
bool linesCountTowardUl(ReferencePack pack, List<IntakeLine> lines) => pack.nutrients.values.any(
  (def) =>
      def.ul.isNotEmpty &&
      lines.any((l) => lineCountsTowardUl(def, source: l.source, amounts: l.amounts, ulAmounts: l.ulAmounts)),
);
