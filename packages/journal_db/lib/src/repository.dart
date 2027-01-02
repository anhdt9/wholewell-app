/// Lưu trữ nhật ký, bất đồng bộ (đặc tả encrypted-db, mục Interface).
library;

import 'dart:async';

import 'package:health_engine/health_engine.dart';

import 'journal_change.dart';
import 'models.dart';

/// Phần lưu trữ mà trạng thái app dùng, gộp từ các nhóm bên dưới. Bản duy nhất là `DriftJournalRepository` (tệp mã
/// hóa trên máy; test dùng `memoryJournalRepository`, cùng lược đồ trong bộ nhớ). Hàm chỉ dùng một nhóm thì nhận đúng
/// interface của nhóm đó (vd. `WaterJournal`), để thấy ngay nó đọc ghi phần nào.
abstract interface class JournalRepository
    implements
        JournalCore,
        SettingsJournal,
        WaterJournal,
        EntryJournal,
        FoodJournal,
        SupplementJournal,
        ScheduleJournal,
        WorkoutJournal,
        WorkoutPlanJournal,
        HouseholdJournal,
        ExportJournal;

/// Phần chung: báo thay đổi, giao dịch, đóng CSDL.
abstract interface class JournalCore {
  /// Phát sau mỗi lần ghi xong (ADR 0015): `seq` và tập bảng có thể đã đổi. Ghi lỗi thì không phát.
  Stream<JournalChange> get changes;

  /// `seq` của lần ghi xong gần nhất (0 khi chưa ghi gì); tăng đồng bộ trước khi phát sự kiện.
  int get lastChangeSeq;

  /// Chạy [action] (gồm nhiều lần ghi của một thao tác người dùng) trong một giao dịch: lỗi ở bất kỳ bước nào thì
  /// không lần ghi nào được giữ, và `changes` chỉ phát khi cả giao dịch xong. Gọi lồng thì chạy trong giao dịch ngoài.
  Future<T> transaction<T>(Future<T> Function() action);

  Future<void> close();
}

/// Kho dùng chung trong nhà (đặc tả kho-dung-chung): người nhà, bật tắt, phạm vi lịch và lần uống của một người nhà.
abstract interface class HouseholdJournal {
  /// Người nhà của phạm vi này; null là chủ máy.
  int? get memberId;

  /// Repository dùng chung kết nối, giao dịch, sự kiện thay đổi, nhưng thời gian biểu, lịch, dấu theo lịch và lần uống
  /// chỉ là của người nhà [memberId]: màn Thêm giờ, cách trừ kho, trả kho dùng lại nguyên vẹn. Lần uống ghi ở phạm vi
  /// người nhà không có dòng chất. Sản phẩm, hộp và mọi phần khác là của cả máy, giống phạm vi chủ máy.
  JournalRepository forMember(int memberId);

  Future<HouseholdSettings> householdSettings();

  /// Bật (ghi ngày bật là hôm nay) hoặc tắt; lịch và lần đã trừ của người nhà giữ nguyên.
  Future<void> setHouseholdEnabled(bool enabled);

  /// Người nhà theo thứ tự thêm.
  Future<List<HouseholdMember>> householdMembers();

  /// Thêm người nhà kèm thời gian biểu riêng; trả mã. `StateError` khi đã đủ [maxHouseholdMembers] người hay trùng
  /// tên gọi; `ArgumentError` khi tên trống, quá dài, màu hay tuổi ngoài khoảng.
  Future<int> addHouseholdMember(HouseholdMemberInput input);

  /// Sửa hồ sơ vắn tắt; ngày đồng ý giữ nguyên.
  Future<void> updateHouseholdMember(int id, HouseholdMemberInput input);

  /// Xóa người nhà cùng thời gian biểu, lịch, lần uống của người đó. Số đã trừ khỏi kho không hoàn lại.
  Future<void> deleteHouseholdMember(int id);

  /// Khi đang bật: ghi lần uống (trừ kho) cho mọi lần theo lịch của người nhà đã tới giờ mà chưa có dấu, từ ngày bật
  /// (và ngày thêm người, ngày bắt đầu lịch) tới [now]. Không trừ hai lần; trả số lần đã ghi.
  Future<int> deductDueMemberDoses(DateTime now, {required String packVersion});
}

