/// Lưu trữ nhật ký, bất đồng bộ (đặc tả encrypted-db, mục Interface).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:health_engine/health_engine.dart';

import 'intake.dart';
import 'journal_change.dart';
import 'models.dart';
import 'schema.dart';
import 'stock_forecast.dart';
import 'stock_plan.dart';

/// Phần lưu trữ mà trạng thái app dùng. Kho, lịch uống chỉ có ở bản CSDL
/// (`DriftJournalRepository`); bản bộ nhớ dùng để test giao diện.
abstract interface class JournalRepository {
  /// Phát sau mỗi lần ghi xong (ADR 0015): `seq` và tập bảng có thể đã đổi. Ghi lỗi thì không phát.
  Stream<JournalChange> get changes;

  /// `seq` của lần ghi xong gần nhất (0 khi chưa ghi gì); tăng đồng bộ trước khi phát sự kiện.
  int get lastChangeSeq;

  /// Chạy [action] (gồm nhiều lần ghi của một thao tác người dùng) trong một giao dịch: lỗi ở bất kỳ bước nào thì
  /// không lần ghi nào được giữ, và `changes` chỉ phát khi cả giao dịch xong. Gọi lồng thì chạy trong giao dịch ngoài.
  Future<T> transaction<T>(Future<T> Function() action);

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

  /// Số ngày khác nhau có ít nhất một mục (món, lần uống, nước, buổi tập), đếm tối đa tới [atMost] (nhắc sao lưu chỉ
  /// cần biết đã đủ vài ngày chưa). [fromDay], [toDay] (YYYY-MM-DD, tính cả hai đầu): chỉ đếm trong khoảng này.
  Future<int> entryDayCount({int atMost = 1000, String? fromDay, String? toDay});

  /// Xóa ngay một mục nhật ký và trả bản để [restoreEntry] làm lại; null khi mục không còn. Lần uống: trả kho và bỏ
  /// đánh dấu lần theo lịch như [deleteDose].
  Future<DeletedEntry?> deleteEntry(JournalEntryKind kind, int id);

  /// Hoàn tác [deleteEntry] trong một giao dịch, trả mã của mục (mã cũ khi còn trống). Lần uống: trừ lại đúng các
  /// hộp đã trừ (bỏ hộp đã xóa, không trừ quá số còn) và đánh dấu lại lần theo lịch, trừ khi lần đó đã có lần uống
  /// khác. `StateError` khi bản này đã khôi phục rồi; `ArgumentError` khi không phải bản của kho này.
  Future<int> restoreEntry(DeletedEntry deleted);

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

  /// Tạo món nhà nấu ([id] null) hoặc sửa món [id] (thay tên, số phần và toàn bộ nguyên liệu); trả id.
  Future<int> saveHomeRecipe(HomeRecipeInput input, {int? id});

  /// Món nhà nấu chưa bỏ lưu, mới sửa trước; [query] lọc theo tên (không dấu, như món tự lưu).
  Future<List<HomeRecipe>> homeRecipes({String query = '', int limit = 30});

  /// Món nhà nấu [id], kể cả đã bỏ lưu; null khi không có.
  Future<HomeRecipe?> homeRecipeById(int id);

  /// Bỏ lưu món nhà nấu (ẩn khỏi danh sách, lần ghi cũ giữ nguyên).
  Future<void> archiveHomeRecipe(int id);

  Future<int> addProduct(String name, CountUnit unit, double unitsPerServing, {String? barcode});
  Future<Product> productById(int id);

  /// Sản phẩm có mã vạch [barcode]: sản phẩm đang dùng trước (mới thêm trước), không có thì sản phẩm đã lưu trữ
  /// (`Product.archived`); null khi không có.
  Future<Product?> productByBarcode(String barcode);
  Future<List<ProductSummary>> listProducts({bool includeArchived = false});

  /// Các sản phẩm đã lưu trữ, kèm số còn lại và các lần đã uống (đặc tả archived-products), theo thứ tự thêm.
  Future<List<ArchivedProduct>> archivedProducts();
  Future<Map<int, List<ProductIngredient>>> allProductIngredients();
  Future<ProductDetail> productDetail(int productId);
  Future<void> updateProduct(
    int id, {
    required String name,
    required CountUnit countUnit,
    required double unitsPerServing,
    String? barcode,
  });

  /// Ẩn sản phẩm khỏi danh sách và kết thúc mọi lịch của nó từ hôm nay; lần đã uống, hộp giữ nguyên.
  Future<void> archiveProduct(int id);

  /// "Dùng lại": đưa sản phẩm đã lưu trữ về danh sách. Lịch đã kết thúc lúc lưu trữ không chạy lại. `StateError` khi
  /// không còn sản phẩm này.
  Future<void> unarchiveProduct(int id);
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

  Future<DoseResult> recordDose(DoseInput d);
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

  Future<int> addWorkout(DateTime startAt, WorkoutEntry w);
  Future<void> updateWorkout(int id, DateTime startAt, WorkoutEntry w);
  Future<void> deleteWorkout(int id);
  Future<List<WorkoutRecord>> workoutsOn(String day);
  Future<List<WorkoutRecord>> workoutsBetween(String fromDay, String toDay);

  /// Mã các hoạt động ghi gần nhất (theo giờ bắt đầu), mỗi mã một lần, mới nhất trước, tối đa [limit].
  Future<List<String>> recentActivityCodes({int limit = 5});

  /// Hoạt động tự thêm (đặc tả custom-activity) theo mã; mặc định bỏ hoạt động đã xóa (ẩn). Buổi tập đọc ra
  /// ([workoutsOn], [workoutsBetween]) đã kèm số của hoạt động tự thêm (`WorkoutEntry.custom`), kể cả hoạt động đã ẩn.
  Future<List<CustomActivity>> customActivities({bool includeArchived = false});

  /// Thêm hoạt động tự thêm; trả mã. Dữ liệu sai thì `ArgumentError` ([checkCustomActivityInput]).
  Future<int> addCustomActivity(CustomActivityInput input);

  /// Sửa hoạt động tự thêm [id]: buổi tập cũ tính theo số mới. Không còn thì `StateError`.
  Future<void> updateCustomActivity(int id, CustomActivityInput input);

  /// Xóa (ẩn, [archived] true) hay Hoàn tác (false) hoạt động tự thêm [id]. Không còn thì `StateError`.
  Future<void> setCustomActivityArchived(int id, bool archived);

  Future<void> close();

  /// Xuất toàn bộ dữ liệu người dùng dạng JSON đọc được (dùng cho Quyền riêng tư → Xuất dữ liệu).
  Future<Map<String, Object?>> exportReadableJson();

  /// Cùng nội dung với [exportReadableJson] dạng các khúc chữ JSON nối liền nhau, đọc từng phần bảng: ghi thẳng ra tệp
  /// mà không giữ cả bản xuất trong bộ nhớ (nhật ký nhiều năm có hàng trăm nghìn dòng chất).
  Stream<String> readableJsonChunks();
}

/// Bản bộ nhớ (test giao diện). Không có kho: lần uống không trừ hộp nào.
class InMemoryJournalRepository implements JournalRepository {
  /// Bản trong bộ nhớ (test, máy không hỗ trợ): chạy thẳng, không hoàn tác khi lỗi.
  @override
  Future<T> transaction<T>(Future<T> Function() action) => action();

  final _changes = StreamController<JournalChange>.broadcast();
  int _seq = 0;
  HealthConsentStatus? _consent;
  int _ageYears;
  String _ageEnteredOn;
  bool _caution;
  String _cautionAnsweredOn;
  Sex? _sex;
  Profile? _profile;
  bool? _hide;
  DayTimesSettings _dayTimesSettings = const DayTimesSettings();
  HealthConsentStatus? _notificationConsent;
  HealthConsentStatus? _driveConsent;
  OnboardingStep _step = OnboardingStep.bodyProfile;
  final _uiState = <String, String>{};
  final _foods = <FoodEntry>[];
  final _customFoods = <CustomFood>[];
  final _customActivities = <CustomActivity>[];
  final _homeRecipes = <HomeRecipe>[];
  final _products = <Product>[];
  final _ingredients = <ProductIngredient>[];
  final _boxes = <StockBox>[];
  final _schedules = <Schedule>[];

  /// Thời gian biểu (kể cả đã xóa mềm): mã 1 là thời gian biểu mặc định có sẵn (như lược đồ v7).
  final _scheduleSets = <_SetRow>[_SetRow(defaultScheduleSetId, defaultScheduleSetName, '1970-01-01')];
  int _nextSetId = defaultScheduleSetId + 1;

  /// Ngày kết thúc ban đầu của lịch bị tắt (mã lịch → ngày; null: không ngày kết thúc).
  final _suspendedTo = <int, String?>{};
  final _occurrences = <Occurrence>[];
  final _doses = <DoseEntry>[];
  final _workouts = <WorkoutRecord>[];
  final _waters = <WaterRecord>[];

  /// Thời gian biểu uống nước: null khi chưa tạo, không thì đang bật hay tắt.
  bool? _waterEnabled;
  final _waterSlots = <WaterSlot>[];
  final _waterOccurrences = <WaterOccurrence>[];
  int _nextId = 1;

  /// Mặc định khởi tạo sẵn đồng ý [mvpConsentVersion] để tương thích các test giao diện/state cũ.
  InMemoryJournalRepository({
    String? initialConsentVersion = mvpConsentVersion,
    bool initialCaution = false,
    int initialAgeYears = 30,
    String? initialAgeEnteredOn,
    String? initialCautionAnsweredOn,
  }) : _consent = initialConsentVersion == null ? null : HealthConsentStatus(initialConsentVersion, clock.now()),
       _ageYears = initialAgeYears,
       _ageEnteredOn = initialAgeEnteredOn ?? dayKey(clock.now()),
       _caution = initialCaution,
       _cautionAnsweredOn = initialCautionAnsweredOn ?? dayKey(clock.now());

