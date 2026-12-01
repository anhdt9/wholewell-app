/// Nghe cài đặt đơn vị hiển thị (khóa `unit_vitD`) và cấp `NutrientUnits` cho cả app (đặc tả ui-batch-3, mục C).
library;

import 'package:flutter/widgets.dart';
import 'package:health_engine/health_engine.dart';

import '../data/repositories/settings_repository.dart';
import '../data/repositories/table_cache.dart';
import '../ui/core/nutrient_units.dart';

class NutrientUnitsHost extends StatefulWidget {
  const NutrientUnitsHost({super.key, required this.settings, required this.pack, required this.child});

  final SettingsRepository settings;
  final ReferencePack pack;
  final Widget child;

  @override
  State<NutrientUnitsHost> createState() => _NutrientUnitsHostState();
}

class _NutrientUnitsHostState extends State<NutrientUnitsHost> {
  late CacheHandle<SettingsData> _handle;

  @override
  void initState() {
    super.initState();
    _handle = widget.settings.watch(_changed);
  }

  @override
  void didUpdateWidget(NutrientUnitsHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.settings, widget.settings)) return;
    _handle.cancel();
    _handle = widget.settings.watch(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _handle.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => NutrientUnitsScope(
    units: NutrientUnits(
      // Mặc định IU (chủ dự án chốt 02/12/2026); chỉ µg khi người dùng chọn.
      vitaminDIu: _handle.value.uiState[UiStateKeys.vitaminDUnit] != 'ug',
      vitDIuToUg: widget.pack.unitConversions['vitD_IU_to_ug'] ?? 0.025,
    ),
    child: widget.child,
  );
}
