import 'package:material_ui/material_ui.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/extensions/date_extensions.dart';
import 'package:koala/product/models/user_block.dart';
import 'package:koala/product/features/account/presentation/viewmodels/blocked_users_viewmodel.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/confirm_dialog.dart';
import 'package:koala/product/widgets/empty_state.dart';

/// Engellenenler listesinin gövdesi; `Scaffold` ve başlık çağırana ait
/// ([SessionView] gibi). Liste sayfalı değil.
class BlockedUsersView extends StatefulWidget {
  const BlockedUsersView({
    super.key,
    required this.viewModel,
    this.bottomPadding = AppSizes.space,
  });

  final BlockedUsersViewModel viewModel;

  /// İşveren tarafında navbar'ın altında kalmasın diye büyütülüyor.
  final double bottomPadding;

  @override
  State<BlockedUsersView> createState() => _BlockedUsersViewState();
}

class _BlockedUsersViewState extends State<BlockedUsersView> {
  BlockedUsersViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel.load();
  }

  Future<void> _unblock(UserBlock block) async {
    final name = block.blocked.displayName;

    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Engeli kaldır',
      message:
          '$name ile yeniden mesajlaşabileceksiniz. İstersen aynı kişiyi '
          'sonra tekrar engelleyebilirsin.',
      actionLabel: 'Kaldır',
      isDestructive: false,
    );
    if (confirmed != true || !mounted) return;

    final result = await _viewModel.unblock(block);
    if (result == null || !mounted) return;
    switch (result) {
      case Ok():
        AppToast.success(context, 'Engel kaldırıldı');
      case Failure(:final error):
        AppToast.error(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => _body(),
    );
  }

  Widget _body() {
    // Yükleniyor, açılamadı ve gerçekten boş ayrı çiziliyor.
    if (_viewModel.isLoading && _viewModel.blocks.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_viewModel.blocks.isEmpty && _viewModel.errorMessage != null) {
      return EmptyState(
        icon: AppIcons.alert,
        title: 'Engellediklerin açılamadı',
        description: _viewModel.errorMessage!,
        action: TextButton(
          onPressed: () => _viewModel.load(),
          child: const Text('Tekrar Dene'),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _viewModel.load(silent: true),
      child: _viewModel.blocks.isEmpty
          ? const EmptyState(
              icon: AppIcons.userBlock,
              title: 'Engellediğin kimse yok',
              description:
                  'Bir kullanıcıyı engellersen burada görünür ve engeli '
                  'buradan kaldırabilirsin.',
            )
          : ListView.builder(
              padding: EdgeInsets.only(
                top: AppSizes.spaceSmall,
                bottom: widget.bottomPadding,
              ),
              itemCount: _viewModel.blocks.length,
              itemBuilder: (context, index) => _tile(_viewModel.blocks[index]),
            ),
    );
  }

  Widget _tile(UserBlock block) {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: context.dividerColor, width: 1),
        ),
      ),
      child: Padding(
        padding: AppPadding.tileTall,
        child: Row(
          children: [
            Container(
              width: AppSizes.iconTile,
              height: AppSizes.iconTile,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.danger.withValues(
                  alpha: AppColors.surfaceTintAlpha,
                ),
                borderRadius: AppRadius.innerCircular,
              ),
              child: const AppIcon(
                AppIcons.userBlock,
                size: AppSizes.icon,
                color: AppColors.danger,
              ),
            ),
            const SizedBox(width: AppSizes.space),
            Expanded(child: _tileContent(block)),
            TextButton(
              onPressed: _viewModel.isWorking ? null : () => _unblock(block),
              child: const Text('Engeli Kaldır'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tileContent(UserBlock block) {
    final createdAt = block.createdAt;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          block.blocked.displayName,
          overflow: TextOverflow.ellipsis,
          style: context.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        if (createdAt != null) ...[
          const SizedBox(height: AppSizes.spaceTiny),
          Text(
            '${createdAt.asShortDate} tarihinde engellendi',
            style: context.textTheme.labelMedium?.copyWith(
              color: context.textTertiary,
            ),
          ),
        ],
      ],
    );
  }
}