/// Đồng ý, hồ sơ, cài đặt, bước làm quen và trạng thái giao diện.
abstract interface class SettingsJournal {
  Future<HealthConsentStatus?> latestHealthConsent();
  Future<ConsentProfileState?> loadConsentProfile();

  /// Đồng ý mới cùng câu trả lời ở bước Điều kiện; [sex] null thì giữ giới tính đã lưu.
  Future<void> upgradeHealthConsent({
    required String contentVersion,
    required int ageYears,
    Sex? sex,
    required bool caution,
  });

  /// null khi chưa xong Hồ sơ cơ thể (giới tính, chiều cao, cân nặng còn trống).
  Future<Profile?> loadProfile();
  Future<void> saveProfile(Profile p);
  Future<void> saveProfileWithCaution(Profile p, {required bool caution});
  Future<int?> bumpAgeIfDue(DateTime now);

  /// null: chưa chọn (màn Hiển thị calo không chọn sẵn).
  Future<bool?> loadHideCalories();
  Future<void> saveHideCalories(bool v);

  Future<DayTimesSettings> loadDayTimesSettings();
  Future<void> saveDayTimesSettings(DayTimesSettings settings);
  Future<void> saveShowTipCard(bool show);

  Future<HealthConsentStatus?> latestNotificationConsent();
  Future<void> grantNotificationConsent(String contentVersion);
  Future<void> withdrawNotificationConsent();

  Future<HealthConsentStatus?> latestDriveConsent();
  Future<void> grantDriveConsent(String contentVersion);
  Future<void> withdrawDriveConsent();

  Future<OnboardingStep> loadOnboardingStep();
  Future<void> saveOnboardingStep(OnboardingStep s);

  Future<String?> getUiState(String key);

  /// Giá trị của nhiều khóa trong một lần đọc; khóa chưa có thì không có trong map.
  Future<Map<String, String>> getUiStates(Iterable<String> keys);
  Future<void> setUiState(String key, String value);
  Future<void> deleteUiState(String key);
  Future<int?> loadAgeBumpedNotice();
  Future<void> clearAgeBumpedNotice();
}

/// Lần uống nước và thời gian biểu uống nước.
abstract interface class WaterJournal {
  Future<int> addWater(DateTime at, double ml);

  /// Sửa lần nước. Lần ghi theo thời gian biểu dời sang ngày khác (khác cả ngày cũ lẫn ngày của giờ hẹn) thì giờ đó trở
  /// lại chưa đánh dấu (đặc tả water-schedule).
  Future<void> updateWater(int id, {required DateTime at, required double ml});

  /// Xóa lần nước; lần ghi theo thời gian biểu thì giờ đó trở lại chưa đánh dấu.
  Future<void> deleteWater(int id);
  Future<List<WaterRecord>> waterOn(String day);
  Future<List<WaterRecord>> waterBetween(String fromDay, String toDay);
  Future<double?> lastWaterMl();

  /// Thời gian biểu uống nước (đặc tả water-schedule); null khi chưa tạo.
  Future<WaterSchedule?> waterSchedule();

  /// Tạo thời gian biểu uống nước, đang bật, với các giờ [slots] (1 tới [maxWaterSlots] giờ, không trùng giờ, lượng lớn
  /// hơn 0; sai thì `ArgumentError`). Giờ đã qua lúc [now] tính từ ngày mai. `StateError` khi đã có thời gian biểu.
  Future<void> createWaterSchedule(List<WaterSlotInput> slots, {required DateTime now});

  /// Tạo lại nhanh: thay mọi giờ bằng [slots] (cùng quy tắc như [createWaterSchedule]), giữ trạng thái bật tắt. Dấu của
  /// các giờ cũ mất theo; lần nước đã ghi vẫn ở nhật ký. `StateError` khi chưa có thời gian biểu.
  Future<void> replaceWaterSlots(List<WaterSlotInput> slots, {required DateTime now});

