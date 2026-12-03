import 'package:material_ui/material_ui.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icon_data.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/my_list_tile.dart';

/// Sarı çerçeveli uyarı kartı: kullanıcının bilmesi ya da yapması gereken bir
/// şey var. Dolgu yok, çerçeve ve ikon [AppColors.warning]: sarının içinde
/// gri kart zemini iki temada da bulanık durur; altta ne varsa o görünür.
///
/// [children] verilirse (genelde [MyListTile]) mesajın altında aynı kartta,
/// çizgiyle ayrılmış satırlar olarak çizilir; eksikleri tek tek açtırmak için.
/// [action] mesajın altında sağa yaslı bir düğme.
class WarningNotice extends StatelessWidget {
  const WarningNotice({
    super.key,
    required this.message,
    this.icon = AppIcons.alert,
    this.action,
    this.children = const [],
  });

  final String message;
  final AppIconData icon;
  final Widget? action;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (children.isNotEmpty) {
      return MyListGroup(
        borderColor: AppColors.warning,
        backgroundColor: Colors.transparent,
        header: Padding(
          padding: AppPadding.tileTall,
          // Satırların ikon ve başlık hizasına oturur.
          child: _message(
            context,
            iconSize: AppSizes.icon,
            gap: AppSizes.spaceMedium,
          ),
        ),
        children: children,
      );
    }

    return Container(
      width: double.infinity,
      padding: AppPadding.card,
      decoration: BoxDecoration(
        borderRadius: AppRadius.innerCircular,
        border: Border.all(color: AppColors.warning),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _message(
            context,
            iconSize: AppSizes.iconMedium,
            gap: AppSizes.spaceSmall,
          ),
          if (action != null) ...[
            const SizedBox(height: AppSizes.space),
            Align(alignment: Alignment.centerRight, child: action),
          ],
        ],
      ),
    );
  }

  Widget _message(
    BuildContext context, {
    required double iconSize,
    required double gap,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppIcon(icon, size: iconSize, color: AppColors.warning),
        SizedBox(width: gap),
        Expanded(
          child: Text(
            message,
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
