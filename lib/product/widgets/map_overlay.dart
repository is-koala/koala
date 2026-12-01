import 'package:material_ui/material_ui.dart';
import 'package:koala/product/constants/app_icon_data.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_shadows.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/widgets/app_icon.dart';

/// Haritanın üstünde yüzen yuvarlak düğme (geri, konumum...).
///
/// Zemin ve ikon temadan gelir, gölge [AppShadows.floating]: harita iki
/// temada farklı renkte çiziliyor, düğme ikisinde de seçilmeli.
class MapOverlayButton extends StatelessWidget {
  const MapOverlayButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.isLoading = false,
  });

  final AppIconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  /// Düğmenin yerinde ilerleme göstergesi çizilir.
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: AppShadows.floating,
      ),
      child: Material(
        color: context.tileColor,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: Tooltip(
            message: tooltip,
            child: SizedBox.square(
              dimension: AppSizes.iconTile,
              child: Center(
                child: isLoading
                    ? SizedBox.square(
                        dimension: AppSizes.iconMedium,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: context.accentColor,
                        ),
                      )
                    : AppIcon(icon, color: context.textPrimary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Haritanın üstünde yüzen başlık hapı; [MapOverlayButton] ile aynı zemin ve
/// gölge.
class MapOverlayLabel extends StatelessWidget {
  const MapOverlayLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.tileColor,
        borderRadius: AppRadius.stadiumCircular,
        boxShadow: AppShadows.floating,
      ),
      child: Padding(
        padding: AppPadding.chip,
        child: Text(
          text,
          style: context.textTheme.titleSmall?.copyWith(
            color: context.textPrimary,
          ),
        ),
      ),
    );
  }
}