  /// Bật hoặc tắt. Bật: giờ đã qua lúc [now] mà hôm nay chưa đánh dấu thì tính từ ngày mai. `StateError` khi chưa có.
  Future<void> setWaterScheduleEnabled(bool enabled, {required DateTime now});

  /// Thêm một giờ (giờ đã qua lúc [now] tính từ ngày mai), trả mã. `StateError` khi chưa có thời gian biểu, trùng giờ
  /// hoặc đã đủ [maxWaterSlots] giờ; `ArgumentError` khi giờ hay lượng sai.
  Future<int> addWaterSlot(int timeOfDay, double ml, {required DateTime now});

  /// Đổi giờ và lượng của giờ [id]. Đổi giờ mà hôm nay chưa đánh dấu: giờ mới đã qua lúc [now] thì tính từ ngày mai,
  /// chưa qua thì từ hôm nay. Chỉ đổi lượng thì giữ ngày bắt đầu. `StateError` khi không còn giờ này hoặc trùng giờ khác.
  Future<void> updateWaterSlot(int id, {required int timeOfDay, required double ml, required DateTime now});

  /// Bỏ giờ [id] cùng các dấu của nó; lần nước đã ghi vẫn ở nhật ký.
  Future<void> removeWaterSlot(int id);

  /// Xóa thời gian biểu uống nước cùng các giờ và dấu (lần nước đã ghi vẫn ở nhật ký); trả dữ liệu cho
  /// [undoDeleteWaterSchedule], null khi chưa có thời gian biểu.
  Future<WaterScheduleDeletion?> deleteWaterSchedule();

  /// Hoàn tác [deleteWaterSchedule]: trả đúng trạng thái bật tắt, các giờ và các dấu (dấu đã uống mà lần nước không còn
  /// thì bỏ). `StateError` khi trong lúc chờ đã có thời gian biểu khác.
  Future<void> undoDeleteWaterSchedule(WaterScheduleDeletion deletion);

  /// Dấu của các giờ uống nước trong [day].
  Future<List<WaterOccurrence>> waterOccurrencesOn(String day);

  /// Ghi lượng của giờ [slotId] cho ngày [day] lúc [at]: lần nước và dấu đã uống trong một giao dịch; trả mã lần nước.
  /// Giờ đó đã đánh dấu đã uống thì không ghi thêm, trả null; đã bỏ qua thì đổi thành đã uống. `StateError` khi không
  /// còn giờ này.
  Future<int?> logScheduledWater(int slotId, {required String day, required DateTime at});

  /// Bỏ qua giờ [slotId] của [day]; đã uống thì giữ nguyên. `StateError` khi không còn giờ này.
  Future<void> skipWaterSlot(int slotId, String day);

  /// Hủy bỏ qua giờ [slotId] của [day] (chỉ xóa dấu bỏ qua, không đụng lần đã uống).
  Future<void> clearWaterSkip(int slotId, String day);
}

/// Việc chung cho mọi loại mục nhật ký: đếm ngày có ghi, xóa và hoàn tác một mục.
abstract interface class EntryJournal {
  /// Số ngày khác nhau có ít nhất một mục (món, lần uống, nước, buổi tập), đếm tối đa tới [atMost] (nhắc sao lưu chỉ
  /// cần biết đã đủ vài ngày chưa). [fromDay], [toDay] (YYYY-MM-DD, tính cả hai đầu): chỉ đếm trong khoảng này.
  Future<int> entryDayCount({int atMost = 1000, String? fromDay, String? toDay});

  /// Xóa ngay một mục nhật ký và trả bản để [restoreEntry] làm lại; null khi mục không còn. Lần uống: trả kho và bỏ
  /// đánh dấu lần theo lịch như [SupplementJournal.deleteDose].
  Future<DeletedEntry?> deleteEntry(JournalEntryKind kind, int id);

  /// Hoàn tác [deleteEntry] trong một giao dịch, trả mã của mục (mã cũ khi còn trống). Lần uống: trừ lại đúng các
  /// hộp đã trừ (bỏ hộp đã xóa, không trừ quá số còn) và đánh dấu lại lần theo lịch, trừ khi lần đó đã có lần uống
  /// khác. `StateError` khi bản này đã khôi phục rồi; `ArgumentError` khi không phải bản của kho này.
  Future<int> restoreEntry(DeletedEntry deleted);
}