  void _changed(Set<String> tables) {
    _seq++;
    _changes.add(JournalChange(_seq, tables));
  }

  @override
  Stream<JournalChange> get changes => _changes.stream;

  @override
  int get lastChangeSeq => _seq;

  @override
  Future<HealthConsentStatus?> latestHealthConsent() async => _consent;

  @override
  Future<ConsentProfileState?> loadConsentProfile() async => (
    ageYears: _ageYears,
    ageEnteredOn: _ageEnteredOn,
    sex: _profile?.sex ?? _sex,
    caution: _caution,
    cautionAnsweredOn: _cautionAnsweredOn,
  );

  @override
  Future<void> upgradeHealthConsent({
    required String contentVersion,
    required int ageYears,
    Sex? sex,
    required bool caution,
  }) async {
    final today = dayKey(clock.now());
    _consent = HealthConsentStatus(contentVersion, clock.now());
    _sex = sex ?? _sex;
    if (_ageYears != ageYears) {
      _ageYears = ageYears;
      _ageEnteredOn = today;
    }
    _caution = caution;
    _cautionAnsweredOn = today;
    if (_profile != null) {
      final p = _profile!;
      _profile = Profile(
        ageYears: ageYears,
        sex: sex ?? p.sex,
        heightCm: p.heightCm,
        weightKg: p.weightKg,
        stage: p.stage,
        gestationWeek: p.gestationWeek,
        prePregnancyBmi: p.prePregnancyBmi,
        monthsPostpartum: p.monthsPostpartum,
        activityLevel: p.activityLevel,
      );
    }
    _changed(JournalWrites.upgradeHealthConsent);
  }

  @override
  Future<Profile?> loadProfile() async => _profile;
  @override
  Future<void> saveProfile(Profile p) async {
    if (_ageYears != p.ageYears) {
      _ageYears = p.ageYears;
      _ageEnteredOn = dayKey(clock.now());
    }
    _profile = p;
    _changed(JournalWrites.profile);
  }

  @override
  Future<void> saveProfileWithCaution(Profile p, {required bool caution}) async {
    final today = dayKey(clock.now());
    if (_ageYears != p.ageYears) {
      _ageYears = p.ageYears;
      _ageEnteredOn = today;
    }
    _caution = caution;
    _cautionAnsweredOn = today;
    _profile = p;
    _changed(JournalWrites.profile);
  }

  @override
  Future<int?> bumpAgeIfDue(DateTime now) async {
    final bump = computeAgeBump(_ageYears, _ageEnteredOn, now);
    if (bump == null) {
      _changed(JournalWrites.bumpAgeIfDue);
      return null;
    }
    _ageYears = bump.newAgeYears;
    _ageEnteredOn = bump.newEnteredOn;
    if (_profile != null) {
      final p = _profile!;
      _profile = Profile(
        ageYears: bump.newAgeYears,
        sex: p.sex,
        heightCm: p.heightCm,
        weightKg: p.weightKg,
        stage: p.stage,
        gestationWeek: p.gestationWeek,
        prePregnancyBmi: p.prePregnancyBmi,
        monthsPostpartum: p.monthsPostpartum,
        activityLevel: p.activityLevel,
      );
    }
    _uiState[ageBumpedNoticeKey] = '${bump.newAgeYears}';
    _changed(JournalWrites.bumpAgeIfDue);
    return bump.newAgeYears;
  }

  @override
  Future<bool?> loadHideCalories() async => _hide;
  @override
  Future<void> saveHideCalories(bool v) async {
    _hide = v;
    _changed(JournalWrites.settings);
  }

  @override
  Future<DayTimesSettings> loadDayTimesSettings() async => _dayTimesSettings;

  @override
  Future<void> saveDayTimesSettings(DayTimesSettings settings) async {
    _dayTimesSettings = settings;
    _changed(JournalWrites.settings);
  }

  @override
  Future<void> saveShowTipCard(bool show) async {
    _dayTimesSettings = _dayTimesSettings.copyWith(showTipCard: show);
    _changed(JournalWrites.settings);
  }

  @override
  Future<HealthConsentStatus?> latestNotificationConsent() async => _notificationConsent;

  @override
  Future<void> grantNotificationConsent(String contentVersion) async {
    _notificationConsent = HealthConsentStatus(contentVersion, clock.now());
    _changed(JournalWrites.consents);
  }

  @override
  Future<void> withdrawNotificationConsent() async {
    _notificationConsent = null;
    _changed(JournalWrites.consents);
  }

  @override
  Future<HealthConsentStatus?> latestDriveConsent() async => _driveConsent;

  @override
  Future<void> grantDriveConsent(String contentVersion) async {
    _driveConsent = HealthConsentStatus(contentVersion, clock.now());
    _changed(JournalWrites.consents);
  }

  @override
  Future<void> withdrawDriveConsent() async {
    _driveConsent = null;
    _changed(JournalWrites.consents);
  }

  @override
  Future<OnboardingStep> loadOnboardingStep() async => _step;
  @override
  Future<void> saveOnboardingStep(OnboardingStep s) async {
    _step = s;
    _changed(JournalWrites.onboardingStep);
  }

  @override
  Future<String?> getUiState(String key) async => _uiState[key];

  @override
  Future<Map<String, String>> getUiStates(Iterable<String> keys) async => {for (final k in keys) k: ?_uiState[k]};

  @override
  Future<void> setUiState(String key, String value) async {
    _uiState[key] = value;
    _changed(JournalWrites.uiState);
  }

  @override
  Future<void> deleteUiState(String key) async {
    _uiState.remove(key);
    _changed(JournalWrites.uiState);
  }

  @override
  Future<int?> loadAgeBumpedNotice() async => int.tryParse(_uiState[ageBumpedNoticeKey] ?? '');
  @override
  Future<void> clearAgeBumpedNotice() => deleteUiState(ageBumpedNoticeKey);

  @override
  Future<int> addWater(DateTime at, double ml) async {
    final id = _nextId++;
    _waters.add(WaterRecord(id, at, ml));
    _changed(JournalWrites.water);
    return id;
  }

  @override
  Future<void> updateWater(int id, {required DateTime at, required double ml}) async {
    final idx = _waters.indexWhere((w) => w.id == id);
    if (idx >= 0) {
      final oldDay = dayKey(_waters[idx].at);
      final newDay = dayKey(at);
      _waterOccurrences.removeWhere((o) => o.waterEntryId == id && o.day != newDay && oldDay != newDay);
      _waters[idx] = WaterRecord(id, at, ml);
    }
    _changed(JournalWrites.waterEdit);
  }

  @override
  Future<void> deleteWater(int id) async {
    _waters.removeWhere((w) => w.id == id);
    _waterOccurrences.removeWhere((o) => o.waterEntryId == id);
    _changed(JournalWrites.waterEdit);
  }

  @override
  Future<int> entryDayCount({int atMost = 1000, String? fromDay, String? toDay}) async {
    final days = {
      for (final f in _foods) f.day,
      for (final d in _doses) d.day,
      for (final w in _workouts) w.day,
      for (final w in _waters) dayKey(w.at),
    };
    final n = days
        .where((d) => (fromDay == null || d.compareTo(fromDay) >= 0) && (toDay == null || d.compareTo(toDay) <= 0))
        .length;
    return n < atMost ? n : atMost;
  }

  /// Lần nước kèm cờ ghi theo lịch (có dấu đã uống trỏ tới nó).
  WaterRecord _withScheduled(WaterRecord w) =>
      WaterRecord(w.id, w.at, w.ml, scheduled: _waterOccurrences.any((o) => o.waterEntryId == w.id));

  @override
  Future<List<WaterRecord>> waterOn(String day) async =>
      [
        for (final w in _waters)
          if (dayKey(w.at) == day) _withScheduled(w),
      ]..sort((a, b) {
        final c = a.at.compareTo(b.at);
        return c != 0 ? c : a.id.compareTo(b.id);
      });

  @override
  Future<List<WaterRecord>> waterBetween(String fromDay, String toDay) async =>
      [
        for (final w in _waters)
          if (dayKey(w.at).compareTo(fromDay) >= 0 && dayKey(w.at).compareTo(toDay) <= 0) _withScheduled(w),
      ]..sort((a, b) {
        final d = dayKey(a.at).compareTo(dayKey(b.at));
        if (d != 0) return d;
        final c = a.at.compareTo(b.at);
        return c != 0 ? c : a.id.compareTo(b.id);
      });

  @override
  Future<double?> lastWaterMl() async {
    if (_waters.isEmpty) return null;
    final sorted = [..._waters]
      ..sort((a, b) {
        final c = b.at.compareTo(a.at);
        return c != 0 ? c : b.id.compareTo(a.id);
      });
    return sorted.first.ml;
  }

  @override
  Future<WaterSchedule?> waterSchedule() async {
    final enabled = _waterEnabled;
    if (enabled == null) return null;
    return WaterSchedule(enabled: enabled, slots: [..._waterSlots]..sort((a, b) => a.timeOfDay - b.timeOfDay));
  }

  int _waterSlotIndex(int id) {
    final i = _waterSlots.indexWhere((s) => s.id == id);
    if (i < 0) throw StateError('Không có giờ uống nước $id');
    return i;
  }

  void _addWaterSlots(List<WaterSlotInput> slots, DateTime now) {
    for (final s in slots) {
      _waterSlots.add(WaterSlot(_nextId++, s.timeOfDay, s.ml, waterSlotStartsOn(s.timeOfDay, now)));
    }
  }

  @override
  Future<void> createWaterSchedule(List<WaterSlotInput> slots, {required DateTime now}) async {
    checkWaterSlotInputs(slots);
    if (_waterEnabled != null) throw StateError('Đã có thời gian biểu uống nước');
    _waterEnabled = true;
    _addWaterSlots(slots, now);
    _changed(JournalWrites.waterSchedule);
  }

