import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:koala/business/features/transport/presentation/viewmodels/b_shuttle_qr_viewmodel.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/features/transport/models/boarding_failure.dart';
import 'package:koala/product/features/transport/presentation/viewmodels/boarding_qr_viewmodel.dart';
import 'package:koala/product/features/transport/presentation/widgets/boarding_qr_view.dart';
import 'package:koala/product/features/transport/services/boarding_qr_image.dart';
import 'package:share_plus/share_plus.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/confirm_dialog.dart';
import 'package:koala/product/widgets/filter_pill.dart';
import 'package:koala/product/widgets/my_appbar.dart';

/// Servisin biniş QR'ı (#217). Dönen QR kendiliğinden yenilenir; basılı QR
/// süresizdir ve binişe `STATIC_QR` bayrağı koyar. "QR'ı yenile" anahtarı
/// değiştirir ve basılı dahil bütün QR'ları geçersiz kılar; onay ister.
class BShuttleQrPage extends StatefulWidget {
  const BShuttleQrPage({super.key, required this.viewModel, this.share});

  final BShuttleQrViewModel viewModel;

  /// Testler sistem paylaşım menüsü yerine verir.
  final Future<void> Function(ShareParams params)? share;

  static const String shareFileName = 'servis-qr.png';

  static const String rotatingNote =
      'Çalışanlar servise binerken bu QR\'ı kendi uygulamalarıyla okutur. QR '
      'birkaç dakikada bir kendiliğinden yenilenir; ekranı açık tutun.';

  static const String staticNote =
      'Bu QR süresizdir; kâğıda basıp serviste asabilirsiniz. Bu QR\'la '
      'yapılan binişler "Basılı QR" olarak işaretlenir. Kaybolursa ya da '
      'paylaşılırsa aşağıdan yenileyin.';

  static const String rotateMessage =
      'Basılı QR dahil bu servisin önceki bütün QR\'ları ve çalışanların bu '
      'servisteki kişisel QR\'ları hemen geçersiz olur. Basılı QR\'ı yeniden '
      'yazdırmanız gerekir.';

  @override
  State<BShuttleQrPage> createState() => _BShuttleQrPageState();
}