/// Nhật ký món, món tự lưu, món nhà nấu.
abstract interface class FoodJournal {
  Future<int> addFood(FoodEntryInput e);
  Future<void> deleteFood(int id);
  Future<FoodEntry?> foodById(int id);
  Future<void> moveFood(int id, DateTime at);
  Future<void> updateFoodMeta(int id, {required DateTime at, required Meal meal});
  Future<void> scaleLabelFoodPortion(int id, double newQty, {DateTime? at, Meal? meal});
  Future<void> replaceFoodLines(
    int id, {
    required double portionQty,
    String? portionUnit,
    DateTime? at,
    Meal? meal,
    required List<IntakeLine> lines,
    required String packVersion,
  });
  Future<List<FoodEntry>> foodsOn(String day);
  Future<List<FoodEntry>> foodsBetween(String fromDay, String toDay);
  Future<List<FoodEntry>> recentFoods({int limit = 20});

  Future<int> saveCustomFood(CustomFoodInput input);
  Future<List<CustomFood>> searchCustomFoods(String query, {int limit = 30});
  Future<void> archiveCustomFood(int id);

  /// Lưu lại món tự tạo đã bỏ lưu (Hoàn tác); món về đúng chỗ cũ vì bỏ lưu không đổi ngày tạo.
  Future<void> unarchiveCustomFood(int id);

  /// Tạo món nhà nấu ([id] null) hoặc sửa món [id] (thay tên, số phần và toàn bộ nguyên liệu); trả id.
  Future<int> saveHomeRecipe(HomeRecipeInput input, {int? id});

  /// Món nhà nấu chưa bỏ lưu, mới sửa trước; [query] lọc theo tên (không dấu, như món tự lưu).
  Future<List<HomeRecipe>> homeRecipes({String query = '', int limit = 30});

  /// Món nhà nấu [id], kể cả đã bỏ lưu; null khi không có.
  Future<HomeRecipe?> homeRecipeById(int id);

  /// Bỏ lưu món nhà nấu (ẩn khỏi danh sách, lần ghi cũ giữ nguyên).
  Future<void> archiveHomeRecipe(int id);

  /// Lưu lại món nhà nấu đã bỏ lưu (Hoàn tác); món về đúng chỗ cũ vì bỏ lưu không đổi ngày sửa.
  Future<void> unarchiveHomeRecipe(int id);
}

/// Sản phẩm bổ sung, hộp trong kho và lần uống.
abstract interface class SupplementJournal {
  /// [usualUnits]: số đơn vị người dùng uống mỗi lần, null là theo nhãn (đặc tả so-vien-thuc-uong).
  Future<int> addProduct(String name, CountUnit unit, double unitsPerServing, {String? barcode, double? usualUnits});
  Future<Product> productById(int id);

  /// Sản phẩm có mã vạch [barcode]: sản phẩm đang dùng trước (mới thêm trước), không có thì sản phẩm đã lưu trữ
  /// (`Product.archived`); null khi không có.
  Future<Product?> productByBarcode(String barcode);
  Future<List<ProductSummary>> listProducts({bool includeArchived = false});

  /// Các sản phẩm đã lưu trữ, kèm số còn lại và các lần đã uống (đặc tả archived-products), theo thứ tự thêm.
  Future<List<ArchivedProduct>> archivedProducts();
  Future<Map<int, List<ProductIngredient>>> allProductIngredients();
  Future<ProductDetail> productDetail(int productId);

  /// Sản phẩm đã có ít nhất một hộp, một lịch hoặc một lần uống (đặc tả product-serving-edit).
  Future<bool> productInUse(int productId);

