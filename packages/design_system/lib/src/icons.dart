/// Biểu tượng của app (thiết kế dai-tu-giao-dien, mục Biểu tượng): bộ Phosphor, khai theo nghĩa ở một chỗ. Muốn đổi biểu
/// tượng của một việc thì chỉ sửa tệp này; màn không dùng thẳng tên của Phosphor.
library;

import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import 'ds_colors.dart';
import 'tokens.dart';

/// Biểu tượng hai tông: lớp nền và lớp nét, vẽ bằng [DuotoneIcon].
typedef DuotoneIconData = PhosphorDuotoneIconData;

/// Hai kiểu Phosphor app không dùng. Phông không có biểu tượng nào được dùng thì Flutter đóng nguyên tệp vào APK (Light và
/// Thin: 420 KB nén); giữ một biểu tượng của mỗi kiểu thì bước build rút phông còn khoảng 1 KB.
@pragma('vm:entry-point')
const unusedFontProbe = <IconData>[PhosphorIconsLight.x, PhosphorIconsThin.x];

/// Biểu tượng nét thường, dùng với [Icon]: mũi tên, biểu tượng trong nút, trong menu, dấu nhỏ trong dòng chữ.
abstract final class AppIcons {
  // Điều hướng.
  static const IconData back = PhosphorIconsRegular.arrowLeft;
  static const IconData close = PhosphorIconsRegular.x;
  static const IconData more = PhosphorIconsRegular.dotsThreeVertical;
  static const IconData chevronLeft = PhosphorIconsRegular.caretLeft;
  static const IconData chevronRight = PhosphorIconsRegular.caretRight;
  static const IconData chevronDoubleRight = PhosphorIconsRegular.caretDoubleRight;
  static const IconData chevronUp = PhosphorIconsRegular.caretUp;
  static const IconData chevronDown = PhosphorIconsRegular.caretDown;

  /// ▾ tô đặc cạnh ngày đang xem.
  static const IconData dropDown = PhosphorIconsFill.caretDown;

  // Việc trong nút, menu.
  static const IconData add = PhosphorIconsRegular.plus;
  static const IconData minus = PhosphorIconsRegular.minus;
  static const IconData edit = PhosphorIconsRegular.pencilSimple;
  static const IconData delete = PhosphorIconsRegular.trash;
  static const IconData check = PhosphorIconsRegular.check;
  static const IconData checkAll = PhosphorIconsRegular.checks;
  static const IconData uncheckAll = PhosphorIconsRegular.xCircle;
  static const IconData copy = PhosphorIconsRegular.copy;
  static const IconData search = PhosphorIconsRegular.magnifyingGlass;
  static const IconData sort = PhosphorIconsRegular.arrowsDownUp;
  static const IconData retry = PhosphorIconsRegular.arrowClockwise;
  static const IconData settings = PhosphorIconsRegular.gear;
  static const IconData signIn = PhosphorIconsRegular.signIn;
  static const IconData switchAccount = PhosphorIconsRegular.userSwitch;
  static const IconData show = PhosphorIconsRegular.eye;
  static const IconData hide = PhosphorIconsRegular.eyeSlash;
  static const IconData calendar = PhosphorIconsRegular.calendarBlank;
  static const IconData timetable = PhosphorIconsRegular.calendarCheck;
  static const IconData reminder = PhosphorIconsRegular.bell;
  static const IconData file = PhosphorIconsRegular.folderOpen;
  static const IconData camera = PhosphorIconsRegular.camera;
  static const IconData scanBarcode = PhosphorIconsRegular.barcode;
  static const IconData scanText = PhosphorIconsRegular.scan;
  static const IconData torchOff = PhosphorIconsRegular.flashlight;
  static const IconData torchOn = PhosphorIconsFill.flashlight;
  static const IconData unsave = PhosphorIconsRegular.bookmarkSimple;

  // Nút chọn Giao diện.
  static const IconData themeSystem = PhosphorIconsRegular.circleHalf;
  static const IconData themeLight = PhosphorIconsRegular.sun;
  static const IconData themeDark = PhosphorIconsRegular.moon;

  // Dấu nhỏ trong dòng chữ.
  static const IconData info = PhosphorIconsRegular.info;
  static const IconData warning = PhosphorIconsRegular.warning;
  static const IconData error = PhosphorIconsRegular.warningCircle;
  static const IconData checkCircle = PhosphorIconsRegular.checkCircle;
  static const IconData checkCircleFill = PhosphorIconsFill.checkCircle;
  static const IconData checkbox = PhosphorIconsRegular.checkSquare;
  static const IconData checkboxEmpty = PhosphorIconsRegular.square;
  static const IconData arrowUp = PhosphorIconsRegular.arrowUp;
  static const IconData arrowDown = PhosphorIconsRegular.arrowDown;

