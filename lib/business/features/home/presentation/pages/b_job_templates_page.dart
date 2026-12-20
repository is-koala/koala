import 'package:material_ui/material_ui.dart';
import 'package:koala/business/features/home/models/job_template.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_job_templates_viewmodel.dart';
import 'package:koala/business/features/home/presentation/widgets/b_info_notice.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/extensions/date_extensions.dart';
import 'package:koala/product/extensions/num_extensions.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/confirm_dialog.dart';
import 'package:koala/product/widgets/empty_state.dart';
import 'package:koala/product/widgets/my_appbar.dart';

/// İlan şablonları; oluşturma ilan detayındaki "Şablon olarak kaydet"ten.
class BJobTemplatesPage extends StatefulWidget {
  const BJobTemplatesPage({super.key, required this.viewModel});

  final BJobTemplatesViewModel viewModel;

  @override
  State<BJobTemplatesPage> createState() => _BJobTemplatesPageState();
}

class _BJobTemplatesPageState extends State<BJobTemplatesPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.viewModel.load();
    });
  }

  /// Geri alınamadığı için onay ister.
  Future<void> _delete(
    BuildContext context,
    BJobTemplatesViewModel viewModel,
    JobTemplate template,
  ) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Şablonu Sil',
      message:
          '"${template.templateName}" şablonu silinsin mi? '
          'Bu işlem geri alınamaz.',
      actionLabel: 'Sil',
    );
    if (confirmed != true || !context.mounted) return;

    final error = await viewModel.delete(template);
    if (error != null && context.mounted) AppToast.error(context, error);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: const MyAppbar(title: 'İlan Şablonlarım'),
      body: ListenableBuilder(
        listenable: widget.viewModel,
        builder: (context, _) => _body(context, widget.viewModel),
      ),
    );
  }

  /// Yükleniyor, hata ve gerçekten boş ayrı.
  Widget _body(BuildContext context, BJobTemplatesViewModel viewModel) {
    if (viewModel.isLoading && viewModel.templates.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final message = viewModel.errorMessage;
    if (message != null && viewModel.templates.isEmpty) {
      return _errorState(context, viewModel, message);
    }

    if (viewModel.templates.isEmpty) return _emptyState();

    return RefreshIndicator(
      onRefresh: () => viewModel.load(force: true),
      child: ListView.separated(
        padding: AppPadding.primaryAll,
        itemCount: viewModel.templates.length + 1,
        separatorBuilder: (context, index) =>
            const SizedBox(height: AppSizes.spaceSmall),
        itemBuilder: (context, index) {
          if (index == 0) return _notice();
          return _templateCard(
            context,
            viewModel,
            viewModel.templates[index - 1],
          );
        },
      ),
    );
  }

  Widget _notice() {
    return const BInfoNotice(
      message:
          'Şablon; başlık, kategori, ücret ve gereksinimleri taşıyor. '
          'Adres ve tarih şablona dahil değil, her ilanda yeniden giriliyor.',
    );
  }

  Widget _emptyState() {
    return const EmptyState(
      icon: AppIcons.fileText,
      title: 'Henüz ilan şablonunuz yok',
      description:
          'Yayınladığınız bir ilanın detayında "Şablon olarak kaydet" '
          'diyerek aynı ilanı bir daha sıfırdan yazmaktan kurtulursunuz.',
    );
  }

  Widget _errorState(
    BuildContext context,
    BJobTemplatesViewModel viewModel,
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

  Widget _templateCard(
    BuildContext context,
    BJobTemplatesViewModel viewModel,
    JobTemplate template,
  ) {
    final createdAt = template.createdAt;

    return Material(
      color: context.tileColor,
      borderRadius: AppRadius.innerCircular,
      child: Padding(
        padding: AppPadding.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    template.templateName,
                    style: context.textTheme.titleSmall,
                  ),
                ),
                if (createdAt != null)
                  Text(
                    createdAt.toLocal().asShortDate,
                    style: context.textTheme.labelSmall?.copyWith(
                      color: context.textTertiary,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSizes.spaceTiny),
            Text(
              BJobTemplatesViewModel.summaryOf(template),
              style: context.textTheme.bodySmall?.copyWith(
                color: context.textSecondary,
              ),
            ),
            if (template.salary != null) ...[
              const SizedBox(height: AppSizes.spaceTiny),
              Text(
                '${template.salary!.asPrice} ₺ · '
                '${template.salaryType.displayName}',
                style: context.textTheme.bodyMedium?.copyWith(
                  color: context.accentColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () => _delete(context, viewModel, template),
                  icon: const AppIcon(
                    AppIcons.delete,
                    size: AppSizes.iconSmall,
                  ),
                  label: const Text('Sil'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
