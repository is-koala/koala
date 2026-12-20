import 'package:material_ui/material_ui.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/extensions/date_extensions.dart';
import 'package:koala/product/models/report.dart';
import 'package:koala/product/features/account/presentation/viewmodels/reports_viewmodel.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/empty_state.dart';

/// Kullanıcının şikayetleri; `Scaffold` ve başlık çağırana ait. Moderasyonun
/// notu satırda görünüyor.
class ReportView extends StatefulWidget {
  const ReportView({
    super.key,
    required this.viewModel,
    this.bottomPadding = AppSizes.space,
  });

  final ReportsViewModel viewModel;

  /// İşveren tarafında navbar'ın altında kalmasın diye büyütülüyor.
  final double bottomPadding;

  @override
  State<ReportView> createState() => _ReportViewState();
}

class _ReportViewState extends State<ReportView> {
  final ScrollController _controller = ScrollController();

  /// Dibe değmeden sonraki sayfa yüklenmeye başlasın.
  static const double _loadMoreThreshold = 240;

  ReportsViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    _viewModel.load();
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_controller.hasClients) return;

    final remaining =
        _controller.position.maxScrollExtent - _controller.position.pixels;

    if (remaining <= _loadMoreThreshold) _loadMore();
  }

  Future<void> _loadMore() async {
    final error = await _viewModel.loadMore();
    if (error != null && mounted) AppToast.error(context, error);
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
    if (_viewModel.isLoading && _viewModel.reports.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_viewModel.reports.isEmpty && _viewModel.errorMessage != null) {
      return EmptyState(
        icon: AppIcons.alert,
        title: 'Şikayetler açılamadı',
        description: _viewModel.errorMessage!,
        action: TextButton(
          onPressed: () => _viewModel.load(),
          child: const Text('Tekrar Dene'),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _viewModel.load(silent: true),
      child: _viewModel.reports.isEmpty
          ? const EmptyState(
              icon: AppIcons.shield,
              title: 'Şikayetin yok',
              description:
                  'Bir kullanıcıyı, ilanı ya da mesajı şikayet edersen '
                  'burada görünecek.',
            )
          : ListView.builder(
              controller: _controller,
              padding: EdgeInsets.only(
                top: AppSizes.spaceSmall,
                bottom: widget.bottomPadding,
              ),
              itemCount:
                  _viewModel.reports.length + (_viewModel.hasMore ? 1 : 0),
              itemBuilder: (context, index) {
                if (index >= _viewModel.reports.length) {
                  return const Padding(
                    padding: AppPadding.primaryAll,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                return _tile(_viewModel.reports[index]);
              },
            ),
    );
  }

  Widget _tile(Report report) {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: context.dividerColor, width: 1),
        ),
      ),
      child: Padding(
        padding: AppPadding.tileTall,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: AppSizes.iconTile,
              height: AppSizes.iconTile,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: context.accentColor.withValues(
                  alpha: AppColors.surfaceTintAlpha,
                ),
                borderRadius: AppRadius.innerCircular,
              ),
              child: AppIcon(
                AppIcons.flag,
                size: AppSizes.icon,
                color: context.accentColor,
              ),
            ),
            const SizedBox(width: AppSizes.space),
            Expanded(child: _tileContent(report)),
          ],
        ),
      ),
    );
  }

  Widget _tileContent(Report report) {
    final description = report.description;
    final reviewNote = report.reviewNote;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                report.reason.displayName,
                style: context.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: AppSizes.spaceSmall),
            _statusBadge(report.status),
          ],
        ),
        const SizedBox(height: AppSizes.spaceTiny),
        Text(
          _subtitle(report),
          style: context.textTheme.labelMedium?.copyWith(
            color: context.textTertiary,
          ),
        ),
        if (description != null && description.trim().isNotEmpty) ...[
          const SizedBox(height: AppSizes.spaceTiny),
          Text(
            description,
            style: context.textTheme.bodySmall?.copyWith(
              color: context.textSecondary,
            ),
          ),
        ],
        if (reviewNote != null && reviewNote.trim().isNotEmpty) ...[
          const SizedBox(height: AppSizes.spaceSmall),
          Text(
            reviewNote,
            style: context.textTheme.bodySmall?.copyWith(
              color: context.textSecondary,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ],
    );
  }

  /// Sunucu hedefi döndürmediği için ilan başlığı değil "İlan şikayeti".
  String _subtitle(Report report) {
    final createdAt = report.createdAt;
    if (createdAt == null) return report.targetLabel;

    return '${report.targetLabel} · ${createdAt.asRelative}';
  }

  Widget _statusBadge(ReportStatus status) {
    final color = _statusColor(status);

    return Container(
      padding: AppPadding.badge,
      decoration: BoxDecoration(
        color: color.withValues(alpha: AppColors.surfaceTintAlpha),
        borderRadius: AppRadius.smallCircular,
      ),
      child: Text(
        status.displayName,
        style: context.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// `ReportStatus` sunucunun sözleşmesi, renk uygulamanın kararı.
  Color _statusColor(ReportStatus status) {
    return switch (status) {
      ReportStatus.open => AppColors.info,
      ReportStatus.underReview => AppColors.warning,
      ReportStatus.actioned => AppColors.success,
      ReportStatus.dismissed || ReportStatus.unknown => context.textTertiary,
    };
  }
}