  /// Sửa sản phẩm. Đổi [unitsPerServing] thì khẩu phần của mọi lịch và lần uống của sản phẩm được quy đổi để số đơn
  /// vị giữ nguyên; lượng chất đã ghi, dòng trừ kho, hộp không đổi. Một giao dịch. Đổi mã vạch, đơn vị đếm hay
  /// [unitsPerServing] thì bỏ dấu "giữ số khác nhãn" ([confirmProductServing]).
  Future<void> updateProduct(
    int id, {
    required String name,
    required CountUnit countUnit,
    required double unitsPerServing,
    String? barcode,
    double? usualUnits,
  });

  /// Cách đọc to tên sản phẩm (đặc tả doc-to-nhac-uong). [lang]: tiếng dùng để đọc, null là app tự nhận. [name]: tên
  /// ngắn đọc thay tên sản phẩm, null hay trống là đọc tên sản phẩm.
  Future<void> setProductSpeech(int id, {required NameLanguage? lang, required String? name});

  /// Người dùng chọn giữ số đơn vị trên nhãn đang lưu dù khác thư viện nhãn: không nhắc lại tới khi sản phẩm hay thành
  /// phần được sửa (đặc tả so-vien-thuc-uong).
  Future<void> confirmProductServing(int id);

  /// Ẩn sản phẩm khỏi danh sách và kết thúc mọi lịch của nó từ hôm nay; lần đã uống, hộp giữ nguyên.
  Future<void> archiveProduct(int id);

  /// "Dùng lại": đưa sản phẩm đã lưu trữ về danh sách. Lịch đã kết thúc lúc lưu trữ không chạy lại. `StateError` khi
  /// không còn sản phẩm này.
  Future<void> unarchiveProduct(int id);

  /// Số lần uống đã ghi và số lịch đang chạy của sản phẩm, để hỏi trước khi xóa hẳn. `StateError` khi không còn sản phẩm.
  Future<ProductDeleteSummary> productDeleteSummary(int productId);

  /// Xóa hẳn sản phẩm, đang dùng hay đã lưu trữ (đặc tả product-delete), một giao dịch: thành phần, hộp, lịch và trạng thái các lần
  /// theo lịch của nó. Lần uống đã ghi ở lại nhật ký thành lần ghi một lần mang tên sản phẩm (bỏ mã sản phẩm, bỏ dòng
  /// trừ kho), lượng chất đã ghi giữ nguyên. Không hoàn tác. `StateError` khi không có sản phẩm.
  Future<void> deleteProduct(int id);
  Future<void> saveProductIngredients(int productId, List<IngredientDraft> items);

  Future<int> addBox(int productId, double remaining, {String? expiryMonth});
  Future<List<StockBox>> boxesOf(int productId);

  /// Hộp đã dùng hết (số còn 0) của sản phẩm, có lúc thêm và lúc dùng hết; mới nhất trước.
  Future<List<StockBox>> finishedBoxesOf(int productId);
  Future<void> updateBox(int boxId, {required double remaining, String? expiryMonth});

  /// Xóa ngay một hộp cùng các dòng trừ kho trỏ tới nó và trả bản để [restoreBox] làm lại; null khi hộp không còn.
  Future<DeletedBox?> deleteBox(int boxId);

  /// Hoàn tác [deleteBox] trong một giao dịch, trả mã hộp (mã cũ khi còn trống). Số còn lại và hạn dùng như lúc xóa;
  /// dòng trừ kho gắn lại cho lần uống còn trong nhật ký. `StateError` khi bản này đã khôi phục rồi; `ArgumentError`
  /// khi không phải bản của kho này.
  Future<int> restoreBox(DeletedBox deleted);

  Future<DoseResult> recordDose(DoseInput d);

  /// Sửa lần uống. Số lượng đổi thì hoàn phần đã trừ rồi trừ lại theo số mới; số lượng giữ nguyên (chỉ đổi giờ, tên, dòng
  /// chất) thì kho giữ nguyên.
  Future<DoseResult> updateDose(UpdateDoseInput input);
  Future<void> moveDose(int id, DateTime at);
  Future<void> deleteDose(int id);

  /// Bản chụp lần uống [id] trước khi sửa; null khi không còn.
  Future<DoseSnapshot?> doseSnapshot(int id);