  /// Nói tên món (đặc tả voice-input).
  static const IconData microphone = PhosphorIconsRegular.microphone;

  // Dấu 14 dp trong vòng tròn trạng thái: nét đậm, nét thường ở cỡ này quá mảnh.
  static const IconData markDone = PhosphorIconsBold.check;
  static const IconData markDue = PhosphorIconsBold.clock;
  static const IconData markSkipped = PhosphorIconsBold.minus;

  // Thanh tab: nét thường, mục đang chọn tô đặc.
  static const IconData tabToday = PhosphorIconsRegular.calendarDots;
  static const IconData tabTodaySelected = PhosphorIconsFill.calendarDots;
  static const IconData tabSupplements = PhosphorIconsRegular.pill;
  static const IconData tabSupplementsSelected = PhosphorIconsFill.pill;
  static const IconData tabMe = PhosphorIconsRegular.user;
  static const IconData tabMeSelected = PhosphorIconsFill.user;
}

/// Biểu tượng hai tông: ô biểu tượng đầu dòng (`IconBadge`), đầu thẻ lưu ý, trạng thái trống và lỗi.
abstract final class AppDuotone {
  // Trụ cột.
  static const DuotoneIconData food = PhosphorIconsDuotone.forkKnife;
  static const DuotoneIconData fortifiedFood = PhosphorIconsDuotone.pintGlass;
  static const DuotoneIconData savedFood = PhosphorIconsDuotone.bookmarkSimple;
  static const DuotoneIconData homeRecipe = PhosphorIconsDuotone.cookingPot;
  static const DuotoneIconData supplement = PhosphorIconsDuotone.pill;
  static const DuotoneIconData water = PhosphorIconsDuotone.drop;
  static const DuotoneIconData energy = PhosphorIconsDuotone.flame;
  static const DuotoneIconData workout = PhosphorIconsDuotone.barbell;

  // Kho, lịch, giờ.
  static const DuotoneIconData stock = PhosphorIconsDuotone.package;
  static const DuotoneIconData time = PhosphorIconsDuotone.clock;
  static const DuotoneIconData reminder = PhosphorIconsDuotone.bell;
  static const DuotoneIconData timetable = PhosphorIconsDuotone.calendarCheck;
  static const DuotoneIconData calendar = PhosphorIconsDuotone.calendarBlank;
  static const DuotoneIconData endDate = PhosphorIconsDuotone.calendarX;
  static const DuotoneIconData repeat = PhosphorIconsDuotone.repeat;
  static const DuotoneIconData pause = PhosphorIconsDuotone.pause;
  static const DuotoneIconData paused = PhosphorIconsDuotone.pauseCircle;
  static const DuotoneIconData resume = PhosphorIconsDuotone.play;
  static const DuotoneIconData unmarked = PhosphorIconsDuotone.dotsThreeCircle;
  static const DuotoneIconData wakeUp = PhosphorIconsDuotone.alarm;
  static const DuotoneIconData sleep = PhosphorIconsDuotone.moonStars;

  // Hồ sơ, cài đặt, quyền riêng tư.
  static const DuotoneIconData profile = PhosphorIconsDuotone.user;
  static const DuotoneIconData display = PhosphorIconsDuotone.eye;
  static const DuotoneIconData appearance = PhosphorIconsDuotone.circleHalf;
  static const DuotoneIconData privacy = PhosphorIconsDuotone.lock;
  static const DuotoneIconData consent = PhosphorIconsDuotone.shieldCheck;
  static const DuotoneIconData withdrawConsent = PhosphorIconsDuotone.shieldSlash;
  static const DuotoneIconData document = PhosphorIconsDuotone.fileText;
  static const DuotoneIconData sources = PhosphorIconsDuotone.bookOpen;
  static const DuotoneIconData device = PhosphorIconsDuotone.deviceMobile;
  static const DuotoneIconData offline = PhosphorIconsDuotone.wifiSlash;

  // Sao lưu.
  static const DuotoneIconData backup = PhosphorIconsDuotone.cloudArrowUp;
  static const DuotoneIconData restore = PhosphorIconsDuotone.cloudArrowDown;
  static const DuotoneIconData drive = PhosphorIconsDuotone.cloud;
  static const DuotoneIconData file = PhosphorIconsDuotone.folderOpen;
  static const DuotoneIconData export = PhosphorIconsDuotone.downloadSimple;
  static const DuotoneIconData report = PhosphorIconsDuotone.fileCsv;

  /// Xuất nhật ký lỗi (Quyền riêng tư).
  static const DuotoneIconData errorLog = PhosphorIconsDuotone.bug;

