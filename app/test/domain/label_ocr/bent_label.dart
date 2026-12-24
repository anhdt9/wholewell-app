/// Uốn cong tọa độ OCR của nhãn phẳng như nhãn dán quanh lọ, để thử bước nắn bảng cong (đặc tả label-reading-accuracy,
/// mục 1).
library;

import 'dart:math' as math;

import 'package:wholewell/domain/label_ocr/label_table_builder.dart';
import 'package:wholewell/domain/label_ocr/ocr_page.dart';

OcrPoint _turn(OcrPoint p, double angle) =>
    OcrPoint(p.x * math.cos(angle) - p.y * math.sin(angle), p.x * math.sin(angle) + p.y * math.cos(angle));

List<OcrPoint> _corners(OcrBox b) => [
  OcrPoint(b.left, b.top),
  OcrPoint(b.right, b.top),
  OcrPoint(b.right, b.bottom),
  OcrPoint(b.left, b.bottom),
];

/// Dòng [line] sau khi mỗi điểm của ảnh dời theo [move]. Giống ML Kit: hộp từ là hộp thẳng quanh từ; bốn góc của dòng là
/// khung nghiêng theo hai đầu dòng, ôm hết chữ.
OcrTextLine movedLine(OcrTextLine line, OcrPoint Function(OcrPoint) move) {
  final words = [for (final w in line.words) OcrWord(w.text, OcrBox.ofPoints(_corners(w.box).map(move)))];
  final corners = line.corners.map(move).toList();
  final angle = math.atan2(
    corners[1].y - corners[0].y + corners[2].y - corners[3].y,
    corners[1].x - corners[0].x + corners[2].x - corners[3].x,
  );
  final frame = OcrBox.ofPoints([
    for (final p in [...corners, for (final w in line.words) ..._corners(w.box).map(move)]) _turn(p, -angle),
  ]);
  return OcrTextLine(
    text: line.text,
    corners: [for (final p in _corners(frame)) _turn(p, angle)],
    angle: angle * 180 / math.pi,
    words: words,
  );
}

/// Nhãn phẳng [page] như dán quanh lọ rồi chụp: hai mép lệch dọc [sag] lần chiều cao chữ so với giữa nhãn, chữ gần mép
/// bị ép ngang, cả ảnh nghiêng [tilt] độ.
OcrPage onBottle(OcrPage page, {required double sag, required double tilt}) {
  // Bảng in xoay ngang thì uốn theo hướng chữ của bảng.
  final skew = LabelTableBuilder.angleOf(page);
  final label = OcrBox.ofPoints([
    for (final l in page.lines)
      for (final c in l.corners) _turn(c, -skew),
  ]);
  final heights = [
    for (final l in page.lines)
      math.sqrt(math.pow(l.corners[0].x - l.corners[3].x, 2) + math.pow(l.corners[0].y - l.corners[3].y, 2)),
  ]..sort();
  final textHeight = heights[heights.length ~/ 2];
  const half = 1.0; // nửa góc của lọ mà ảnh thấy được (radian)
  OcrPoint move(OcrPoint p) {
    final q = _turn(p, -skew);
    final f = (q.x - label.centerX) / (label.width / 2) * half;
    return _turn(
      OcrPoint(
        label.centerX + math.sin(f) / math.sin(half) * label.width / 2,
        q.y + sag * textHeight * (1 - math.cos(f)) / (1 - math.cos(half)),
      ),
      tilt * math.pi / 180,
    );
  }

  return OcrPage([for (final l in page.lines) movedLine(l, move)]);
}
