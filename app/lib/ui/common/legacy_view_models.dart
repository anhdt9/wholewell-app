/// ViewModel cho màn đã chuyển sang MVVM khi màn mở nó chưa chuyển (refactor-plan mục 6): lấy repository từ
/// `AppState`. Mỗi hàm bỏ đi khi màn mở nó chuyển xong; cả tệp xóa ở PR 6.9.
library;

import 'package:journal_db/models.dart';

import '../../state/app_state.dart';
import '../schedule/view_models/edit_schedule_view_model.dart';
import '../schedule/view_models/scheduled_dose_actions.dart';

/// Màn Đặt lịch mở từ Chi tiết sản phẩm (chuyển ở PR 6.7). Bên gọi hủy ViewModel khi màn đóng.
EditScheduleViewModel legacyEditScheduleViewModel(AppState state, Product product, {Schedule? existing}) =>
    EditScheduleViewModel(
      schedules: state.scheduleRepository,
      supplements: state.supplementRepository,
      settings: state.settingsRepository,
      pack: state.pack,
      product: product,
      existing: existing,
    );

/// Thẻ Lần uống trên màn Hôm nay (chuyển ở PR 6.8). Bên gọi hủy.
ScheduledDoseActions legacyScheduledDoseActions(AppState state) =>
    ScheduledDoseActions(doses: state.supplementDoseRepository, journalDay: state.journalDayRepository);
