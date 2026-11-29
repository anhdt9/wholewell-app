/// ViewModel cho màn đã chuyển sang MVVM khi màn mở nó chưa chuyển (refactor-plan mục 6): lấy repository từ
/// `AppState`. Mỗi hàm bỏ đi khi màn mở nó chuyển xong; cả tệp xóa ở PR 6.9.
library;

import '../../state/app_state.dart';
import '../schedule/view_models/scheduled_dose_actions.dart';
import '../supplements/view_models/dsld_search_view_model.dart';

/// Thẻ Lần uống trên màn Hôm nay (chuyển ở PR 6.8). Bên gọi hủy.
ScheduledDoseActions legacyScheduledDoseActions(AppState state) =>
    ScheduledDoseActions(doses: state.supplementDoseRepository, journalDay: state.journalDayRepository);

/// Màn Tìm trong thư viện mở từ màn Quét / chụp nhãn (chuyển ở PR 6.7c). Bên gọi hủy.
DsldSearchViewModel legacyDsldSearchViewModel(AppState state) => DsldSearchViewModel(dsld: state.dsldRepository);