  @override
  Future<void> replaceWaterSlots(List<WaterSlotInput> slots, {required DateTime now}) async {
    checkWaterSlotInputs(slots);
    if (_waterEnabled == null) throw StateError('Chưa có thời gian biểu uống nước');
    _waterSlots.clear();
    _waterOccurrences.clear();
    _addWaterSlots(slots, now);
    _changed(JournalWrites.waterSlots);
  }

  @override
  Future<void> setWaterScheduleEnabled(bool enabled, {required DateTime now}) async {
    final was = _waterEnabled;
    if (was == null) throw StateError('Chưa có thời gian biểu uống nước');
    if (enabled && !was) {
      final today = dayKey(now.toLocal());
      final marked = {
        for (final o in _waterOccurrences)
          if (o.day == today) o.slotId,
      };
      for (var i = 0; i < _waterSlots.length; i++) {
        final s = _waterSlots[i];
        final from = waterSlotStartsOn(s.timeOfDay, now);
        if (!marked.contains(s.id) && from.compareTo(s.startsOn) > 0) {
          _waterSlots[i] = WaterSlot(s.id, s.timeOfDay, s.ml, from);
        }
      }
    }
    _waterEnabled = enabled;
    _changed(JournalWrites.waterSchedule);
  }

  @override
  Future<int> addWaterSlot(int timeOfDay, double ml, {required DateTime now}) async {
    checkWaterSlot(timeOfDay, ml);
    if (_waterEnabled == null) throw StateError('Chưa có thời gian biểu uống nước');
    if (_waterSlots.length >= maxWaterSlots) throw StateError('Đã đủ $maxWaterSlots giờ');
    if (_waterSlots.any((s) => s.timeOfDay == timeOfDay)) throw StateError('Đã có giờ $timeOfDay');
    final id = _nextId++;
    _waterSlots.add(WaterSlot(id, timeOfDay, ml, waterSlotStartsOn(timeOfDay, now)));
    _changed(JournalWrites.waterSlot);
    return id;
  }

  @override
  Future<void> updateWaterSlot(int id, {required int timeOfDay, required double ml, required DateTime now}) async {
    checkWaterSlot(timeOfDay, ml);
    final i = _waterSlotIndex(id);
    if (_waterSlots.any((s) => s.id != id && s.timeOfDay == timeOfDay)) throw StateError('Đã có giờ $timeOfDay');
    final old = _waterSlots[i];
    final today = dayKey(now.toLocal());
    final markedToday = _waterOccurrences.any((o) => o.slotId == id && o.day == today);
    final startsOn = timeOfDay == old.timeOfDay || markedToday ? old.startsOn : waterSlotStartsOn(timeOfDay, now);
    _waterSlots[i] = WaterSlot(id, timeOfDay, ml, startsOn);
    _changed(JournalWrites.waterSlot);
  }

  @override
  Future<void> removeWaterSlot(int id) async {
    _waterSlots.removeWhere((s) => s.id == id);
    _waterOccurrences.removeWhere((o) => o.slotId == id);
    _changed(JournalWrites.waterSlots);
  }

  @override
  Future<WaterScheduleDeletion?> deleteWaterSchedule() async {
    final enabled = _waterEnabled;
    WaterScheduleDeletion? deletion;
    if (enabled != null) {
      deletion = WaterScheduleDeletion(
        enabled: enabled,
        slots: [..._waterSlots]..sort((a, b) => a.timeOfDay - b.timeOfDay),
        occurrences: [..._waterOccurrences],
      );
      _waterEnabled = null;
      _waterSlots.clear();
      _waterOccurrences.clear();
    }
    _changed(JournalWrites.deleteWaterSchedule);
    return deletion;
  }

  @override
  Future<void> undoDeleteWaterSchedule(WaterScheduleDeletion deletion) async {
    if (_waterEnabled != null) throw StateError('Đã có thời gian biểu uống nước');
    _waterEnabled = deletion.enabled;
    _waterSlots.addAll(deletion.slots);
    _waterOccurrences.addAll([
      for (final o in deletion.occurrences)
        if (o.waterEntryId == null || _waters.any((w) => w.id == o.waterEntryId)) o,
    ]);
    _changed(JournalWrites.deleteWaterSchedule);
  }

  @override
  Future<List<WaterOccurrence>> waterOccurrencesOn(String day) async => [
    for (final o in _waterOccurrences)
      if (o.day == day) o,
  ];

  @override
  Future<int?> logScheduledWater(int slotId, {required String day, required DateTime at}) async {
    final slot = _waterSlots[_waterSlotIndex(slotId)];
    final i = _waterOccurrences.indexWhere((o) => o.slotId == slotId && o.day == day);
    int? id;
    if (i < 0 || _waterOccurrences[i].status != OccurrenceStatus.taken) {
      if (i >= 0) _waterOccurrences.removeAt(i);
      id = _nextId++;
      _waters.add(WaterRecord(id, at, slot.ml));
      _waterOccurrences.add(WaterOccurrence(slotId, day, OccurrenceStatus.taken, id));
    }
    _changed(JournalWrites.logScheduledWater);
    return id;
  }

  @override
  Future<void> skipWaterSlot(int slotId, String day) async {
    _waterSlotIndex(slotId);
    if (!_waterOccurrences.any((o) => o.slotId == slotId && o.day == day)) {
      _waterOccurrences.add(WaterOccurrence(slotId, day, OccurrenceStatus.skipped, null));
    }
    _changed(JournalWrites.waterOccurrence);
  }

  @override
  Future<void> clearWaterSkip(int slotId, String day) async {
    _waterOccurrences.removeWhere((o) => o.slotId == slotId && o.day == day && o.status == OccurrenceStatus.skipped);
    _changed(JournalWrites.waterOccurrence);
  }

  @override
  Future<DeletedEntry?> deleteEntry(JournalEntryKind kind, int id) async {
    final Object? entry;
    Occurrence? occurrence;
    WaterOccurrence? waterOccurrence;
    switch (kind) {
      case JournalEntryKind.food:
        entry = _take<FoodEntry>(_foods, (f) => f.id == id);
      case JournalEntryKind.dose:
        final dose = _take(_doses, (d) => d.id == id);
        if (dose != null) {
          _restoreDeductions(dose.deductions);
          occurrence = _take(_occurrences, (o) => o.doseEntryId == id);
        }
        entry = dose;
      case JournalEntryKind.water:
        entry = _take<WaterRecord>(_waters, (w) => w.id == id);
        if (entry != null) waterOccurrence = _take(_waterOccurrences, (o) => o.waterEntryId == id);
      case JournalEntryKind.workout:
        entry = _take<WorkoutRecord>(_workouts, (w) => w.id == id);
    }
    _changed(JournalWrites.entry(kind));
    return entry == null
        ? null
        : _MemoryDeletedEntry(this, kind, id, entry, occurrence, waterOccurrence: waterOccurrence);
  }

  static T? _take<T>(List<T> list, bool Function(T) test) {
    final i = list.indexWhere(test);
    return i < 0 ? null : list.removeAt(i);
  }

  @override
  Future<int> restoreEntry(DeletedEntry deleted) async {
    if (deleted is! _MemoryDeletedEntry || !identical(deleted.owner, this)) {
      throw ArgumentError.value(deleted, 'deleted', 'Không phải bản xóa của kho này');
    }
    if (deleted.restored) throw StateError('Mục này đã khôi phục');
    deleted.restored = true;
    // Bộ đếm mã chỉ tăng nên mã cũ còn trống.
    switch (deleted.entry) {
      case final FoodEntry food:
        _foods.add(food);
      case final DoseEntry dose:
        _addDeletedDose(dose, deleted.occurrence);
      case final WaterRecord water:
        _waters.add(water);
        // Gắn lại dấu đã uống, trừ khi giờ đó không còn hay đã có lần khác đánh dấu.
        if (deleted.waterOccurrence case final o?
            when _waterSlots.any((s) => s.id == o.slotId) &&
                !_waterOccurrences.any(
                  (x) => x.slotId == o.slotId && x.day == o.day && x.status == OccurrenceStatus.taken,
                )) {
          _waterOccurrences
            ..removeWhere((x) => x.slotId == o.slotId && x.day == o.day)
            ..add(o);
        }
      case final WorkoutRecord workout:
        _workouts.add(workout);
    }
    _changed(JournalWrites.entry(deleted.kind));
    return deleted.id;
  }

  void _addDeletedDose(DoseEntry old, Occurrence? occurrence) {
    final deductions = <BoxDeduction>[];
    for (final x in old.deductions) {
      final i = _boxes.indexWhere((b) => b.id == x.boxId);
      if (i < 0) continue;
      final b = _boxes[i];
      final amount = math.min(x.amount, b.remaining);
      if (amount <= 0) continue;
      _boxes[i] = b.withRemaining(roundUnits(b.remaining - amount), at: old.at);
      deductions.add(BoxDeduction(b.id, amount));
    }
    _doses.add(
      DoseEntry(
        id: old.id,
        at: old.at,
        day: old.day,
        productId: old.productId,
        name: old.name,
        kind: old.kind,
        servings: old.servings,
        packVersion: old.packVersion,
        lines: old.lines,
        deductions: List.unmodifiable(deductions),
      ),
    );
    if (occurrence == null) return;
    bool same(Occurrence o) => o.scheduleId == occurrence.scheduleId && o.day == occurrence.day;
    if (_occurrences.any((o) => same(o) && o.status == OccurrenceStatus.taken)) return;
    _occurrences
      ..removeWhere(same)
      ..add(occurrence);
  }

  @override
  Future<int> addFood(FoodEntryInput e) async {
    checkLinesWritable(e.lines);
    final id = _nextId++;
    _foods.add(
      FoodEntry(
        id: id,
        at: e.at,
        day: dayKey(e.at),
        meal: e.meal,
        name: e.name,
        foodRef: e.foodRef,
        portionUnit: e.portionUnit,
        portionQty: e.portionQty,
        labelBasisQty: e.labelBasisQty,
        labelBasisUnit: e.labelBasisUnit,
        addedSugarKnown: e.addedSugarKnown,
        packVersion: e.packVersion,
        lines: List.unmodifiable(e.lines),
      ),
    );
    _changed(JournalWrites.food);
    return id;
  }

