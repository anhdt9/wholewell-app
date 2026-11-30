/// Mốc đo hiệu năng cho `tools/perf/run_perf.py` (docs/refactor-plan.md, mục 3.5).
///
/// Log `WW_PERF …` chỉ in ở bản profile (`kProfileMode`); bản phát hành không in gì, không đổi gì người dùng thấy.
/// Không dùng `reportFullyDrawn` của Android: `FlutterActivity` đã tự gọi nó ở khung hình Flutter đầu tiên
/// (lúc còn màn chờ), nên mốc "tới Hôm nay có dữ liệu" là log `today_ready`.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

abstract final class PerfProbe {
  static final Stopwatch _sinceMain = Stopwatch();
  static bool _todayReady = false;
  static final List<FrameTiming> _frames = [];
  static bool _collecting = false;

  /// Gọi đầu `main()`: mốc 0 của các `mark`, bắt đầu thu thời gian khung hình và đo độ trễ của
  /// isolate giao diện trong 6 giây đầu (bản profile).
  static void start() {
    _sinceMain.start();
    if (kProfileMode && !_collecting) {
      _collecting = true;
      SchedulerBinding.instance.addTimingsCallback(_onTimings);
      _watchUiLag();
    }
    mark('main_start');
  }

  /// Ngưỡng khung chậm: quá 8 ms là trễ một nhịp ở màn 120 Hz.
  static const _slowUs = 8000;

  /// Thu thời gian khung hình; khung có build hoặc raster quá [_slowUs] in ngay `WW_PERF slow …` kèm giờ logcat,
  /// để đối chiếu với thao tác (gõ, cuộn, mở màn).
  static void _onTimings(List<FrameTiming> timings) {
    _frames.addAll(timings);
    for (final f in timings) {
      final b = f.buildDuration.inMicroseconds;
      final r = f.rasterDuration.inMicroseconds;
      if (b > _slowUs || r > _slowUs) debugPrint('WW_PERF slow build=$b raster=$r');
    }
  }

  /// Hẹn giờ 16 ms; mỗi lần chạy trễ hơn hẹn là lúc isolate giao diện bị chặn (chạm, cuộn không phản hồi).
  /// In độ trễ lớn nhất và tổng thời gian trễ quá 50 ms.
  static void _watchUiLag() {
    final sw = Stopwatch()..start();
    var last = 0;
    var maxLag = 0;
    var blockedOver50 = 0;
    Timer.periodic(const Duration(milliseconds: 16), (t) {
      final now = sw.elapsedMilliseconds;
      final lag = now - last - 16;
      last = now;
      if (lag > maxLag) maxLag = lag;
      if (lag > 50) blockedOver50 += lag;
      if (now >= 6000) {
        t.cancel();
        debugPrint('WW_PERF uilag max=$maxLag blocked_over50=$blockedOver50');
      }
    });
  }

  /// Ghi một mốc: số ms tính từ đầu `main()`.
  static void mark(String name) {
    if (kProfileMode) debugPrint('WW_PERF mark $name ${_sinceMain.elapsedMilliseconds}');
  }

  /// Đo thời gian chạy của [body] và ghi `WW_PERF step <name> <ms>`.
  static Future<T> step<T>(String name, Future<T> Function() body) async {
    if (!kProfileMode) return body();
    final sw = Stopwatch()..start();
    try {
      return await body();
    } finally {
      debugPrint('WW_PERF step $name ${sw.elapsedMilliseconds}');
    }
  }

  /// Ghi mốc `today_ready` sau khung hình kế tiếp (màn Hôm nay đã có dữ liệu); chỉ lần đầu, chỉ bản profile.
  static void markTodayReadyAfterNextFrame() {
    if (!kProfileMode || _todayReady) return;
    _todayReady = true;
    SchedulerBinding.instance.addPostFrameCallback((_) => mark('today_ready'));
    SchedulerBinding.instance.scheduleFrame();
  }

  /// In thống kê khung hình thu được từ lần in trước rồi xóa (bản profile). Gọi khi app vào nền.
  static void dumpFrameStats(String label) {
    if (!kProfileMode || _frames.isEmpty) return;
    final build = _frames.map((f) => f.buildDuration.inMicroseconds).toList()..sort();
    final raster = _frames.map((f) => f.rasterDuration.inMicroseconds).toList()..sort();
    int pct(List<int> v, double p) => v[((v.length - 1) * p).round()];
    debugPrint(
      'WW_PERF frames $label n=${_frames.length} '
      'build_p50=${pct(build, .5)} build_p90=${pct(build, .9)} build_p99=${pct(build, .99)} '
      'raster_p50=${pct(raster, .5)} raster_p90=${pct(raster, .9)} raster_p99=${pct(raster, .99)}',
    );
    _frames.clear();
  }
}