  /// Trả lần uống về đúng [snapshot] trong một giao dịch: trả phần kho đang trừ rồi trừ lại đúng từng hộp như bản chụp,
  /// thay giờ, tên, loại, khẩu phần, dòng chất, gắn lại lần theo lịch. Lỗi `StateError` khi lần uống không còn.
  Future<void> restoreDose(DoseSnapshot snapshot);
  Future<List<DoseEntry>> dosesOn(String day);
  Future<List<DoseEntry>> dosesBetween(String fromDay, String toDay);
}

/// Lịch uống bổ sung, thời gian biểu và lần theo lịch.
abstract interface class ScheduleJournal {
  /// [validTo]: ngày đầu tiên lịch hết hiệu lực (khoảng `[validFrom, validTo)`); null: không ngày kết thúc. Lịch một
  /// lần: `validFrom` hôm nay, `validTo` ngày mai.
  ///
  /// [weekdays]: mặt nạ 7 thứ (mặc định cả tuần); [anytime]: không giờ cố định ([timeOfDay] là giờ nhắc nếu [remind]).
  ///
  /// [setId]: thời gian biểu chứa lịch; không truyền thì dùng thời gian biểu đang chạy (chưa có thì tạo thời gian biểu
  /// mặc định). `StateError` khi thời gian biểu đã tắt hay đã xóa.
  Future<int> addSchedule(
    int productId,
    int timeOfDay,
    double servings, {
    required String validFrom,
    String? validTo,
    int weekdays = allWeekdays,
    bool anytime = false,
    bool remind = true,
    int? setId,
  });

  /// Các thời gian biểu chưa xóa, theo mã (đặc tả timetables).
  Future<List<ScheduleSet>> scheduleSets();

  /// Tạo thời gian biểu [name] (bắt buộc, tối đa 40 ký tự, không trùng tên một thời gian biểu chưa xóa, không phân biệt
  /// hoa thường; `ArgumentError` khi trống hay quá dài, `StateError` khi trùng). [copyFrom]: chép các lịch đang mở của
  /// thời gian biểu đó (hoặc lịch bị tắt của nó, nếu đang tắt) từ [today]; giờ đã đánh dấu hôm nay thì chép từ ngày mai.
  /// **Chỉ một thời gian biểu chạy tại một thời điểm**: cái mới chạy, cái đang chạy trước đó tắt. Trả mã mới.
  Future<int> createScheduleSet(String name, {int? copyFrom, required String today});

  /// Đổi tên (cùng quy tắc tên như [createScheduleSet]).
  Future<void> renameScheduleSet(int id, String name);

  /// Bật hoặc tắt. Tắt: mọi lịch đang mở hoặc sắp bắt đầu của nó kết thúc **từ [today]** (kể cả giờ đã đánh dấu hôm nay;
  /// lần uống đã ghi giữ nguyên ở Nhật ký) và được đánh dấu "bị tắt". Bật: tắt thời gian biểu đang chạy (nếu có), rồi bật
  /// lại các lịch bị tắt của nó: bị tắt cùng ngày thì **trả đúng lịch cũ** (mở lại chính dòng đó, giờ đã đánh dấu vẫn "đã
  /// uống"), bị tắt từ ngày trước thì lập lịch mới từ [today]; cả hai theo ngày kết thúc ban đầu. Bỏ qua lịch của sản phẩm
  /// đã lưu trữ hay đã hết hạn. Đã đúng trạng thái thì không làm gì.
  Future<void> setScheduleSetEnabled(int id, bool enabled, {required String today});

  /// Xóa thời gian biểu: lịch của nó kết thúc như khi Tắt nhưng không đánh dấu bị tắt; thời gian biểu biến khỏi danh
  /// sách. Trả dữ liệu cho [undoDeleteScheduleSet].
  Future<ScheduleSetDeletion> deleteScheduleSet(int id, {required String today});

  /// Hoàn tác [deleteScheduleSet]: trả ngày kết thúc và cờ bị tắt của từng lịch, hiện lại thời gian biểu. Nếu trong lúc
  /// chờ đã có thời gian biểu khác chạy thì cái được hoàn tác ở trạng thái tắt.
  Future<void> undoDeleteScheduleSet(ScheduleSetDeletion deletion);