  @override
  Future<void> deleteFood(int id) async {
    _foods.removeWhere((f) => f.id == id);
    _changed(JournalWrites.food);
  }

  @override
  Future<FoodEntry?> foodById(int id) async {
    for (final f in _foods) {
      if (f.id == id) return f;
    }
    return null;
  }

  @override
  Future<void> moveFood(int id, DateTime at) async {
    final idx = _foods.indexWhere((f) => f.id == id);
    if (idx < 0) {
      _changed(JournalWrites.food);
      return;
    }
    final f = _foods[idx];
    _foods[idx] = FoodEntry(
      id: f.id,
      at: at,
      day: dayKey(at),
      meal: f.meal,
      name: f.name,
      foodRef: f.foodRef,
      portionUnit: f.portionUnit,
      portionQty: f.portionQty,
      labelBasisQty: f.labelBasisQty,
      labelBasisUnit: f.labelBasisUnit,
      addedSugarKnown: f.addedSugarKnown,
      packVersion: f.packVersion,
      lines: f.lines,
    );
    _changed(JournalWrites.food);
  }

  @override
  Future<void> updateFoodMeta(int id, {required DateTime at, required Meal meal}) async {
    final idx = _foods.indexWhere((f) => f.id == id);
    if (idx < 0) {
      _changed(JournalWrites.food);
      return;
    }
    final f = _foods[idx];
    _foods[idx] = FoodEntry(
      id: f.id,
      at: at,
      day: dayKey(at),
      meal: meal,
      name: f.name,
      foodRef: f.foodRef,
      portionUnit: f.portionUnit,
      portionQty: f.portionQty,
      labelBasisQty: f.labelBasisQty,
      labelBasisUnit: f.labelBasisUnit,
      addedSugarKnown: f.addedSugarKnown,
      packVersion: f.packVersion,
      lines: f.lines,
    );
    _changed(JournalWrites.food);
  }

  @override
  Future<void> scaleLabelFoodPortion(int id, double newQty, {DateTime? at, Meal? meal}) async {
    if (newQty <= 0) throw ArgumentError.value(newQty, 'newQty');
    final idx = _foods.indexWhere((f) => f.id == id);
    if (idx < 0) throw StateError('Không có món $id');
    final f = _foods[idx];
    if (f.labelBasisQty == null) {
      throw StateError('Món không theo nhãn: tính lại theo gói dữ liệu (replaceFoodLines)');
    }
    final factor = newQty / f.portionQty;
    final nextAt = at ?? f.at;
    _foods[idx] = FoodEntry(
      id: f.id,
      at: nextAt,
      day: dayKey(nextAt),
      meal: meal ?? f.meal,
      name: f.name,
      foodRef: f.foodRef,
      portionUnit: f.portionUnit,
      portionQty: newQty,
      labelBasisQty: f.labelBasisQty,
      labelBasisUnit: f.labelBasisUnit,
      addedSugarKnown: f.addedSugarKnown,
      packVersion: f.packVersion,
      lines: List.unmodifiable([for (final l in f.lines) l.scaled(factor)]),
    );
    _changed(JournalWrites.food);
  }

  @override
  Future<void> replaceFoodLines(
    int id, {
    required double portionQty,
    String? portionUnit,
    DateTime? at,
    Meal? meal,
    required List<IntakeLine> lines,
    required String packVersion,
  }) async {
    if (portionQty <= 0) throw ArgumentError.value(portionQty, 'portionQty');
    checkLinesWritable(lines);
    final idx = _foods.indexWhere((f) => f.id == id);
    if (idx < 0) throw StateError('Không có món $id');
    final f = _foods[idx];
    final nextAt = at ?? f.at;
    _foods[idx] = FoodEntry(
      id: f.id,
      at: nextAt,
      day: dayKey(nextAt),
      meal: meal ?? f.meal,
      name: f.name,
      foodRef: f.foodRef,
      portionUnit: portionUnit ?? f.portionUnit,
      portionQty: portionQty,
      labelBasisQty: f.labelBasisQty,
      labelBasisUnit: f.labelBasisUnit,
      addedSugarKnown: f.addedSugarKnown,
      packVersion: packVersion,
      lines: List.unmodifiable(lines),
    );
    _changed(JournalWrites.food);
  }

  @override
  Future<List<FoodEntry>> foodsOn(String day) async => [
    for (final f in _foods)
      if (f.day == day) f,
  ]..sort((a, b) => a.at.compareTo(b.at));

  @override
  Future<List<FoodEntry>> foodsBetween(String fromDay, String toDay) async =>
      [
        for (final f in _foods)
          if (f.day.compareTo(fromDay) >= 0 && f.day.compareTo(toDay) <= 0) f,
      ]..sort((a, b) {
        final c = a.day.compareTo(b.day);
        return c != 0 ? c : a.at.compareTo(b.at);
      });

  @override
  Future<List<FoodEntry>> recentFoods({int limit = 20}) async {
    final sorted = [..._foods]
      ..sort((a, b) {
        final c = b.at.compareTo(a.at);
        return c != 0 ? c : b.id.compareTo(a.id);
      });
    final seen = <String>{};
    final out = <FoodEntry>[];
    for (final f in sorted) {
      final key = f.foodRef ?? 'label:${f.name.trim().toLowerCase()}';
      if (seen.add(key)) {
        out.add(f);
        if (out.length >= limit) break;
      }
    }
    return out;
  }

  @override
  Future<int> saveCustomFood(CustomFoodInput input) async {
    final id = _nextId++;
    _customFoods.add(
      CustomFood(
        id: id,
        name: input.name,
        portionUnit: input.portionUnit,
        labelBasisQty: input.labelBasisQty,
        labelBasisUnit: input.labelBasisUnit,
        createdAt: clock.now(),
        archived: false,
        lines: List.unmodifiable(input.lines),
      ),
    );
    _changed(JournalWrites.saveCustomFood);
    return id;
  }

  @override
  Future<List<CustomFood>> searchCustomFoods(String query, {int limit = 30}) async {
    final q = normalizeSearchAscii(query);
    final active = [
      for (final c in _customFoods)
        if (!c.archived) c,
    ]..sort((a, b) => b.id.compareTo(a.id));
    final out = <CustomFood>[];
    for (final c in active) {
      if (q.isEmpty || normalizeSearchAscii(c.name).contains(q)) {
        out.add(c);
        if (out.length >= limit) break;
      }
    }
    return out;
  }

  @override
  Future<int> saveHomeRecipe(HomeRecipeInput input, {int? id}) async {
    final now = clock.now();
    final i = id == null ? -1 : _homeRecipes.indexWhere((r) => r.id == id);
    if (id != null && i < 0) throw StateError('Không có món nhà nấu $id');
    final recipe = HomeRecipe(
      id: id ?? _nextId++,
      name: input.name,
      servings: input.servings,
      createdAt: i < 0 ? now : _homeRecipes[i].createdAt,
      updatedAt: now,
      archived: false,
      items: List.unmodifiable(input.items),
    );
    if (i < 0) {
      _homeRecipes.add(recipe);
    } else {
      _homeRecipes[i] = recipe;
    }
    _changed(JournalWrites.saveHomeRecipe);
    return recipe.id;
  }

  @override
  Future<List<HomeRecipe>> homeRecipes({String query = '', int limit = 30}) async {
    final q = normalizeSearchAscii(query);
    final active = [
      for (final r in _homeRecipes)
        if (!r.archived && (q.isEmpty || normalizeSearchAscii(r.name).contains(q))) r,
    ]..sort((a, b) => b.updatedAt != a.updatedAt ? b.updatedAt.compareTo(a.updatedAt) : b.id.compareTo(a.id));
    return active.take(limit).toList();
  }

  @override
  Future<HomeRecipe?> homeRecipeById(int id) async => _homeRecipes.where((r) => r.id == id).firstOrNull;

  @override
  Future<void> archiveHomeRecipe(int id) async {
    final i = _homeRecipes.indexWhere((r) => r.id == id);
    if (i >= 0) {
      final r = _homeRecipes[i];
      _homeRecipes[i] = HomeRecipe(
        id: r.id,
        name: r.name,
        servings: r.servings,
        createdAt: r.createdAt,
        updatedAt: r.updatedAt,
        archived: true,
        items: r.items,
      );
    }
    _changed(JournalWrites.archiveHomeRecipe);
  }

  @override
  Future<void> archiveCustomFood(int id) async {
    final idx = _customFoods.indexWhere((c) => c.id == id);
    if (idx < 0) {
      _changed(JournalWrites.archiveCustomFood);
      return;
    }
    final c = _customFoods[idx];
    _customFoods[idx] = CustomFood(
      id: c.id,
      name: c.name,
      portionUnit: c.portionUnit,
      labelBasisQty: c.labelBasisQty,
      labelBasisUnit: c.labelBasisUnit,
      createdAt: c.createdAt,
      archived: true,
      lines: c.lines,
    );
    _changed(JournalWrites.archiveCustomFood);
  }

  @override
  Future<int> addProduct(String name, CountUnit unit, double unitsPerServing, {String? barcode}) async {
    final id = _nextId++;
    _products.add(Product(id, name, unit, unitsPerServing, barcode: barcode));
    _changed(JournalWrites.product);
    return id;
  }

  @override
  Future<Product> productById(int id) async =>
      _products.firstWhere((p) => p.id == id, orElse: () => throw StateError('Không có sản phẩm $id'));

  @override
  Future<Product?> productByBarcode(String barcode) async {
    final found = [
      for (final p in _products)
        if (p.barcode == barcode) p,
    ]..sort((a, b) => a.archived == b.archived ? b.id - a.id : (a.archived ? 1 : -1));
    return found.firstOrNull;
  }