  // Việc làm được từ một dòng. Dấu cộng, dấu tích hai tông của Phosphor có nền hình vuông, nằm trong ô biểu tượng thành ô
  // lồng ô: dùng nét thường cho cả hai lớp.
  static const DuotoneIconData add = DuotoneIconData(PhosphorIconsRegular.plus, PhosphorIconsRegular.plus);
  static const DuotoneIconData addCircle = PhosphorIconsDuotone.plusCircle;
  static const DuotoneIconData edit = PhosphorIconsDuotone.pencilSimple;
  static const DuotoneIconData manualEntry = PhosphorIconsDuotone.notePencil;
  static const DuotoneIconData delete = PhosphorIconsDuotone.trash;
  static const DuotoneIconData archive = PhosphorIconsDuotone.archive;
  static const DuotoneIconData check = DuotoneIconData(PhosphorIconsRegular.check, PhosphorIconsRegular.check);
  static const DuotoneIconData checkCircle = PhosphorIconsDuotone.checkCircle;
  static const DuotoneIconData camera = PhosphorIconsDuotone.camera;
  static const DuotoneIconData photo = PhosphorIconsDuotone.image;
  static const DuotoneIconData list = PhosphorIconsDuotone.listBullets;

  // Nhãn sản phẩm.
  static const DuotoneIconData otherIngredients = PhosphorIconsDuotone.shapes;
  static const DuotoneIconData oil = PhosphorIconsDuotone.dropHalf;

  // Mức lưu ý, trạng thái.
  static const DuotoneIconData info = PhosphorIconsDuotone.info;
  static const DuotoneIconData warning = PhosphorIconsDuotone.warning;
  static const DuotoneIconData error = PhosphorIconsDuotone.warningCircle;
  static const DuotoneIconData tip = PhosphorIconsDuotone.lightbulb;
  static const DuotoneIconData empty = PhosphorIconsDuotone.tray;

  // Loại hoạt động của buổi tập.
  static const DuotoneIconData walk = PhosphorIconsDuotone.personSimpleWalk;
  static const DuotoneIconData stairs = PhosphorIconsDuotone.stairs;
  static const DuotoneIconData hike = PhosphorIconsDuotone.personSimpleHike;
  static const DuotoneIconData run = PhosphorIconsDuotone.personSimpleRun;
  static const DuotoneIconData bike = PhosphorIconsDuotone.personSimpleBike;
  static const DuotoneIconData swim = PhosphorIconsDuotone.personSimpleSwim;
  static const DuotoneIconData bodyweight = PhosphorIconsDuotone.personArmsSpread;
  static const DuotoneIconData yoga = PhosphorIconsDuotone.flowerLotus;
  static const DuotoneIconData taiChi = PhosphorIconsDuotone.personSimpleTaiChi;
  static const DuotoneIconData intense = PhosphorIconsDuotone.lightning;
  static const DuotoneIconData rowing = PhosphorIconsDuotone.boat;
  static const DuotoneIconData racquet = PhosphorIconsDuotone.racquet;
  static const DuotoneIconData football = PhosphorIconsDuotone.soccerBall;
  static const DuotoneIconData basketball = PhosphorIconsDuotone.basketball;
  static const DuotoneIconData volleyball = PhosphorIconsDuotone.volleyball;

  /// Hoạt động chưa có biểu tượng riêng.
  static const DuotoneIconData otherActivity = PhosphorIconsDuotone.personSimple;
}

/// Vẽ một biểu tượng hai tông: lớp nền đậm [fillOpacity] dưới lớp nét, cùng màu. Cỡ, màu lấy từ [IconTheme] như [Icon].
class DuotoneIcon extends StatelessWidget {
  const DuotoneIcon(this.icon, {super.key, this.size, this.color});

  static const double fillOpacity = 0.2;

  final DuotoneIconData icon;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? IconTheme.of(context).color;
    return Stack(
      alignment: Alignment.center,
      children: [
        // Màu mờ sẵn thay cho `Opacity`: danh sách dài không phải dựng thêm một lớp vẽ cho mỗi biểu tượng.
        Icon(
          icon.primary,
          size: size,
          color: color?.withValues(alpha: color.a * fillOpacity),
        ),
        Icon(icon.secondary, size: size, color: color),
      ],
    );
  }
}

/// Mũi tên ở đuôi dòng, đuôi thẻ: 16 dp, chữ phụ. › khi chạm mở màn hay bảng khác; [Chevron.expand]: lên khi phần bên dưới
/// đang mở, xuống khi đang gập.
class Chevron extends StatelessWidget {
  const Chevron({super.key}) : expanded = null;

  const Chevron.expand({super.key, required bool this.expanded});

  final bool? expanded;

  @override
  Widget build(BuildContext context) => Icon(
    switch (expanded) {
      null => AppIcons.chevronRight,
      true => AppIcons.chevronUp,
      false => AppIcons.chevronDown,
    },
    size: AppSize.chevron,
    color: context.dsColors.textSecondary,
  );
}
