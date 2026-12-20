import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/jobs/models/assignment.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_payment_result_viewmodel.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icon_data.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/my_button.dart';

typedef _PaymentResultPresentation = ({
  String title,
  String message,
  AppIconData icon,
  Color color,
});

/// Iyzico dönüşünün açtığı ekran. Sonuç her zaman atama ucundan yeniden okunur;
/// yönlendirme URL'sindeki durum finansal kanıt değil.
class BPaymentResultPage extends StatefulWidget {
  const BPaymentResultPage({super.key, required this.viewModel});

  final BPaymentResultViewModel viewModel;

  @override
  State<BPaymentResultPage> createState() => _BPaymentResultPageState();
}

class _BPaymentResultPageState extends State<BPaymentResultPage> {
  BPaymentResultViewModel get _viewModel => widget.viewModel;

  _PaymentResultPresentation get _presentation {
    final PaymentStatus? status = _viewModel.assignment?.paymentStatus;
    late final _PaymentResultPresentation base;

    switch (status) {
      case PaymentStatus.heldInEscrow:
      case PaymentStatus.releasedToWorker:
        base = (
          title: 'Ödeme Güvende',
          message:
              'Ücret Koala güvencesinde tutuluyor. Çalışan artık mesaiye '
              'başlayabilir.',
          icon: AppIcons.shield,
          color: AppColors.success,
        );
      case PaymentStatus.failed:
        base = (
          title: 'Ödeme Başarısız',
          message: 'Ödeme tamamlanamadı. İlan detayına dönüp yeniden deneyebilirsin.',
          icon: AppIcons.cancelCircle,
          color: AppColors.danger,
        );
      case PaymentStatus.refunded:
        base = (
          title: 'Ödeme İade Edildi',
          message:
              'Ücret iade edildi. Güncel ayrıntılar için ilan sayfasına '
              'dönebilirsin.',
          icon: AppIcons.info,
          color: AppColors.warning,
        );
      case PaymentStatus.pendingCollection:
        if (_viewModel.isPolling && !_viewModel.automaticPollingFinished) {
          base = (
            title: 'Ödeme Sonucu Kontrol Ediliyor',
            message:
                'Sağlayıcı sonucu işliyor. Otomatik olarak tekrar kontrol '
                'ediyoruz; bu sırada yeni ödeme başlatma.',
            icon: AppIcons.info,
            color: AppColors.warning,
          );
        } else {
          base = _unverifiedPresentation;
        }
      case null:
        base = _unverifiedPresentation;
    }

    final error = _viewModel.error;
    if (error == null) return base;
    return (
      title: base.title,
      message: error,
      icon: base.icon,
      color: base.color,
    );
  }

  static const _PaymentResultPresentation _unverifiedPresentation = (
    title: 'Ödeme Henüz Doğrulanmadı',
    message:
        'Sonuç henüz ulaşmadı. Yeni ödeme başlatmadan önce birkaç dakika '
        'sonra tekrar kontrol et.',
    icon: AppIcons.info,
    color: AppColors.warning,
  );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => _scaffold(),
    );
  }

  Widget _scaffold() {
    return Scaffold(
      appBar: AppBar(title: const Text('Ödeme Sonucu')),
      body: SafeArea(
        child: Padding(
          padding: AppPadding.primaryAll,
          child: _viewModel.isLoading ? _loadingBody() : _resultBody(),
        ),
      ),
    );
  }

  Widget _loadingBody() {
    return Column(
      children: [
        Expanded(
          child: Center(
            child: Semantics(
              container: true,
              liveRegion: true,
              label: 'Ödeme sonucu kontrol ediliyor.',
              excludeSemantics: true,
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: AppSizes.spaceSmall),
                  Text('Ödeme sonucu kontrol ediliyor.'),
                ],
              ),
            ),
          ),
        ),
        _homeButton(),
      ],
    );
  }

  Widget _resultBody() {
    final presentation = _presentation;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Semantics(
              key: const ValueKey('payment-result-status'),
              container: true,
              liveRegion: true,
              label: '${presentation.title}. ${presentation.message}',
              excludeSemantics: true,
              child: Column(
                children: [
                  AppIcon(
                    presentation.icon,
                    size: AppSizes.iconHuge,
                    color: presentation.color,
                  ),
                  const SizedBox(height: AppSizes.spaceMedium),
                  Text(
                    presentation.title,
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSizes.spaceSmall),
                  Text(presentation.message, textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSizes.spaceMedium),
        MyButton(
          onPressed: _viewModel.isRefreshing ? null : _viewModel.retry,
          title: 'TEKRAR KONTROL ET',
        ),
        if (_viewModel.assignment != null) ...[
          const SizedBox(height: AppSizes.spaceMedium),
          MyButton(
            isReversed: true,
            onPressed: () => context.go(
              '/business/job-detail',
              extra: _viewModel.assignment!.job.id,
            ),
            title: 'İLANA DÖN',
          ),
        ],
        const SizedBox(height: AppSizes.spaceMedium),
        _homeButton(),
      ],
    );
  }

  Widget _homeButton() {
    return MyButton(
      isReversed: true,
      onPressed: () => context.go('/business/home'),
      title: 'ANA SAYFA',
    );
  }
}