  @override
  Future<List<ArchivedProduct>> archivedProducts() async {
    final now = clock.now();
    return [
      for (final p in _products)
        if (p.archived)
          () {
            final days = [
              for (final d in _doses)
                if (d.productId == p.id) d.day,
            ]..sort();
            return ArchivedProduct(
              product: p,
              validRemaining: summarizeProduct(
                product: p,
                boxes: [
                  for (final b in _boxes)
                    if (b.productId == p.id) b,
                ],
                recentDoses14Days: const [],
                now: now,
              ).validRemaining,
              doseCount: days.length,
              firstDay: days.firstOrNull,
              lastDay: days.lastOrNull,
            );
          }(),
    ];
  }

  @override
  Future<List<ProductSummary>> listProducts({bool includeArchived = false}) async {
    final now = clock.now();
    final today = dayKey(now);
    final from = dayKey(now.subtract(const Duration(days: 13)));
    final out = <ProductSummary>[];
    final scheds = await schedulesFrom(today);
    final markedToday = {for (final o in await occurrencesOn(today)) o.scheduleId};
    for (final p in _products) {
      if (!includeArchived && p.archived) continue;
      final boxes = [
        for (final b in _boxes)
          if (b.productId == p.id) b,
      ];
      final recent = [
        for (final d in _doses)
          if (d.productId == p.id && d.day.compareTo(from) >= 0 && d.day.compareTo(today) <= 0) d,
      ];
      out.add(
        productStockSummary(
          product: p,
          boxes: boxes,
          schedules: [
            for (final s in scheds)
              if (s.productId == p.id) s,
          ],
          markedToday: markedToday,
          recentDoses14Days: recent,
          now: now,
        ),
      );
    }
    return out;
  }

  @override
  Future<Map<int, List<ProductIngredient>>> allProductIngredients() async {
    final out = <int, List<ProductIngredient>>{};
    for (final i in _ingredients) {
      (out[i.productId] ??= []).add(i);
    }
    return out;
  }

  @override
  Future<ProductDetail> productDetail(int productId) async {
    final p = await productById(productId);
    final ing = [
      for (final i in _ingredients)
        if (i.productId == productId) i,
    ];
    final boxes = await boxesOf(productId);
    return ProductDetail(product: p, ingredients: ing, boxes: boxes);
  }

  @override
  Future<void> updateProduct(
    int id, {
    required String name,
    required CountUnit countUnit,
    required double unitsPerServing,
    String? barcode,
  }) async {
    final idx = _products.indexWhere((p) => p.id == id);
    if (idx < 0) throw StateError('Không có sản phẩm $id');
    final old = _products[idx];
    _products[idx] = Product(id, name, countUnit, unitsPerServing, barcode: barcode, archived: old.archived);
    _changed(JournalWrites.product);
  }

  void _setArchived(int id, {required bool archived}) {
    final idx = _products.indexWhere((p) => p.id == id);
    if (idx < 0) throw StateError('Không có sản phẩm $id');
    final old = _products[idx];
    _products[idx] = Product(
      old.id,
      old.name,
      old.countUnit,
      old.unitsPerServing,
      barcode: old.barcode,
      archived: archived,
    );
  }

  @override
  Future<void> unarchiveProduct(int id) async {
    _setArchived(id, archived: false);
    _changed(JournalWrites.product);
  }

  @override
  Future<void> archiveProduct(int id) async {
    _setArchived(id, archived: true);
    final today = dayKey(clock.now());
    for (var i = 0; i < _schedules.length; i++) {
      final s = _schedules[i];
      if (s.productId == id && (s.validTo == null || s.validTo!.compareTo(today) > 0)) {
        final to = today.compareTo(s.validFrom) < 0 ? s.validFrom : today;
        _schedules[i] = s.withValidTo(to);
      }
    }
    _changed(JournalWrites.archiveProduct);
  }

  @override
  Future<void> saveProductIngredients(int productId, List<IngredientDraft> items) async {
    await productById(productId);
    _ingredients.removeWhere((i) => i.productId == productId);
    for (final item in items) {
      _ingredients.add(
        ProductIngredient(
          id: _nextId++,
          productId: productId,
          nutrientId: item.nutrientId,
          freeName: item.freeName,
          form: item.form,
          amountPerServing: item.amountPerServing,
          unit: item.unit,
          labelAmount: item.labelAmount,
          labelUnit: item.labelUnit,
          isCompound: item.isCompound,
          origin: item.origin,
          confirmed: item.confirmed,
          folicAcidUg: item.folicAcidUg,
          labelForm: item.labelForm,
        ),
      );
    }
    _changed(JournalWrites.ingredients);
  }

  @override
  Future<int> addBox(int productId, double remaining, {String? expiryMonth}) async {
    final id = _nextId++;
    _boxes.add(StockBox(id, productId, remaining, expiryMonth, addedAt: clock.now()));
    _changed(JournalWrites.box);
    return id;
  }

  @override
  Future<List<StockBox>> boxesOf(int productId) async => [
    for (final b in _boxes)
      if (b.productId == productId) b,
  ];

  @override
  Future<List<StockBox>> finishedBoxesOf(int productId) async {
    final list = [
      for (final b in _boxes)
        if (b.productId == productId && b.remaining <= 0) b,
    ];
    DateTime key(StockBox b) => b.finishedAt ?? b.addedAt ?? DateTime(0);
    return list..sort((a, b) {
      final c = key(b).compareTo(key(a));
      return c != 0 ? c : b.id.compareTo(a.id);
    });
  }

  @override
  Future<void> updateBox(int boxId, {required double remaining, String? expiryMonth}) async {
    if (remaining < 0) throw ArgumentError.value(remaining, 'remaining');
    final idx = _boxes.indexWhere((b) => b.id == boxId);
    if (idx < 0) throw StateError('Không có hộp $boxId');
    final old = _boxes[idx];
    _boxes[idx] = old.withRemaining(remaining, at: clock.now(), expiry: expiryMonth, changeExpiry: true);
    _changed(JournalWrites.box);
  }

  @override
  Future<DeletedBox?> deleteBox(int boxId) async {
    final box = _take<StockBox>(_boxes, (b) => b.id == boxId);
    if (box == null) return null;
    final links = <(int, BoxDeduction)>[];
    for (var i = 0; i < _doses.length; i++) {
      final d = _doses[i];
      final hits = [
        for (final x in d.deductions)
          if (x.boxId == boxId) x,
      ];
      if (hits.isEmpty) continue;
      links.addAll([for (final x in hits) (d.id, x)]);
      _doses[i] = _withDeductions(d, [
        for (final x in d.deductions)
          if (x.boxId != boxId) x,
      ]);
    }
    _changed(JournalWrites.deleteBox);
    return _MemoryDeletedBox(this, box, links);
  }

  @override
  Future<int> restoreBox(DeletedBox deleted) async {
    if (deleted is! _MemoryDeletedBox || !identical(deleted.owner, this)) {
      throw ArgumentError.value(deleted, 'deleted', 'Không phải bản xóa của kho này');
    }
    if (deleted.restored) throw StateError('Hộp này đã khôi phục');
    deleted.restored = true;
    // Bộ đếm mã chỉ tăng nên mã cũ còn trống; chèn đúng thứ tự mã như bản CSDL.
    final at = _boxes.indexWhere((b) => b.id > deleted.id);
    _boxes.insert(at < 0 ? _boxes.length : at, deleted.box);
    for (final (doseId, x) in deleted.links) {
      final i = _doses.indexWhere((d) => d.id == doseId);
      if (i >= 0) _doses[i] = _withDeductions(_doses[i], [..._doses[i].deductions, x]);
    }
    _changed(JournalWrites.deleteBox);
    return deleted.id;
  }

  static DoseEntry _withDeductions(DoseEntry d, List<BoxDeduction> deductions) => DoseEntry(
    id: d.id,
    at: d.at,
    day: d.day,
    productId: d.productId,
    name: d.name,
    kind: d.kind,
    servings: d.servings,
    packVersion: d.packVersion,
    lines: d.lines,
    deductions: List.unmodifiable(deductions),
  );

  /// Trừ kho theo [planStockDeduction] (quy tắc dùng chung); null khi cần hỏi về hộp hết hạn (không trừ gì).
  ({List<BoxDeduction> deductions, double shortfall})? _planDeduction(
    int productId,
    double servings,
    DateTime at,
    ExpiredBoxChoice expiredChoice,
  ) {
    final prod = _products.firstWhere(
      (p) => p.id == productId,
      orElse: () => throw StateError('Không có sản phẩm $productId'),
    );
    final plan = planStockDeduction(
      boxes: [
        for (final b in _boxes)
          if (b.productId == productId) b,
      ],
      need: doseUnits(servings, prod.unitsPerServing),
      at: at,
      choice: expiredChoice,
    );
    switch (plan) {
      case StockPlanNeedsChoice():
        return null;
      case StockPlanReady(:final deductions, :final shortfall):
        final next = applyStockDeductions(_boxes, deductions, at: at);
        _boxes
          ..clear()
          ..addAll(next);
        return (deductions: deductions, shortfall: shortfall);
    }
  }

  void _restoreDeductions(List<BoxDeduction> deductions) {
    for (final d in deductions) {
      final idx = _boxes.indexWhere((b) => b.id == d.boxId);
      if (idx >= 0) {
        final b = _boxes[idx];
        _boxes[idx] = b.withRemaining(roundUnits(b.remaining + d.amount), at: clock.now());
      }
    }
  }

