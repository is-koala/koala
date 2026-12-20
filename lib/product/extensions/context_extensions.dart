import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_radius.dart';

extension ScaffoldExtension on BuildContext {
  void openDrawer() => Scaffold.of(this).openDrawer();
  void closeDrawer() => Scaffold.of(this).closeDrawer();
}

extension ContextExtension on BuildContext {
  Container get randomContainer => Container(
    height: 100,
    width: double.infinity,
    margin: EdgeInsets.symmetric(vertical: 8.0),
    color: Colors.primaries[Random().nextInt(Colors.primaries.length)],
  );

  Color get randomColor =>
      Colors.primaries[Random().nextInt(Colors.primaries.length)];
}

extension SizeExtension on BuildContext {
  Size get size => MediaQuery.sizeOf(this);

  EdgeInsets get padding => MediaQuery.paddingOf(this);

  double get height =>
      size.height - padding.bottom - padding.top - 56 /* appbar height*/;

  double get width => size.width;

  double dynamicHeight(double value) => height * value;

  double dynamicWidth(double value) => width * value;
}

extension ThemeExtension on BuildContext {
  ThemeData get theme => Theme.of(this);

  ColorScheme get colorScheme => Theme.of(this).colorScheme;

  TextTheme get textTheme => Theme.of(this).textTheme;

  TextTheme get primaryTextTheme => Theme.of(this).primaryTextTheme;
}

/// Temaya göre değişen renkler; sabit marka ve durum renkleri [AppColors]'ta.
///
/// ```dart
/// // ❌ iki temadan birinde kırılır
/// color: Colors.grey[600]
/// // ✅
/// color: context.textSecondary
/// ```
///
/// Bu renkler sabit olmadığı için kullanan widget `const` olamaz.
extension AppColorExtension on BuildContext {
  Color get backgroundColor => theme.scaffoldBackgroundColor;

  Color get tileColor => colorScheme.surfaceContainer;

  /// Bir tık yükseltilmiş yüzey: buton, ikon dairesi, navbar.
  Color get elevatedColor => colorScheme.surfaceContainerHigh;

  Color get textPrimary => colorScheme.onSurface;

  Color get textSecondary => colorScheme.onSurfaceVariant;

  /// En soluk metin ve ikonlar (satır sonundaki chevron).
  Color get textTertiary => colorScheme.outline;

  Color get dividerColor => theme.dividerColor;

  Color get accentColor => colorScheme.primary;

  /// Renk seçmek için genelde gerekmez; yalnız temaya göre **yön değiştiren**
  /// durumlar için.
  bool get isDarkTheme => theme.brightness == Brightness.dark;

  Color get pendingSurface =>
      isDarkTheme ? AppColors.surfacePendingDark : AppColors.surfacePending;

  Color get payoutSurface =>
      isDarkTheme ? AppColors.surfacePayoutDark : AppColors.surfacePayout;

  Color get awaitingSurface =>
      isDarkTheme ? AppColors.surfaceAwaitingDark : AppColors.surfaceAwaiting;

  Color get progressSurface =>
      isDarkTheme ? AppColors.surfaceProgressDark : AppColors.surfaceProgress;

  /// [accentColor] zemini üzerindeki içerik. Değer [AppColors.onAccent] ile
  /// aynı; fark, temaya bağlı okunması. Yeşilin *yerine* duran ters butonun
  /// zemini [backgroundColor].
  Color get onAccentColor => colorScheme.onPrimary;
}

extension ButtonStyleExtension on BuildContext {
  /// Vurgu renginde çerçeveli ikincil eylem düğmesi ("İşverenle mesajlaş", "Yol
  /// tarifi al").
  ButtonStyle get accentOutlinedButtonStyle => OutlinedButton.styleFrom(
    foregroundColor: accentColor,
    side: BorderSide(color: accentColor),
    shape: const RoundedRectangleBorder(borderRadius: AppRadius.smallCircular),
  );
}

extension PaddingExtension on BuildContext {
  static const double _mainPadding = 0.054;
  static const double _mainPaddingLow = 0.048;
  static const double _mainPaddingLowest = 0.025;

  EdgeInsets get mainHorizontalPadding =>
      EdgeInsets.symmetric(horizontal: width * _mainPadding);

  EdgeInsets get mainHorizontalPaddingRight =>
      EdgeInsets.only(right: width * _mainPadding);
  EdgeInsets get mainHorizontalPaddingRightLow =>
      EdgeInsets.only(right: width * _mainPaddingLow);
  EdgeInsets get mainHorizontalPaddingRightLowest =>
      EdgeInsets.only(right: width * _mainPaddingLowest);

  EdgeInsets get mainHorizontalPaddingLeft =>
      EdgeInsets.only(left: width * _mainPadding);

  EdgeInsets get mainHorizontalPaddingLeftLowest =>
      EdgeInsets.only(left: width * _mainPaddingLowest);

  EdgeInsets get mainHorizontalPaddingLow =>
      EdgeInsets.symmetric(horizontal: width * _mainPaddingLow);

  EdgeInsets get mainHorizontalPaddingLowest =>
      EdgeInsets.symmetric(horizontal: width * _mainPaddingLowest);
}

extension RouteTransitionExtension on BuildContext {
  /// [action]'ı sayfanın giriş animasyonu bitince çalıştırır; animasyon yoksa
  /// ya da bitmişse hemen. Açılışta atılan istek ve onun `notifyListeners`'ı
  /// geçişin ortasına düşünce sayfa (ve dinleyen arka sekmeler) animasyon
  /// karelerinde yeniden kuruluyor, geçiş takılıyor.
  void afterRouteTransition(VoidCallback action) {
    final animation = ModalRoute.of(this)?.animation;
    if (animation == null || animation.isCompleted) {
      action();
      return;
    }
    void listener(AnimationStatus status) {
      if (status != AnimationStatus.completed) return;
      animation.removeStatusListener(listener);
      if (mounted) action();
    }

    animation.addStatusListener(listener);
  }
}
