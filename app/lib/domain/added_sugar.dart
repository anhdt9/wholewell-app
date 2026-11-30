/// Đường bổ sung trong thành phần sản phẩm bổ sung (đặc tả ui-fixes-batch-1, mục 4).
///
/// Cùng mã chất với dòng đường bổ sung của thư viện món, nên engine (`sugarCheck`) cộng vào tổng trong ngày như món
/// ăn. Không thuộc gói dữ liệu: không có mức khuyến nghị hay giới hạn riêng; đơn vị nhãn cố định là gam.
library;

/// Mã chất đường bổ sung.
const addedSugarId = 'addedSugar';

/// [nutrientId] là đường bổ sung.
bool isAddedSugar(String? nutrientId) => nutrientId == addedSugarId;
