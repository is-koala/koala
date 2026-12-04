import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:koala/product/constants/app_icon_data.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/features/dispute/models/dispute_case.dart';
import 'package:koala/product/features/dispute/models/dispute_evidence.dart';
import 'package:koala/product/features/dispute/models/evidence_file.dart';
import 'package:koala/product/features/dispute/presentation/viewmodels/dispute_viewmodel.dart';
import 'package:koala/product/features/dispute/presentation/widgets/dispute_card.dart';
import 'package:koala/product/features/dispute/services/evidence_picker.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/empty_state.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/option_sheet.dart';
import 'package:url_launcher/url_launcher.dart';

/// Atamanın uyuşmazlıkları ve kanıtları (#215), en yeni önde. Açık uyuşmazlığa
/// dosya eklenir; sonuçlanmışın dosyaları da indirilebilir.
class DisputePage extends StatefulWidget {
  const DisputePage({
    super.key,
    required this.viewModel,
    this.picker,
    this.openExternalUrl,
  });

  final DisputeViewModel viewModel;

  /// Kamera, galeri ve dosya seçicisi; testte sahtesi veriliyor.
  final EvidencePicker? picker;

  /// Testler hangi adresin açıldığını ölçüyor; verilmezse `url_launcher`.
  final Future<bool> Function(Uri url)? openExternalUrl;

  @override
  State<DisputePage> createState() => _DisputePageState();
}

class _DisputePageState extends State<DisputePage> {
  late final EvidencePicker _picker = widget.picker ?? const EvidencePicker();

  DisputeViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    unawaited(_viewModel.start());
  }

  /// Eldeki liste varken başarısızlık toast'la söylenir; boş ekran kendi hata
  /// durumunu çizer.
  Future<void> _onRefresh() async {
    await _viewModel.refresh();
    if (!mounted) return;
    final message = _viewModel.errorMessage;
    if (message != null && _viewModel.cases.isNotEmpty) {
      AppToast.error(context, message);
    }
  }

  /// Kaynak seç → dosyayı al → doğrula ve yükle. Vazgeçilirse sessiz döner; red
  /// ne yapılacağını söyleyen toast olur.
  Future<void> _attach(DisputeCase entry) async {
    final source = await OptionSheet.show<EvidenceSource>(
      context,
      title: 'Kanıt ekle',
      options: EvidenceSource.values,
      labelOf: _sourceLabel,
      iconOf: _sourceIcon,
    );
    if (source == null || !mounted) return;

    final EvidenceCandidate? candidate;
    try {
      candidate = await _picker.pick(source);
    } on PlatformException catch (error) {
      if (!mounted) return;
      AppToast.error(context, _pickFailureMessage(source, error));
      return;
    }
    if (candidate == null || !mounted) return;

    final result = await _viewModel.attach(entry.dispute.id, candidate);
    if (!mounted) return;
    if (result.isAttached) {
      AppToast.success(context, 'Kanıt eklendi.');
      return;
    }
    final message = result.message;
    if (message != null) AppToast.error(context, message);
  }

  /// İmzalı adres üç dakika geçerli; hemen tarayıcıya veriliyor.
  Future<void> _download(DisputeEvidence evidence) async {
    final result = await _viewModel.download(evidence);
    if (!mounted) return;

    final url = result.url;
    if (url != null) {
      final open =
          widget.openExternalUrl ??
          (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
      final opened = await open(url);
      if (!mounted || opened) return;
      AppToast.error(context, 'Dosya açılamadı.');
      return;
    }

    if (result.isStreamed) {
      AppToast.error(
        context,
        'Bu dosya uygulamadan indirilemiyor. Koala web sitesinden '
        'indirebilirsiniz.',
      );
      return;
    }

    final failure = result.failure;
    if (failure != null) AppToast.error(context, failure.message);
  }

  static String _sourceLabel(EvidenceSource source) => switch (source) {
    EvidenceSource.camera => 'Kamerayla Çek',
    EvidenceSource.gallery => 'Galeriden Seç',
    EvidenceSource.document => 'PDF Belgesi Seç',
  };

  static AppIconData? _sourceIcon(EvidenceSource source) => switch (source) {
    EvidenceSource.camera => AppIcons.camera,
    EvidenceSource.gallery => AppIcons.gallery,
    EvidenceSource.document => AppIcons.fileText,
  };

  /// İzin reddi kullanıcının düzeltebileceği bir şey; ayrı mesaj.
  static String _pickFailureMessage(
    EvidenceSource source,
    PlatformException error,
  ) {
    final denied =
        error.code == 'camera_access_denied' ||
        error.code == 'photo_access_denied';
    if (denied) {
      return source == EvidenceSource.camera
          ? 'Kameraya erişim izni verilmemiş. Ayarlardan izin verip yeniden '
                'deneyin.'
          : 'Fotoğraflara erişim izni verilmemiş. Ayarlardan izin verip '
                'yeniden deneyin.';
    }
    return 'Dosya seçilemedi. Yeniden deneyin.';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: const MyAppbar(title: 'Sorun Bildirimi'),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) => _body(context),
      ),
    );
  }

  /// Yükleniyor, hata, hiç uyuşmazlık yok ve liste ayrı: ulaşılamayan sunucuda
  /// "sorun bildirilmemiş" demek yanlış olur.
  Widget _body(BuildContext context) {
    switch (_viewModel.load) {
      case DisputeLoad.loading:
        return const Center(child: CircularProgressIndicator());
      case DisputeLoad.failed:
        return _refreshable(_errorState(context));
      case DisputeLoad.ready:
        final cases = _viewModel.cases;
        if (cases.isEmpty) return _refreshable(_emptyState());

        return _refreshable(
          ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: AppPadding.primaryAll,
            itemCount: cases.length,
            separatorBuilder: (context, index) =>
                const SizedBox(height: AppSizes.space),
            itemBuilder: (context, index) {
              final entry = cases[index];
              final upload = _viewModel.upload;
              return DisputeCard(
                entry: entry,
                upload: upload?.disputeId == entry.dispute.id ? upload : null,
                downloadingId: _viewModel.downloadingId,
                onAttach: () => _attach(entry),
                onDownload: _download,
                onRetryEvidence: () =>
                    _viewModel.reloadEvidence(entry.dispute.id),
              );
            },
          ),
        );
    }
  }

  Widget _refreshable(Widget child) {
    return RefreshIndicator(onRefresh: _onRefresh, child: child);
  }

  Widget _emptyState() {
    return const EmptyState(
      icon: AppIcons.shield,
      title: 'Bildirilmiş bir sorun yok',
      description:
          'Bu iş için henüz bir uyuşmazlık açılmamış. Açıldığında kanıtlarıyla '
          'birlikte burada görünür.',
    );
  }

  Widget _errorState(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: AppPadding.primaryAll,
      children: [
        const SizedBox(height: AppSizes.spaceHuge),
        Center(
          child: AppIcon(
            AppIcons.alert,
            size: AppSizes.iconLarge,
            color: context.textTertiary,
          ),
        ),
        const SizedBox(height: AppSizes.spaceMedium),
        Text(
          _viewModel.errorMessage ?? 'Uyuşmazlıklar alınamadı.',
          textAlign: TextAlign.center,
          style: context.textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSizes.spaceMedium),
        Center(
          child: OutlinedButton(
            key: const ValueKey('dispute-retry'),
            onPressed: _viewModel.start,
            child: const Text('Tekrar Dene'),
          ),
        ),
      ],
    );
  }
}