  /// Mọi lịch bị tắt (theo thời gian biểu đang tắt), xếp theo giờ rồi mã.
  Future<List<Schedule>> suspendedSchedules();

  /// Sửa lịch: đóng dòng cũ ở ngày áp dụng và mở dòng mới (trường không truyền giữ như cũ; [end] không truyền thì giữ
  /// ngày kết thúc cũ). Lỗi `StateError` khi lịch không còn chạy từ ngày áp dụng.
  Future<ScheduleChange> updateSchedule(
    int id, {
    int? timeOfDay,
    double? servings,
    int? weekdays,
    bool? anytime,
    bool? remind,
    ScheduleEnd? end,
    required String today,
  });

  /// Kết thúc lịch từ [today] (hôm nay đã đánh dấu thì từ ngày mai); trả ngày lịch hết hiệu lực. Lịch đã có ngày kết
  /// thúc sớm hơn thì giữ nguyên; muộn hơn (vd. lịch một lần) thì rút lại.
  Future<String> endSchedule(int id, {required String today});
  Future<List<Schedule>> schedulesOn(String day);

  /// Mọi lịch chưa kết thúc tính tới [day] (`validTo == null || validTo > day`), gồm cả lịch bắt đầu sau [day]; xếp
  /// theo giờ rồi mã (cho nhắc giờ ở phần native biết ngày hiệu lực).
  Future<List<Schedule>> schedulesFrom(String day);
  Future<List<Occurrence>> occurrencesOn(String day);

  /// Mọi lần theo lịch đã đánh dấu (đã uống, bỏ qua) từ [fromDay] tới [toDay] (`YYYY-MM-DD`, tính cả hai đầu), theo ngày
  /// rồi mã lịch (đặc tả dose-adherence).
  Future<List<Occurrence>> occurrencesBetween(String fromDay, String toDay);
  Future<void> skipOccurrence(OccurrenceRef o);
  Future<void> clearOccurrence(OccurrenceRef o);
  Future<void> relinkDoseOccurrence(int doseId, OccurrenceRef? newOccurrence);
}

/// Buổi tập và hoạt động tự thêm.
abstract interface class WorkoutJournal {
  /// [plan]: buổi theo lịch mà buổi tập này thay cho ("Thay cho buổi theo lịch"; đặc tả planner, đợt 4).
  Future<int> addWorkout(DateTime startAt, WorkoutEntry w, {WorkoutPlanSession? plan});

  /// Sửa buổi tập. Buổi ghi từ lịch mà dời sang ngày khác ngày của buổi theo lịch thì không còn thuộc buổi đó.
  Future<void> updateWorkout(int id, DateTime startAt, WorkoutEntry w);
  Future<void> deleteWorkout(int id);
  Future<List<WorkoutRecord>> workoutsOn(String day);
  Future<List<WorkoutRecord>> workoutsBetween(String fromDay, String toDay);

  /// Mã các hoạt động ghi gần nhất (theo giờ bắt đầu), mỗi mã một lần, mới nhất trước, tối đa [limit].
  Future<List<String>> recentActivityCodes({int limit = 5});

  /// Số phút của buổi tập ghi gần nhất (theo giờ bắt đầu) của hoạt động [activityCode]; null khi chưa ghi lần nào.
  Future<double?> lastWorkoutMinutes(String activityCode);

  /// Hoạt động tự thêm (đặc tả custom-activity) theo mã; mặc định bỏ hoạt động đã xóa (ẩn). Buổi tập đọc ra
  /// ([workoutsOn], [workoutsBetween]) đã kèm số của hoạt động tự thêm (`WorkoutEntry.custom`), kể cả hoạt động đã ẩn.
  Future<List<CustomActivity>> customActivities({bool includeArchived = false});

  /// Thêm hoạt động tự thêm; trả mã. Dữ liệu sai thì `ArgumentError` ([checkCustomActivityInput]).
  Future<int> addCustomActivity(CustomActivityInput input);

  /// Sửa hoạt động tự thêm [id]: buổi tập cũ tính theo số mới. Không còn thì `StateError`.
  Future<void> updateCustomActivity(int id, CustomActivityInput input);