  @override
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
  }) async {
    final set = setId == null ? _defaultScheduleSetId() : _liveScheduleSet(setId);
    if (setId != null && !set.enabled) throw StateError('Thời gian biểu $setId đang tắt');
    final id = _nextId++;
    _schedules.add(
      Schedule(
        id,
        productId,
        timeOfDay,
        servings,
        validFrom,
        validTo,
        weekdays: weekdays,
        anytime: anytime,
        remind: remind,
        setId: set.id,
      ),
    );
    _changed(JournalWrites.scheduleSet);
    return id;
  }

  _SetRow _liveScheduleSet(int id) {
    for (final s in _scheduleSets) {
      if (s.id == id && s.deletedOn == null) return s;
    }
    throw StateError('Không có thời gian biểu $id');
  }

  /// Thời gian biểu đang bật đầu tiên; chưa có thì tạo thời gian biểu mặc định.
  _SetRow _defaultScheduleSetId() {
    for (final s in _scheduleSets) {
      if (s.deletedOn == null && s.enabled) return s;
    }
    final row = _SetRow(_nextSetId++, _freeScheduleSetName(defaultScheduleSetName), dayKey(clock.now()));
    _scheduleSets.add(row);
    return row;
  }

  String _freeScheduleSetName(String base) {
    final taken = {
      for (final s in _scheduleSets)
        if (s.deletedOn == null) s.name.toLowerCase(),
    };
    var name = base;
    for (var n = 2; taken.contains(name.toLowerCase()); n++) {
      name = '$base $n';
    }
    return name;
  }

  String _checkedScheduleSetName(String raw, {int? exceptId}) {
    final name = raw.trim();
    if (name.isEmpty || name.runes.length > 40) throw ArgumentError.value(raw, 'name', 'Tên từ 1 đến 40 ký tự');
    for (final s in _scheduleSets) {
      if (s.deletedOn == null && s.id != exceptId && s.name.toLowerCase() == name.toLowerCase()) {
        throw StateError('Tên "$name" đã có');
      }
    }
    return name;
  }

  Schedule _scheduleWith(Schedule s, {required String? validTo, bool? suspended}) => Schedule(
    s.id,
    s.productId,
    s.timeOfDay,
    s.servings,
    s.validFrom,
    validTo,
    weekdays: s.weekdays,
    anytime: s.anytime,
    remind: s.remind,
    setId: s.setId,
    suspended: suspended ?? s.suspended,
  );

  /// Ngày một lịch kết thúc khi đóng cả thời gian biểu từ [today]: luôn từ hôm nay; null khi không cần đóng (xem bản
  /// Drift).
  String? _endDayFor(Schedule s, String today) {
    var to = today;
    if (to.compareTo(s.validFrom) < 0) to = s.validFrom;
    if (s.validTo != null && s.validTo!.compareTo(to) <= 0) return null;
    return to;
  }

  /// Ngày sớm nhất lịch [s] được lập lại khi chép hay bật lại từ [today] (xem bản Drift).
  String _restartDay(Schedule s, String today) =>
      _occurrences.any((o) => o.scheduleId == s.id && o.day == today) ? nextDay(today) : today;

  void _disableScheduleSet(_SetRow row, String today) {
    for (final s in _openSchedulesOf(row.id, today)) {
      final to = _endDayFor(s, today);
      if (to == null) continue;
      _suspendedTo[s.id] = s.validTo;
      _schedules[_schedules.indexWhere((x) => x.id == s.id)] = _scheduleWith(s, validTo: to, suspended: true);
    }
    row.enabled = false;
  }

  void _enableScheduleSet(_SetRow row, String today) {
    for (final s in [
      for (final x in _schedules)
        if (x.setId == row.id && x.suspended) x,
    ]) {
      final idx = _schedules.indexWhere((x) => x.id == s.id);
      final end = _suspendedTo[s.id];
      final closedOn = s.validTo;
      if (closedOn != null && closedOn.compareTo(today) >= 0) {
        // Bật lại cùng ngày (hoặc lịch chưa bắt đầu): trả đúng lịch cũ (xem bản Drift).
        final alive = end == null || end.compareTo(_laterDay(today, s.validFrom)) > 0;
        final product = _products.where((p) => p.id == s.productId);
        final usable = product.isNotEmpty && !product.first.archived;
        _schedules[idx] = _scheduleWith(s, validTo: alive && usable ? end : closedOn, suspended: false);
      } else {
        _copySchedule(s, setId: row.id, from: today, to: end);
        _schedules[idx] = _scheduleWith(s, validTo: s.validTo, suspended: false);
      }
      _suspendedTo.remove(s.id);
    }
    row.enabled = true;
  }

  /// Tắt mọi thời gian biểu đang bật trừ [exceptId] (chỉ một thời gian biểu chạy tại một thời điểm).
  void _disableOtherScheduleSets(int exceptId, String today) {
    for (final s in _scheduleSets) {
      if (s.deletedOn == null && s.enabled && s.id != exceptId) _disableScheduleSet(s, today);
    }
  }

  List<Schedule> _openSchedulesOf(int setId, String today) =>
      [
        for (final s in _schedules)
          if (s.setId == setId && !s.suspended && (s.validTo == null || s.validTo!.compareTo(today) > 0)) s,
      ]..sort((a, b) {
        final c = a.timeOfDay.compareTo(b.timeOfDay);
        return c != 0 ? c : a.id.compareTo(b.id);
      });

  bool _copySchedule(Schedule s, {required int setId, required String from, String? to}) {
    if (to != null && to.compareTo(from) <= 0) return false;
    final product = _products.where((p) => p.id == s.productId);
    if (product.isEmpty || product.first.archived) return false;
    _schedules.add(
      Schedule(
        _nextId++,
        s.productId,
        s.timeOfDay,
        s.servings,
        from,
        to,
        weekdays: s.weekdays,
        anytime: s.anytime,
        remind: s.remind,
        setId: setId,
      ),
    );
    return true;
  }

  static String _laterDay(String a, String b) => a.compareTo(b) >= 0 ? a : b;

  @override
  Future<List<ScheduleSet>> scheduleSets() async => [
    for (final s in _scheduleSets)
      if (s.deletedOn == null) ScheduleSet(s.id, s.name, enabled: s.enabled),
  ];

  @override
  Future<int> createScheduleSet(String name, {int? copyFrom, required String today}) async {
    final checked = _checkedScheduleSetName(name);
    final source = copyFrom == null ? null : _liveScheduleSet(copyFrom);
    final row = _SetRow(_nextSetId++, checked, today);
    _scheduleSets.add(row);
    if (source != null) {
      final rows = source.enabled
          ? _openSchedulesOf(source.id, today)
          : [
              for (final s in _schedules)
                if (s.setId == source.id && s.suspended) s,
            ];
      for (final s in rows) {
        _copySchedule(
          s,
          setId: row.id,
          from: _laterDay(_restartDay(s, today), s.validFrom),
          to: source.enabled ? s.validTo : _suspendedTo[s.id],
        );
      }
    }
    // Chỉ một thời gian biểu chạy: cái mới chạy, cái đang chạy trước đó tắt (sau khi đã chép xong từ nó).
    _disableOtherScheduleSets(row.id, today);
    _changed(JournalWrites.scheduleSet);
    return row.id;
  }

  @override
  Future<void> renameScheduleSet(int id, String name) async {
    final row = _liveScheduleSet(id);
    row.name = _checkedScheduleSetName(name, exceptId: id);
    _changed(JournalWrites.scheduleSetName);
  }

  @override
  Future<void> setScheduleSetEnabled(int id, bool enabled, {required String today}) async {
    final row = _liveScheduleSet(id);
    if (row.enabled == enabled) {
      _changed(JournalWrites.scheduleSet);
      return;
    }
    if (!enabled) {
      _disableScheduleSet(row, today);
    } else {
      // Chỉ một thời gian biểu chạy: bật cái này thì cái đang chạy (nếu có) tự tắt.
      _disableOtherScheduleSets(id, today);
      _enableScheduleSet(row, today);
    }
    _changed(JournalWrites.scheduleSet);
  }

  @override
  Future<ScheduleSetDeletion> deleteScheduleSet(int id, {required String today}) async {
    final row = _liveScheduleSet(id);
    final undo = <({int scheduleId, String? previousValidTo, bool wasSuspended, String? suspendedTo})>[];
    for (final s in [
      for (final x in _schedules)
        if (x.setId == id && (x.suspended || x.validTo == null || x.validTo!.compareTo(today) > 0)) x,
    ]) {
      final to = s.suspended ? null : _endDayFor(s, today);
      if (!s.suspended && to == null) continue;
      undo.add((
        scheduleId: s.id,
        previousValidTo: s.validTo,
        wasSuspended: s.suspended,
        suspendedTo: _suspendedTo[s.id],
      ));
      final idx = _schedules.indexWhere((x) => x.id == s.id);
      _schedules[idx] = s.suspended
          ? _scheduleWith(s, validTo: s.validTo, suspended: false)
          : _scheduleWith(s, validTo: to);
      _suspendedTo.remove(s.id);
    }
    row.deletedOn = today;
    _changed(JournalWrites.scheduleSet);
    return ScheduleSetDeletion(id, row.enabled, undo);
  }

  @override
  Future<void> undoDeleteScheduleSet(ScheduleSetDeletion deletion) async {
    final matches = _scheduleSets.where((s) => s.id == deletion.setId && s.deletedOn != null);
    if (matches.isEmpty) return;
    final row = matches.first;
    for (final u in deletion.schedules) {
      final idx = _schedules.indexWhere((x) => x.id == u.scheduleId);
      if (idx < 0) continue;
      _schedules[idx] = _scheduleWith(_schedules[idx], validTo: u.previousValidTo, suspended: u.wasSuspended);
      if (u.wasSuspended) {
        _suspendedTo[u.scheduleId] = u.suspendedTo;
      } else {
        _suspendedTo.remove(u.scheduleId);
      }
    }
    row.name = _freeScheduleSetName(row.name); // trước khi bỏ cờ xóa, kẻo tự trùng với chính nó
    row.deletedOn = null;
    // Chỉ một chạy một lúc: nếu đã có thời gian biểu khác chạy khi chờ Hoàn tác thì cái được hoàn tác về trạng thái tắt.
    if (deletion.wasEnabled && _scheduleSets.any((s) => s.deletedOn == null && s.enabled && s.id != row.id)) {
      _disableScheduleSet(row, dayKey(clock.now()));
    }
    _changed(JournalWrites.scheduleSet);
  }

  @override
  Future<List<Schedule>> suspendedSchedules() async =>
      [
        for (final s in _schedules)
          if (s.suspended) s,
      ]..sort((a, b) {
        final c = a.timeOfDay.compareTo(b.timeOfDay);
        return c != 0 ? c : a.id.compareTo(b.id);
      });

  @override
  Future<ScheduleChange> updateSchedule(
    int id, {
    int? timeOfDay,
    double? servings,
    int? weekdays,
    bool? anytime,
    bool? remind,
    ScheduleEnd? end,
    required String today,
  }) async {
    final idx = _schedules.indexWhere((s) => s.id == id);
    if (idx < 0) throw StateError('Không có lịch $id');
    final old = _schedules[idx];
    final marked = _occurrences.any((o) => o.scheduleId == id && o.day == today);
    var from = marked ? nextDay(today) : today;
    if (from.compareTo(old.validFrom) < 0) from = old.validFrom;
    if (old.validTo != null && old.validTo!.compareTo(from) <= 0) throw StateError('Lịch $id đã đóng');
    _schedules[idx] = old.withValidTo(from);
    final newId = _nextId++;
    _schedules.add(
      Schedule(
        newId,
        old.productId,
        timeOfDay ?? old.timeOfDay,
        servings ?? old.servings,
        from,
        end == null ? old.validTo : end.validTo,
        weekdays: weekdays ?? old.weekdays,
        anytime: anytime ?? old.anytime,
        remind: remind ?? old.remind,
        setId: old.setId,
      ),
    );
    _changed(JournalWrites.schedule);
    return ScheduleChange(newId, from);
  }

  @override
  Future<String> endSchedule(int id, {required String today}) async {
    final idx = _schedules.indexWhere((s) => s.id == id);
    if (idx < 0) throw StateError('Không có lịch $id');
    final old = _schedules[idx];
    final closed = old.validTo;
    final marked = _occurrences.any((o) => o.scheduleId == id && o.day == today);
    var to = marked ? nextDay(today) : today;
    if (to.compareTo(old.validFrom) < 0) to = old.validFrom;
    // Lịch đã đóng sớm hơn thì giữ; đóng muộn hơn (lịch một lần) thì rút lại.
    if (closed != null && closed.compareTo(to) <= 0) {
      _changed(JournalWrites.schedule);
      return closed;
    }
    _schedules[idx] = old.withValidTo(to);
    _changed(JournalWrites.schedule);
    return to;
  }

  @override
  Future<List<Schedule>> schedulesFrom(String day) async =>
      [
        for (final s in _schedules)
          if (s.validTo == null || s.validTo!.compareTo(day) > 0) s,
      ]..sort((a, b) {
        final c = a.timeOfDay.compareTo(b.timeOfDay);
        return c != 0 ? c : a.id.compareTo(b.id);
      });

  @override
  Future<List<Schedule>> schedulesOn(String day) async =>
      [
        for (final s in _schedules)
          if (s.runsOn(day)) s,
      ]..sort((a, b) {
        final c = a.timeOfDay.compareTo(b.timeOfDay);
        return c != 0 ? c : a.id.compareTo(b.id);
      });

  @override
  Future<List<Occurrence>> occurrencesOn(String day) async => [
    for (final o in _occurrences)
      if (o.day == day) o,
  ];

  @override
  Future<List<Occurrence>> occurrencesBetween(String fromDay, String toDay) async =>
      [
        for (final o in _occurrences)
          if (o.day.compareTo(fromDay) >= 0 && o.day.compareTo(toDay) <= 0) o,
      ]..sort((a, b) {
        final c = a.day.compareTo(b.day);
        return c != 0 ? c : a.scheduleId.compareTo(b.scheduleId);
      });

  @override
  Future<void> skipOccurrence(OccurrenceRef o) async {
    final idx = _occurrences.indexWhere((x) => x.scheduleId == o.scheduleId && x.day == o.day);
    if (idx >= 0 && _occurrences[idx].status == OccurrenceStatus.taken) {
      throw StateError('Lần này đã đánh dấu đã uống');
    }
    if (idx < 0) {
      _occurrences.add(Occurrence(o.scheduleId, o.day, OccurrenceStatus.skipped, null));
    }
    _changed(JournalWrites.occurrence);
  }

  @override
  Future<void> clearOccurrence(OccurrenceRef o) async {
    final idx = _occurrences.indexWhere((x) => x.scheduleId == o.scheduleId && x.day == o.day);
    if (idx < 0) {
      _changed(JournalWrites.dose);
      return;
    }
    final doseId = _occurrences[idx].doseEntryId;
    if (doseId != null) {
      await deleteDose(doseId);
    } else {
      _occurrences.removeAt(idx);
      _changed(JournalWrites.dose);
    }
  }

  @override
  Future<void> relinkDoseOccurrence(int doseId, OccurrenceRef? newOccurrence) async {
    _occurrences.removeWhere((o) => o.doseEntryId == doseId);
    if (newOccurrence != null) {
      final idx = _occurrences.indexWhere(
        (x) => x.scheduleId == newOccurrence.scheduleId && x.day == newOccurrence.day,
      );
      if (idx >= 0 && _occurrences[idx].status == OccurrenceStatus.taken) {
        throw StateError('Lần này đã đánh dấu đã uống');
      }
      if (idx >= 0) {
        _occurrences[idx] = Occurrence(newOccurrence.scheduleId, newOccurrence.day, OccurrenceStatus.taken, doseId);
      } else {
        _occurrences.add(Occurrence(newOccurrence.scheduleId, newOccurrence.day, OccurrenceStatus.taken, doseId));
      }
    }
    _changed(JournalWrites.occurrence);
  }

  @override
  Future<DoseResult> recordDose(DoseInput d) async {
    checkLinesWritable(d.lines);
    if (d.servings <= 0) throw ArgumentError.value(d.servings, 'servings');
    if (d.occurrence != null) {
      final o = d.occurrence!;
      final existing = _occurrences.where((x) => x.scheduleId == o.scheduleId && x.day == o.day).firstOrNull;
      if (existing != null && existing.status == OccurrenceStatus.taken) {
        throw StateError('Lần này đã đánh dấu đã uống');
      }
    }
    var deductions = const <BoxDeduction>[];
    var shortfall = 0.0;
    if (d.productId != null && d.deductStock) {
      final res = _planDeduction(d.productId!, d.servings, d.at, d.expiredBoxes);
      if (res == null) {
        _changed(JournalWrites.dose);
        return const NeedsExpiredChoice();
      }
      deductions = res.deductions;
      shortfall = res.shortfall;
    }
    final id = _nextId++;
    _doses.add(
      DoseEntry(
        id: id,
        at: d.at,
        day: dayKey(d.at),
        productId: d.productId,
        name: d.name,
        kind: d.kind,
        servings: d.servings,
        packVersion: d.packVersion,
        lines: List.unmodifiable(d.lines),
        deductions: List.unmodifiable(deductions),
      ),
    );
    if (d.occurrence != null) {
      final o = d.occurrence!;
      final idx = _occurrences.indexWhere((x) => x.scheduleId == o.scheduleId && x.day == o.day);
      final occ = Occurrence(o.scheduleId, o.day, OccurrenceStatus.taken, id);
      if (idx >= 0) {
        _occurrences[idx] = occ;
      } else {
        _occurrences.add(occ);
      }
    }
    _changed(JournalWrites.dose);
    return DoseRecorded(id, shortfall);
  }

  @override
  Future<DoseResult> updateDose(UpdateDoseInput input) async {
    checkLinesWritable(input.lines);
    if (input.servings <= 0) throw ArgumentError.value(input.servings, 'servings');
    final idx = _doses.indexWhere((d) => d.id == input.doseId);
    if (idx < 0) throw StateError('Không có lần uống ${input.doseId}');
    final old = _doses[idx];
    // Tạm hoàn kho trong bộ nhớ để kiểm tra; nếu NeedsExpiredChoice thì khôi phục nguyên trạng.
    _restoreDeductions(old.deductions);
    var newDeductions = const <BoxDeduction>[];
    var shortfall = 0.0;
    if (old.productId != null && old.deductions.isNotEmpty) {
      final res = _planDeduction(old.productId!, input.servings, input.at, input.expiredBoxes);
      if (res == null) {
        // Hoàn tác lại trạng thái kho cũ (trừ lại như cũ) vì chưa sửa.
        for (final d in old.deductions) {
          final bi = _boxes.indexWhere((b) => b.id == d.boxId);
          if (bi >= 0) {
            final b = _boxes[bi];
            _boxes[bi] = b.withRemaining(roundUnits(b.remaining - d.amount), at: old.at);
          }
        }
        _changed(JournalWrites.updateDose);
        return const NeedsExpiredChoice();
      }
      newDeductions = res.deductions;
      shortfall = res.shortfall;
    } else if (old.productId != null) {
      final res = _planDeduction(old.productId!, input.servings, input.at, input.expiredBoxes);
      if (res == null) {
        _changed(JournalWrites.updateDose);
        return const NeedsExpiredChoice();
      }
      newDeductions = res.deductions;
      shortfall = res.shortfall;
    }
    _doses[idx] = DoseEntry(
      id: old.id,
      at: input.at,
      day: dayKey(input.at),
      productId: old.productId,
      name: input.name ?? old.name,
      kind: old.kind,
      servings: input.servings,
      packVersion: input.packVersion,
      lines: List.unmodifiable(newDeductions.isEmpty && old.productId != null ? input.lines : input.lines),
      deductions: List.unmodifiable(newDeductions),
    );
    _changed(JournalWrites.updateDose);
    return DoseRecorded(old.id, shortfall);
  }

  @override
  Future<void> moveDose(int id, DateTime at) async {
    final idx = _doses.indexWhere((d) => d.id == id);
    if (idx < 0) {
      _changed(JournalWrites.moveDose);
      return;
    }
    final old = _doses[idx];
    _doses[idx] = DoseEntry(
      id: old.id,
      at: at,
      day: dayKey(at),
      productId: old.productId,
      name: old.name,
      kind: old.kind,
      servings: old.servings,
      packVersion: old.packVersion,
      lines: old.lines,
      deductions: old.deductions,
    );
    _changed(JournalWrites.moveDose);
  }

  @override
  Future<void> deleteDose(int id) async {
    final idx = _doses.indexWhere((d) => d.id == id);
    if (idx >= 0) {
      _restoreDeductions(_doses[idx].deductions);
      _doses.removeAt(idx);
      _occurrences.removeWhere((o) => o.doseEntryId == id);
      _changed(JournalWrites.dose);
    }
  }

  @override
  Future<DoseSnapshot?> doseSnapshot(int id) async {
    final d = _doses.where((x) => x.id == id).firstOrNull;
    if (d == null) return null;
    final o = _occurrences.where((x) => x.doseEntryId == id).firstOrNull;
    return DoseSnapshot(d, o == null ? null : OccurrenceRef(o.scheduleId, o.day));
  }

  @override
  Future<void> restoreDose(DoseSnapshot snapshot) async {
    final e = snapshot.entry;
    final idx = _doses.indexWhere((x) => x.id == e.id);
    if (idx < 0) throw StateError('Không có lần uống ${e.id}');
    _restoreDeductions(_doses[idx].deductions);
    final next = applyStockDeductions(_boxes, e.deductions, at: e.at);
    _boxes
      ..clear()
      ..addAll(next);
    _doses[idx] = e;
    _occurrences.removeWhere((o) => o.doseEntryId == e.id);
    final o = snapshot.occurrence;
    if (o != null) {
      _occurrences
        ..removeWhere((x) => x.scheduleId == o.scheduleId && x.day == o.day)
        ..add(Occurrence(o.scheduleId, o.day, OccurrenceStatus.taken, e.id));
    }
    _changed(JournalWrites.restoreDose);
  }

  @override
  Future<List<DoseEntry>> dosesOn(String day) async => [
    for (final d in _doses)
      if (d.day == day) d,
  ]..sort((a, b) => a.at.compareTo(b.at));

  @override
  Future<List<DoseEntry>> dosesBetween(String fromDay, String toDay) async =>
      [
        for (final d in _doses)
          if (d.day.compareTo(fromDay) >= 0 && d.day.compareTo(toDay) <= 0) d,
      ]..sort((a, b) {
        final c = a.day.compareTo(b.day);
        return c != 0 ? c : a.at.compareTo(b.at);
      });

  @override
  Future<int> addWorkout(DateTime startAt, WorkoutEntry w) async {
    final id = _nextId++;
    final d = dayKey(startAt);
    _workouts.add(
      WorkoutRecord(id, startAt, d, WorkoutEntry(activityCode: w.activityCode, minutes: w.minutes, day: d)),
    );
    _changed(JournalWrites.workout);
    return id;
  }

  @override
  Future<void> updateWorkout(int id, DateTime startAt, WorkoutEntry w) async {
    final idx = _workouts.indexWhere((x) => x.id == id);
    if (idx < 0) {
      _changed(JournalWrites.workout);
      return;
    }
    final d = dayKey(startAt);
    _workouts[idx] = WorkoutRecord(
      id,
      startAt,
      d,
      WorkoutEntry(activityCode: w.activityCode, minutes: w.minutes, day: d),
    );
    _changed(JournalWrites.workout);
  }

  @override
  Future<void> deleteWorkout(int id) async {
    _workouts.removeWhere((w) => w.id == id);
    _changed(JournalWrites.workout);
  }

  @override
  Future<List<WorkoutRecord>> workoutsOn(String day) async => [
    for (final w in _workouts)
      if (w.day == day) _withCustom(w),
  ]..sort((a, b) => a.startAt.compareTo(b.startAt));

  @override
  Future<List<WorkoutRecord>> workoutsBetween(String fromDay, String toDay) async =>
      [
        for (final w in _workouts)
          if (w.day.compareTo(fromDay) >= 0 && w.day.compareTo(toDay) <= 0) _withCustom(w),
      ]..sort((a, b) {
        final c = a.day.compareTo(b.day);
        return c != 0 ? c : a.startAt.compareTo(b.startAt);
      });

  /// Buổi tập kèm số của hoạt động tự thêm hiện tại (như phép nối của bản CSDL).
  WorkoutRecord _withCustom(WorkoutRecord w) {
    final id = customActivityIdOf(w.workout.activityCode);
    final c = id == null ? null : _customActivities.where((a) => a.id == id).firstOrNull;
    return WorkoutRecord(
      w.id,
      w.startAt,
      w.day,
      WorkoutEntry(activityCode: w.workout.activityCode, minutes: w.workout.minutes, day: w.day, custom: c?.params),
      customName: c?.name,
    );
  }

  @override
  Future<List<CustomActivity>> customActivities({bool includeArchived = false}) async => [
    for (final a in _customActivities)
      if (includeArchived || !a.archived) a,
  ];

  @override
  Future<int> addCustomActivity(CustomActivityInput input) async {
    checkCustomActivityInput(input);
    final id = _nextId++;
    _customActivities.add(
      CustomActivity(
        id: id,
        name: input.name.trim(),
        kcalPerHour: input.kcalPerHour,
        intensity: input.intensity,
        muscleStrengthening: input.muscleStrengthening,
      ),
    );
    _changed(JournalWrites.customActivity);
    return id;
  }

  @override
  Future<void> updateCustomActivity(int id, CustomActivityInput input) async {
    checkCustomActivityInput(input);
    final i = _customActivities.indexWhere((a) => a.id == id);
    if (i < 0) throw StateError('Không còn hoạt động $id');
    _customActivities[i] = CustomActivity(
      id: id,
      name: input.name.trim(),
      kcalPerHour: input.kcalPerHour,
      intensity: input.intensity,
      muscleStrengthening: input.muscleStrengthening,
      archived: _customActivities[i].archived,
    );
    _changed(JournalWrites.customActivity);
  }

  @override
  Future<void> setCustomActivityArchived(int id, bool archived) async {
    final i = _customActivities.indexWhere((a) => a.id == id);
    if (i < 0) throw StateError('Không còn hoạt động $id');
    final a = _customActivities[i];
    _customActivities[i] = CustomActivity(
      id: id,
      name: a.name,
      kcalPerHour: a.kcalPerHour,
      intensity: a.intensity,
      muscleStrengthening: a.muscleStrengthening,
      archived: archived,
    );
    _changed(JournalWrites.customActivity);
  }

  @override
  Future<List<String>> recentActivityCodes({int limit = 5}) async {
    final newest = [..._workouts]
      ..sort((a, b) {
        final c = b.startAt.compareTo(a.startAt);
        return c != 0 ? c : b.id.compareTo(a.id);
      });
    return {for (final w in newest) w.workout.activityCode}.take(limit).toList();
  }

  @override
  Future<void> close() async => _changes.close();

  @override
  Stream<String> readableJsonChunks() async* {
    yield jsonEncode(await exportReadableJson());
  }

  @override
  Future<Map<String, Object?>> exportReadableJson() async => {
    'app': 'WholeWell',
    'schemaVersion': currentSchemaVersion,
    'exportedAt': clock.now().toUtc().toIso8601String(),
    'consent': _consent == null
        ? null
        : {'contentVersion': _consent!.contentVersion, 'grantedAt': _consent!.grantedAt.toUtc().toIso8601String()},
    'profile': _profile == null
        ? null
        : {
            'ageYears': _ageYears,
            'caution': _caution,
            'sex': _profile!.sex.name,
            'heightCm': _profile!.heightCm,
            'weightKg': _profile!.weightKg,
            'activityLevel': _profile!.activityLevel.name,
          },
    'settings': {
      'hideCalories': _hide,
      'wake': _dayTimesSettings.wake,
      'breakfast': _dayTimesSettings.breakfast,
      'lunch': _dayTimesSettings.lunch,
      'dinner': _dayTimesSettings.dinner,
      'sleep': _dayTimesSettings.sleep,
      'dayTimesConfirmed': _dayTimesSettings.dayTimesConfirmed,
      'showTipCard': _dayTimesSettings.showTipCard,
      'hasBreakfast': _dayTimesSettings.hasBreakfast,
      'hasLunch': _dayTimesSettings.hasLunch,
      'hasDinner': _dayTimesSettings.hasDinner,
      'reminderShowDetails': _dayTimesSettings.reminderShowDetails,
    },
    'foodsCount': _foods.length,
    'dosesCount': _doses.length,
    'watersCount': _waters.length,
    'workoutsCount': _workouts.length,
    'productsCount': _products.length,
    'schedulesCount': _schedules.length,
  };
}