class _BShuttleQrPageState extends State<BShuttleQrPage>
    with WidgetsBindingObserver {
  BShuttleQrViewModel get _viewModel => widget.viewModel;

  BoardingQrViewModel get controller => _viewModel.qr;

  bool get isStatic => _viewModel.isStatic;

  bool get rotating => _viewModel.rotating;

  String get title => _viewModel.title;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(controller.refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(controller.refresh());
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        controller.pause();
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  Future<void> selectMode({required bool isStatic}) =>
      _viewModel.selectMode(isStatic: isStatic);

  Future<void> rotate() async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'QR yenilensin mi?',
      message: BShuttleQrPage.rotateMessage,
      actionLabel: 'Yenile',
    );
    if (confirmed != true || !mounted) return;

    final result = await _viewModel.rotate();
    if (!mounted) return;
    switch (result) {
      case Ok():
        AppToast.success(context, 'QR yenilendi; eski QR\'lar geçersiz.');
      case Failure(:final error):
        AppToast.error(context, errorMessage(error));
    }
  }

  /// Basılı QR kâğıda basılmak için PNG olarak paylaşılır; dönen QR
  /// dakikalar içinde geçersizleştiği için paylaşılmaz.
  Future<void> shareStaticQr(BuildContext buttonContext) async {
    final qr = controller.qr;
    if (qr == null || !isStatic) return;
    // iPad'de paylaşım menüsü bir noktaya bağlanmalı.
    final box = buttonContext.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    try {
      final bytes = await BoardingQrImage.png(qr.uri);
      final share = widget.share ?? SharePlus.instance.share;
      await share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'image/png')],
          fileNameOverrides: const [BShuttleQrPage.shareFileName],
          subject: title,
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (mounted) AppToast.error(context, 'QR paylaşılamadı.');
    }
  }

  String errorMessage(ApiException error) {
    if (error.type == ApiErrorType.notFound) {
      return 'Servis bulunamadı ya da bu servisi yönetme yetkiniz yok.';
    }
    return BoardingFailure.classify(error)
        .message(BoardingActor.employer, serverMessage: error.message);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MyAppbar(title: title),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) => ListView(
          padding: AppPadding.primaryAll,
          children: [
            _modeSelector(context),
            const SizedBox(height: AppSizes.space),
            Text(
              isStatic
                  ? BShuttleQrPage.staticNote
                  : BShuttleQrPage.rotatingNote,
              key: const ValueKey('b-shuttle-qr-note'),
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.textSecondary,
              ),
            ),
            const SizedBox(height: AppSizes.spaceLarge),
            _qrArea(context),
            const SizedBox(height: AppSizes.spaceLarge),
            SizedBox(
              height: AppSizes.actionButtonHeight,
              child: OutlinedButton.icon(
                key: const ValueKey('b-shuttle-qr-rotate'),
                onPressed: rotating ? null : () => unawaited(rotate()),
                icon: AppIcon(
                  AppIcons.refresh,
                  size: AppSizes.iconSmall,
                  color: AppColors.danger,
                ),
                label: const Text('QR\'ı yenile (eskisini iptal et)'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  side: const BorderSide(color: AppColors.danger),
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppRadius.smallCircular,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSizes.navBarClearance),
          ],
        ),
      ),
    );
  }

  Widget _modeSelector(BuildContext context) {
    return Row(
      key: const ValueKey('b-shuttle-qr-mode'),
      children: [
        FilterPill(
          key: const ValueKey('b-shuttle-qr-mode-rotating'),
          label: 'Dönen QR',
          isSelected: !isStatic,
          onTap: () => unawaited(selectMode(isStatic: false)),
        ),
        const SizedBox(width: AppSizes.spaceSmall),
        FilterPill(
          key: const ValueKey('b-shuttle-qr-mode-static'),
          label: 'Basılı QR',
          isSelected: isStatic,
          onTap: () => unawaited(selectMode(isStatic: true)),
        ),
      ],
    );
  }

  Widget _qrArea(BuildContext context) {
    final qr = controller.qr;
    final error = controller.error;
    if (qr == null) {
      if (error != null) {
        return Column(
          key: const ValueKey('b-shuttle-qr-error'),
          children: [
            Text(
              errorMessage(error),
              textAlign: TextAlign.center,
              style: context.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSizes.space),
            OutlinedButton(
              onPressed: () => unawaited(controller.refresh()),
              style: context.accentOutlinedButtonStyle,
              child: const Text('Tekrar Dene'),
            ),
          ],
        );
      }
      return const Center(
        child: CircularProgressIndicator(key: ValueKey('b-shuttle-qr-loading')),
      );
    }
    return Column(
      children: [
        BoardingQrView(qr: qr, expired: controller.isExpired),
        if (isStatic) ...[
          const SizedBox(height: AppSizes.space),
          Builder(
            builder: (buttonContext) => SizedBox(
              width: double.infinity,
              height: AppSizes.actionButtonHeight,
              child: OutlinedButton.icon(
                key: const ValueKey('b-shuttle-qr-share'),
                onPressed: () => unawaited(shareStaticQr(buttonContext)),
                icon: AppIcon(
                  AppIcons.share,
                  size: AppSizes.iconSmall,
                  color: context.accentColor,
                ),
                label: const Text('Yazdırmak için paylaş'),
                style: context.accentOutlinedButtonStyle,
              ),
            ),
          ),
        ],
        if (error != null) ...[
          const SizedBox(height: AppSizes.space),
          Text(
            'QR yenilenemedi; yeniden deneniyor.',
            key: const ValueKey('b-shuttle-qr-refresh-failed'),
            style: context.textTheme.bodySmall?.copyWith(
              color: AppColors.warning,
            ),
          ),
        ],
      ],
    );
  }
}