  /// Xóa (ẩn, [archived] true) hay Hoàn tác (false) hoạt động tự thêm [id]. Không còn thì `StateError`.
  Future<void> setCustomActivityArchived(int id, bool archived);
}

/// Lịch tập (đặc tả planner, đợt 4): lịch, buổi bỏ qua, ghi buổi theo lịch. Buổi đã tập đọc qua
/// [WorkoutJournal.workoutsBetween] (`WorkoutRecord.plan`).
abstract interface class WorkoutPlanJournal {
  /// Mọi lịch tập chưa kết thúc tính tới [day] (`validTo == null || validTo > day`), gồm cả lịch bắt đầu sau [day];
  /// xếp theo giờ rồi mã.
  Future<List<WorkoutPlan>> workoutPlansFrom(String day);

  /// Dấu bỏ qua từ [fromDay] tới [toDay] (tính cả hai đầu), theo ngày rồi mã lịch.
  Future<List<WorkoutPlanSkip>> workoutPlanSkipsBetween(String fromDay, String toDay);

  /// Thêm lịch tập; trả mã. Dữ liệu sai thì `ArgumentError` ([checkWorkoutPlanInput]).
  Future<int> addWorkoutPlan(WorkoutPlanInput input);

  /// Sửa lịch [id] từ [today]; buổi hôm nay đã đánh dấu (đã tập hay bỏ qua) thì từ ngày mai. Lịch chưa chạy trước ngày
  /// áp dụng thì sửa tại chỗ; còn lại đóng dòng cũ ở ngày áp dụng và mở dòng mới (buổi đã ghi, buổi các ngày trước giữ
  /// theo lịch cũ). `StateError` khi không còn lịch hay lịch đã hết trước ngày áp dụng.
  Future<WorkoutPlanChange> updateWorkoutPlan(int id, WorkoutPlanInput input, {required String today});

  /// Xóa lịch [id]: kết thúc từ [today] (buổi hôm nay đã đánh dấu thì từ ngày mai); buổi đã ghi giữ nguyên. Trả dữ liệu
  /// cho [undoEndWorkoutPlan]. `StateError` khi không còn lịch.
  Future<WorkoutPlanDeletion> endWorkoutPlan(int id, {required String today});

  /// Hoàn tác [endWorkoutPlan]: trả ngày kết thúc cũ.
  Future<void> undoEndWorkoutPlan(WorkoutPlanDeletion deletion);

  /// Ghi buổi theo lịch [session]: mỗi hoạt động trong [items] thành một buổi tập bắt đầu lúc [startAt], thuộc buổi
  /// đó; bỏ dấu bỏ qua. Trả mã các buổi tập; null khi buổi đó đã có buổi tập (không ghi đôi). `StateError` khi không còn
  /// lịch; `ArgumentError` khi [items] trống hay số phút sai.
  Future<List<int>?> logWorkoutPlanSession(
    WorkoutPlanSession session, {
    required List<WorkoutPlanItem> items,
    required DateTime startAt,
  });

  /// Bỏ qua buổi theo lịch; buổi đã tập thì giữ nguyên. `StateError` khi không còn lịch.
  Future<void> skipWorkoutPlanSession(WorkoutPlanSession session);

  /// Hủy bỏ qua ("Đánh dấu lại").
  Future<void> clearWorkoutPlanSkip(WorkoutPlanSession session);
}

/// Xuất dữ liệu người dùng (Quyền riêng tư → Xuất dữ liệu).
abstract interface class ExportJournal {
  /// Xuất toàn bộ dữ liệu người dùng dạng JSON đọc được (dùng cho Quyền riêng tư → Xuất dữ liệu).
  Future<Map<String, Object?>> exportReadableJson();

  /// Cùng nội dung với [exportReadableJson] dạng các khúc chữ JSON nối liền nhau, đọc từng phần bảng: ghi thẳng ra tệp
  /// mà không giữ cả bản xuất trong bộ nhớ (nhật ký nhiều năm có hàng trăm nghìn dòng chất).
  Stream<String> readableJsonChunks();
}