/// Mục đã xóa của bản bộ nhớ: giữ nguyên bản ghi và lần theo lịch đã gắn.
/// Hộp đã xóa của bản bộ nhớ: hộp và dòng trừ kho của từng lần uống.
final class _MemoryDeletedBox implements DeletedBox {
  _MemoryDeletedBox(this.owner, this.box, this.links);

  final InMemoryJournalRepository owner;
  final StockBox box;
  final List<(int, BoxDeduction)> links;
  bool restored = false;

  @override
  int get id => box.id;
}

final class _MemoryDeletedEntry implements DeletedEntry {
  _MemoryDeletedEntry(this.owner, this.kind, this.id, this.entry, this.occurrence, {this.waterOccurrence});

  final InMemoryJournalRepository owner;

  @override
  final JournalEntryKind kind;

  @override
  final int id;

  /// `FoodEntry`, `DoseEntry`, `WaterRecord` hoặc `WorkoutRecord`.
  final Object entry;
  final Occurrence? occurrence;

  /// Dấu đã uống của giờ uống nước trỏ tới lần nước này (nếu ghi theo lịch).
  final WaterOccurrence? waterOccurrence;
  bool restored = false;
}

/// Một thời gian biểu trong bản bộ nhớ (đổi tên, bật tắt, xóa mềm tại chỗ).
class _SetRow {
  _SetRow(this.id, this.name, this.createdAt);

  final int id;
  String name;
  final String createdAt;
  bool enabled = true;
  String? deletedOn;
}
