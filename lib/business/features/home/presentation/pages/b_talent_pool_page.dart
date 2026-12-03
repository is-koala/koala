import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/business/features/home/models/talent_pool_entry.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_talent_pool_viewmodel.dart';
import 'package:koala/business/features/home/services/talent_pool_service.dart';
import 'package:koala/employee/features/profile/presentation/widgets/profile_avatar.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/extensions/date_extensions.dart';
import 'package:koala/product/router/business_routes.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/empty_state.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/reason_dialog.dart';

class BTalentPoolPage extends StatefulWidget {
  const BTalentPoolPage({super.key, required this.viewModel});

  final BTalentPoolViewModel viewModel;

  @override
  State<BTalentPoolPage> createState() => _BTalentPoolPageState();
}

class _BTalentPoolPageState extends State<BTalentPoolPage> {
  static const double _avatarSize = 48;

  final ScrollController _scrollController = ScrollController();

  static const double _loadMoreThreshold = 240;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.viewModel.load();
    });
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final remaining =
        _scrollController.position.maxScrollExtent -
        _scrollController.position.pixels;
    if (remaining <= _loadMoreThreshold) widget.viewModel.loadMore();
  }

  Future<void> _editNote(
    BuildContext context,
    BTalentPoolViewModel viewModel,
    TalentPoolEntry entry,
  ) async {
    final note = await ReasonDialog.show(
      context,
      title: 'Notu güncelle',
      description: '${entry.worker.fullName} için havuz notu.',
      fieldLabel: 'Not',
      confirmLabel: 'Kaydet',
      isDestructive: false,
      initialText: entry.note,
      maxLength: TalentPoolService.maxNoteLength,
    );
    if (note == null || !context.mounted) return;

    final error = await viewModel.updateNote(entry, note);
    if (error != null && context.mounted) AppToast.error(context, error);
  }

  Future<void> _remove(
    BuildContext context,
    BTalentPoolViewModel viewModel,
    TalentPoolEntry entry,
  ) async {
    final error = await viewModel.remove(entry);
    if (error != null && context.mounted) AppToast.error(context, error);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: const MyAppbar(title: 'Yetenek Havuzum'),
      body: ListenableBuilder(
        listenable: widget.viewModel,
        builder: (context, _) => _body(context, widget.viewModel),
      ),
    );
  }

  /// Yükleniyor, hata ve gerçekten boş ayrı.
  Widget _body(BuildContext context, BTalentPoolViewModel viewModel) {
    if (viewModel.isLoading && viewModel.entries.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final message = viewModel.errorMessage;
    if (message != null && viewModel.entries.isEmpty) {
      return _errorState(context, viewModel, message);
    }

    if (viewModel.entries.isEmpty) return _emptyState();

    return RefreshIndicator(
      onRefresh: () => viewModel.load(force: true),
      child: ListView.separated(
        controller: _scrollController,
        padding: AppPadding.primaryAll,
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: viewModel.entries.length + (viewModel.isLoadingMore ? 1 : 0),
        separatorBuilder: (context, index) =>
            const SizedBox(height: AppSizes.spaceSmall),
        itemBuilder: (context, index) {
          if (index >= viewModel.entries.length) {
            return const Padding(
              padding: AppPadding.primaryVertical,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return _entryCard(context, viewModel, viewModel.entries[index]);
        },
      ),
    );
  }

  Widget _emptyState() {
    return const EmptyState(
      icon: AppIcons.bookmark,
      title: 'Yetenek havuzunuz boş',
      description:
          'Beğendiğiniz bir adayı profilinden veya başvuru kartından '
          'havuza ekleyin; bir sonraki ilanda yeniden çağırabilirsiniz.',
    );
  }

  Widget _errorState(
    BuildContext context,
    BTalentPoolViewModel viewModel,
    String message,
  ) {
    return Center(
      child: Padding(
        padding: AppPadding.primaryAll,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              AppIcons.alert,
              size: AppSizes.iconLarge,
              color: context.textTertiary,
            ),
            const SizedBox(height: AppSizes.spaceMedium),
            Text(
              message,
              textAlign: TextAlign.center,
              style: context.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSizes.spaceMedium),
            OutlinedButton(
              onPressed: () => viewModel.load(force: true),
              child: const Text('Tekrar Dene'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _entryCard(
    BuildContext context,
    BTalentPoolViewModel viewModel,
    TalentPoolEntry entry,
  ) {
    final createdAt = entry.createdAt;
    final note = entry.note;

    return Material(
      color: context.tileColor,
      borderRadius: AppRadius.innerCircular,
      child: InkWell(
        borderRadius: AppRadius.innerCircular,
        onTap: () =>
            context.push(BusinessRoutes.userProfile, extra: entry.worker.id),
        child: Padding(
          padding: AppPadding.card,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProfileAvatar(
                imageUrl: entry.worker.profilePictureUrl,
                size: _avatarSize,
              ),
              const SizedBox(width: AppSizes.space),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.worker.fullName,
                      style: context.textTheme.titleSmall,
                    ),
                    if (createdAt != null) ...[
                      const SizedBox(height: AppSizes.spaceTiny),
                      Text(
                        createdAt.toLocal().asShortDate,
                        style: context.textTheme.labelSmall?.copyWith(
                          color: context.textTertiary,
                        ),
                      ),
                    ],
                    if (note != null && note.isNotEmpty) ...[
                      const SizedBox(height: AppSizes.spaceTiny),
                      Text(
                        note,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: context.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Notu düzenle',
                onPressed: () => _editNote(context, viewModel, entry),
                icon: AppIcon(
                  AppIcons.edit,
                  size: AppSizes.iconSmall,
                  color: context.textSecondary,
                ),
              ),
              IconButton(
                tooltip: 'Havuzdan çıkar',
                onPressed: () => _remove(context, viewModel, entry),
                icon: AppIcon(
                  AppIcons.delete,
                  size: AppSizes.iconSmall,
                  color: context.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
