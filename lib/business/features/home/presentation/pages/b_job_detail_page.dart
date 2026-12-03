import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/product/router/business_routes.dart';
import 'package:koala/product/widgets/messaging_gate_note.dart';
import 'package:koala/business/features/home/models/b_job_post.dart';
import 'package:koala/business/features/home/models/b_pricing_breakdown.dart';
import 'package:koala/business/features/home/models/job_applicant.dart';
import 'package:koala/business/features/home/models/worker_identity.dart';
import 'package:koala/business/features/home/presentation/providers/b_jobs_provider.dart';
import 'package:koala/business/features/home/presentation/widgets/b_job_gallery_section.dart';
import 'package:koala/business/features/home/presentation/widgets/b_talent_pool_button.dart';
import 'package:koala/business/features/home/presentation/widgets/b_payment_attempts_section.dart';
import 'package:koala/business/features/home/presentation/widgets/b_pricing_breakdown_card.dart';
import 'package:koala/business/features/home/presentation/widgets/b_worker_identity_card.dart';
import 'package:koala/business/features/transport/models/transport_plan_draft.dart';
import 'package:koala/business/features/transport/presentation/pages/b_transport_plan_page.dart';
import 'package:koala/business/features/transport/presentation/widgets/b_transport_add_button.dart';
import 'package:koala/business/features/transport/presentation/widgets/b_transport_plan_summary.dart';
import 'package:koala/employee/features/home/models/job.dart';
import 'package:koala/employee/features/home/models/job_detail.dart';
import 'package:koala/employee/features/jobs/models/assignment.dart';
import 'package:koala/employee/features/jobs/models/cancellation.dart';
import 'package:koala/employee/features/jobs/models/dispute.dart';
import 'package:koala/employee/features/jobs/models/job_application.dart';
import 'package:koala/employee/features/jobs/models/review.dart';
import 'package:koala/employee/features/jobs/models/work_session.dart';
import 'package:koala/employee/features/jobs/presentation/widgets/review_state_row.dart';
import 'package:koala/employee/features/profile/presentation/widgets/profile_avatar.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icon_data.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/extensions/date_extensions.dart';
import 'package:koala/product/features/account/account_navigation.dart';
import 'package:koala/product/features/account/models/address_required_error_codes.dart';
import 'package:koala/product/formatters/turkish_money_formatter.dart';
import 'package:koala/product/models/gallery_image.dart';
import 'package:koala/product/features/dispute/dispute_routes.dart';
import 'package:koala/product/features/dispute/presentation/widgets/dispute_summary_card.dart';
import 'package:koala/product/features/transport/models/transport_plan.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/providers/job_gallery_provider.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/confirm_dialog.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/my_textfield.dart';
import 'package:koala/product/widgets/reason_dialog.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_job_detail_viewmodel.dart';
import 'package:url_launcher/url_launcher.dart';

/// İşverenin ilan detayı ve başvurular: ilan `GET /jobs/{id}`'den, başvurular
/// [BJobsProvider]'dan.
class BJobDetailPage extends StatefulWidget {
  const BJobDetailPage({
    super.key,
    required this.viewModel,
    this.galleryProvider,
    this.openExternalUrl,
  });

  final BJobDetailViewModel viewModel;

  final JobGalleryProvider? galleryProvider;

  /// Testler sahte açıcı geçiyor; verilmezse `url_launcher`.
  final Future<bool> Function(Uri url)? openExternalUrl;

  @override
  State<BJobDetailPage> createState() => _BJobDetailPageState();
}

class _BJobDetailPageState extends State<BJobDetailPage> {
  static const double _tintAlpha = 0.12;

  static const double _detailLabelWidth = 80;

  static const double _applicantAvatar = 48;

  static const double _workerAvatar = 56;

  /// Varsayılan 4 bu boyutta dolu daire gibi görünüyor.
  static const double _spinnerStroke = 2;

  static const double _multilineHeight = 1.4;

  BJobDetailViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_viewModel.start());
    });
  }

  void _showOutcome(JobDetailOutcome outcome) {
    if (!mounted) return;
    if (outcome.succeeded) {
      AppToast.success(context, outcome.message);
    } else {
      AppToast.error(context, outcome.message);
    }
  }

  // ------------------------------------------------------------- Ulaşım

  Future<void> _editTransportPlan() async {
    final current = _viewModel.transportPlan;
    final saved = await context.push<TransportPlan>(
      BusinessRoutes.transportPlan,
      extra: BTransportPlanArgs(
        jobId: _viewModel.jobId,
        initial: current == null ? null : TransportPlanDraft.fromPlan(current),
        original: current,
        jobStart: _viewModel.detail?.startDateTime,
      ),
    );
    if (saved == null || !mounted) return;
    _viewModel.setTransportPlan(saved);
  }

  void _openShuttleBoardings(ShuttleDraft shuttle) {
    final shuttleId = shuttle.id;
    if (shuttleId == null) return;
    unawaited(
      context.push(
        BusinessRoutes.shuttleBoardingsLocation(shuttleId, name: shuttle.name),
      ),
    );
  }

  // ------------------------------------------------------------ Atama

  /// Ekran toast'ları kendisi gösterir; sonraki yüklemede sunucunun
  /// `myReview`'u esas.
  Future<void> _reviewWorker(Assignment assignment) async {
    if (!_viewModel.canReviewWorker(assignment)) return;
    await context.push('/review', extra: ReviewSubject.forWorker(assignment));
  }

  Future<void> _requestPayment() async {
    final assignment = _viewModel.assignment;
    if (assignment == null ||
        !assignment.needsEmployerPayment ||
        _viewModel.isStartingPayment ||
        !_viewModel.canStartPayment) {
      return;
    }
    final generation = _viewModel.assignmentGeneration;

    final breakdown = assignment.pricing;
    if (breakdown == null) {
      AppToast.error(context, 'Atamanın fiyat dökümü alınamadı.');
      return;
    }

    await _viewModel.whileStartingPayment(() async {
      try {
        final confirmed = await _confirmPayment(breakdown);
        if (confirmed != true ||
            !mounted ||
            !_viewModel.isStillCurrent(
              assignment.id,
              generation,
              (current) =>
                  current.needsEmployerPayment && _viewModel.canStartPayment,
            )) {
          return;
        }

        await _viewModel.openPaymentPage(_viewModel.assignment!);
        if (!mounted) return;
        context.go(
          Uri(
            path: '/payment-result',
            queryParameters: {'assignmentId': assignment.id},
          ).toString(),
        );
      } on ApiException catch (error) {
        if (!mounted) return;
        AppToast.error(context, error.message);
        // İşverenin adresi yoksa ödeme başlamıyor ve sunucunun mesajı ne
        // yapılacağını söylemiyor; kullanıcı adres ekranına götürülür.
        if (AddressRequiredErrorCodes.matches(error)) {
          await AccountNavigation.openAddress(context);
        }
      }
    });
  }

  /// Atamayı iptal eder. Önce kesinti önizlemesi çekilir: para kaybettiren
  /// karar bilmeden verilmemeli. Önizleme alınamazsa kutu kuralı kelimeyle
  /// anlatır.
  Future<void> _cancelAssignment() async {
    final assignment = _viewModel.assignment;
    if (assignment == null ||
        _viewModel.isRunningAssignmentAction ||
        !_viewModel.canCompleteAssignment(assignment)) {
      return;
    }
    final generation = _viewModel.assignmentGeneration;

    final preview = await _viewModel.fetchCancellationPreview(assignment);
    if (!mounted ||
        !_viewModel.isStillCurrent(
          assignment.id,
          generation,
          _viewModel.canCompleteAssignment,
        )) {
      return;
    }

    if (preview != null && !preview.cancellableNow) {
      AppToast.error(context, 'Bu iş artık iptal edilemez');
      await _viewModel.loadAssignment();
      return;
    }

    final reason = await ReasonDialog.show(
      context,
      title: 'İşi iptal et',
      description: _cancellationDescription(preview),
      fieldLabel: 'İptal gerekçen',
      confirmLabel: 'İptal Et',
    );
    if (reason == null || !mounted) return;

    await _viewModel.cancelAssignment(
      assignmentId: assignment.id,
      generation: generation,
      reason: reason,
      onOutcome: _showOutcome,
    );
  }

  /// Tutar bağlayıcı değil: kutu açıkken cezasız pencere kapanabilir, sunucu
  /// yeniden hesaplar.
  String _cancellationDescription(CancellationPreview? preview) {
    const opening = 'İş iptal edilecek ve geri alınamayacak.';
    if (preview == null) {
      return '$opening\n\nİşin başlamasına yeterli süre varsa kesinti '
          'uygulanmaz; süre daraldıysa geç iptal ücreti kesilir, iş '
          'başladıysa iade yapılmaz. Uygulanan tutarı iptalden sonra '
          'göreceksin.';
    }

    if (!preview.hasFee) {
      return '$opening\n\nŞu an iptal edersen kesinti uygulanmaz, ücretin '
          'tamamı (${TurkishMoneyFormatter.format(preview.refundAmount, 'TRY')}) iade edilir. '
          'Tutar iptal anında yeniden hesaplanır.';
    }

    final started = preview.hasStarted
        ? ' İş başladığı için iade yapılmıyor.'
        : '';

    return '$opening\n\nŞu an iptal edersen %${preview.feePercent} kesinti '
        'uygulanır: ${TurkishMoneyFormatter.format(preview.feeAmount, 'TRY')} kesilir, '
        '${TurkishMoneyFormatter.format(preview.refundAmount, 'TRY')} iade edilir.$started '
        'Tutar iptal anında yeniden hesaplanır.';
  }

  /// Dönünce durum tazelenir; karar bu arada verilmiş olabilir.
  Future<void> _openDisputeScreen(Dispute dispute) =>
      _openDisputeScreenFor(dispute.assignmentId);

  Future<void> _openDisputeScreenFor(String assignmentId) async {
    await context.push(DisputeRoutes.location(assignmentId));
    if (!mounted) return;
    unawaited(_viewModel.loadDisputes(assignmentId));
  }

  /// Uyuşmazlık açar; yalnız para emanetteyken, parayı dondurur.
  Future<void> _openDispute() async {
    final assignment = _viewModel.assignment;
    if (assignment == null || !_viewModel.canOpenDisputeFor(assignment)) {
      return;
    }
    final generation = _viewModel.assignmentGeneration;

    final reason = await ReasonDialog.show(
      context,
      title: 'Sorun bildir',
      description:
          'Bu işle ilgili bir sorun bildireceksin. Emanetteki ücret, Koala '
          'konuyu inceleyip sonuçlandırana kadar dondurulur; çalışana ödeme '
          'yapılmaz ve iş kendiliğinden tamamlanmaz.',
      fieldLabel: 'Yaşadığın sorun',
      confirmLabel: 'Bildir',
      isDestructive: false,
    );
    if (reason == null || !mounted) return;

    final opened = await _viewModel.openDispute(
      assignmentId: assignment.id,
      generation: generation,
      reason: reason,
      onOutcome: _showOutcome,
    );

    // Açılınca doğrudan kanıt ekleme ekranı; dosya çoğu zaman elde.
    if (opened && mounted) await _openDisputeScreenFor(assignment.id);
  }

  // ------------------------------------------------------ Kimlik bilgileri

  /// Sigorta için kimliği açar. Önce onay: sunucu her okumayı çalışana
  /// bildiriyor.
  Future<void> _revealWorkerIdentity(Assignment assignment) async {
    if (_viewModel.isRevealingIdentity ||
        !_viewModel.canRevealWorkerIdentity(assignment)) {
      return;
    }
    final generation = _viewModel.assignmentGeneration;

    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Kimlik bilgilerini göster',
      message:
          'Görüntülemeniz kayda geçer ve çalışana bildirilir. Bilgiler '
          'yalnızca sigorta bildirimi için gösterilir ve bir dakika sonra '
          'gizlenir.',
      actionLabel: 'Göster',
      isDestructive: false,
    );

    if (confirmed != true ||
        !mounted ||
        !_viewModel.isStillCurrent(
          assignment.id,
          generation,
          _viewModel.canRevealWorkerIdentity,
        )) {
      return;
    }

    final notice = await _viewModel.revealWorkerIdentity(assignment);
    if (notice == null || !mounted) return;
    if (notice.isError) {
      AppToast.error(context, notice.message);
    } else {
      AppToast.info(context, notice.message);
    }
  }

  Future<void> _copyIdentityNumber(WorkerIdentity identity) async {
    await Clipboard.setData(ClipboardData(text: identity.tcIdentityNumber));
    if (!mounted) return;
    AppToast.success(context, 'TCKN kopyalandı');
  }

  // ------------------------------------------------------------ Şablonlar

  /// İlan gelmeden çizilmez: şablon var olan ilandan çıkarılıyor.
  Widget? _saveAsTemplateAction() {
    if (_viewModel.detail == null) return null;

    return IconButton(
      tooltip: 'Şablon olarak kaydet',
      icon: AppIcon(AppIcons.fileText, color: context.textPrimary),
      onPressed: _viewModel.isSavingTemplate ? null : _saveAsTemplate,
    );
  }

  /// Ad zorunlu olduğu için boşken onayı kapalı tutan [ReasonDialog].
  Future<void> _saveAsTemplate() async {
    if (_viewModel.isSavingTemplate) return;

    final name = await ReasonDialog.show(
      context,
      title: 'Şablon olarak kaydet',
      description:
          'İlanın başlığı, kategorisi, ücreti ve gereksinimleri şablona '
          'kopyalanır. Adres ve tarih kopyalanmaz; sonraki ilanda yeniden '
          'girilir.',
      fieldLabel: 'Şablon adı',
      confirmLabel: 'Kaydet',
      isDestructive: false,
    );
    if (name == null || !mounted) return;

    final outcome = await _viewModel.saveAsTemplate(name);
    if (outcome == null || !mounted) return;

    if (outcome.succeeded) {
      AppToast.success(
        context,
        outcome.message,
        actionLabel: 'Şablonlarım',
        // Toast sayfadan uzun yaşayabilir; ayrılmış sayfanın context'i hata
        // verirdi.
        onAction: () {
          if (mounted) context.push('/business/job-templates');
        },
      );
    } else {
      AppToast.error(context, outcome.message);
    }
  }

  /// Geri alınamaz: para çıkışa hazırlanır. Önce onay, özellikle mesai
  /// sürerken.
  Future<void> _completeAssignment() async {
    final assignment = _viewModel.assignment;
    if (assignment == null ||
        _viewModel.isCompleting ||
        !_viewModel.canCompleteAssignment(assignment)) {
      return;
    }
    final generation = _viewModel.assignmentGeneration;

    final confirmed = await _confirmCompletion(assignment);
    if (confirmed != true || !mounted) return;

    await _viewModel.completeAssignment(
      assignmentId: assignment.id,
      generation: generation,
      onOutcome: _showOutcome,
    );
  }

  /// "Ödemeye Git": kart başka çalışanınsa önce o atama seçilir. Snapshot
  /// doğrulanmadan ödeme başlamaz; o zaman kullanıcıya söylenir.
  Future<void> _openPaymentFor(Assignment assignment) async {
    if (_viewModel.assignment?.id != assignment.id) {
      await _viewModel.selectAssignment(assignment.id);
      if (!mounted || _viewModel.assignment?.id != assignment.id) return;
    }

    if (!_viewModel.canStartPayment) {
      AppToast.info(
        context,
        'Ödeme durumu doğrulanıyor; birazdan tekrar dene.',
      );
      return;
    }

    await _requestPayment();
  }

  Future<void> _openChat(JobApplicant applicant) {
    return _viewModel.openChat(
      applicant,
      present: (conversation) async {
        if (!mounted) return;
        await context.push('/business/chat-detail', extra: conversation);
      },
      onError: (message) {
        if (mounted) AppToast.error(context, message);
      },
    );
  }

  Future<void> _openCv(JobApplicant applicant) async {
    final url = applicant.cvUrl;
    if (url == null || url.isEmpty) return;

    final open =
        widget.openExternalUrl ??
        (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
    final opened = await open(Uri.parse(url));
    if (!mounted || opened) return;
    AppToast.error(context, 'Özgeçmiş açılamadı');
  }

  Future<void> _approve(JobApplicant applicant) async {
    final outcome = await _viewModel.respond(applicant, approve: true);
    if (outcome != null) _showOutcome(outcome);
  }

  Future<void> _reject(JobApplicant applicant) async {
    final reason = await _askRejectionReason(applicant);
    if (reason == null || !mounted) return;

    final outcome = await _viewModel.respond(
      applicant,
      approve: false,
      reason: reason,
    );
    if (outcome == null || !mounted) return;
    // Ret başarılı da olsa kırmızı: geri alınamayan bir karar.
    AppToast.error(context, outcome.message);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => _buildPage(context),
    );
  }

  Widget _buildPage(BuildContext context) {
    final post = _viewModel.post;

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: MyAppbar(
        title: "İlan Detayı",
        actions: [?_saveAsTemplateAction()],
      ),
      body: _body(
        post,
        companyImages: _viewModel.companyImages,
        jobsError: _viewModel.jobsError,
        jobsLoading: _viewModel.jobsLoading,
        jobsHaveLoaded: _viewModel.jobsHaveLoaded,
      ),
    );
  }

  Widget _body(
    BJobPost? post, {
    required List<GalleryImage> companyImages,
    required String? jobsError,
    required bool jobsLoading,
    required bool jobsHaveLoaded,
  }) {
    if (_viewModel.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final message = _viewModel.errorMessage;
    if (message != null) return _errorState(message);

    final job = _viewModel.detail;
    if (job == null) {
      return Center(
        child: Text('İlan bulunamadı', style: context.textTheme.titleSmall),
      );
    }

    // Provider'daki kayıt gelmemiş olabilir; detayın durumuna bakılıyor.
    final isActive = job.status == JobStatus.open;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _jobInfoCard(context, job, isActive: isActive),
          Padding(
            padding: AppPadding.primaryHorizontal,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: AppSizes.spaceLarge),
                if (job.description != null) ...[
                  _sectionTitle(context, "Açıklama"),
                  const SizedBox(height: AppSizes.spaceSmall),
                  Text(
                    job.description!,
                    style: context.textTheme.bodyMedium?.copyWith(height: 1.5),
                  ),
                  const SizedBox(height: AppSizes.spaceLarge),
                ],
                BJobGallerySection(
                  jobId: _viewModel.jobId,
                  canManage: post != null,
                  companyImages: job.company == null ? const [] : companyImages,
                  provider: widget.galleryProvider,
                ),
                const SizedBox(height: AppSizes.spaceLarge),
                _sectionTitle(context, "Detaylar"),
                const SizedBox(height: AppSizes.space),
                _detailsCard(context, job),
                const SizedBox(height: AppSizes.spaceLarge),
                ..._transportSection(),
                ..._timesheetSection(),
                ..._peopleSection(
                  post,
                  isActive: isActive,
                  jobsError: jobsError,
                  jobsLoading: jobsLoading,
                  jobsHaveLoaded: jobsHaveLoaded,
                ),
                const SizedBox(height: AppSizes.navBarClearance),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Ulaşım planı özeti (#197); yokken "plan ekle".
  List<Widget> _transportSection() {
    if (_viewModel.transportUnavailable) return const [];
    final plan = _viewModel.transportPlan;
    final Widget body;
    if (_viewModel.isTransportLoading) {
      body = const LinearProgressIndicator(
        key: ValueKey('b-transport-loading'),
      );
    } else if (_viewModel.transportError != null) {
      body = _transportErrorPanel(_viewModel.transportError!);
    } else if (plan == null) {
      body = BTransportAddButton(
        key: const ValueKey('b-transport-add'),
        onPressed: _editTransportPlan,
      );
    } else {
      body = BTransportPlanSummary(
        plan: TransportPlanDraft.fromPlan(plan),
        onEdit: _editTransportPlan,
        onOpenBoardings: _openShuttleBoardings,
      );
    }

    return [
      _sectionTitle(context, 'Ulaşım'),
      const SizedBox(height: AppSizes.space),
      body,
      const SizedBox(height: AppSizes.spaceLarge),
    ];
  }

  Widget _transportErrorPanel(String message) {
    return Container(
      key: const ValueKey('b-transport-error'),
      width: double.infinity,
      padding: AppPadding.card,
      decoration: _panelDecoration(context),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Ulaşım planı alınamadı: $message',
              style: context.textTheme.bodySmall?.copyWith(
                color: context.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: AppSizes.spaceSmall),
          TextButton(
            onPressed: _viewModel.loadTransportPlan,
            child: const Text('Tekrar dene'),
          ),
        ],
      ),
    );
  }

  /// İş takibi: durum, mesai ve tamamlama; yalnız ataması olan ilanda.
  List<Widget> _timesheetSection() {
    final assignment = _viewModel.assignment;
    if (assignment == null) {
      if (_viewModel.hasLoadedAssignments &&
          !_viewModel.isAssignmentLoading &&
          _viewModel.assignmentLoadError == null) {
        return const [];
      }
      return [
        _sectionTitle(context, 'İş Takibi'),
        const SizedBox(height: AppSizes.space),
        _assignmentLoadStatePanel(),
        const SizedBox(height: AppSizes.spaceLarge),
      ];
    }

    return [
      _sectionTitle(context, 'İş Takibi'),
      const SizedBox(height: AppSizes.space),
      Container(
        width: double.infinity,
        padding: AppPadding.primaryAll,
        decoration: _panelDecoration(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!_viewModel.isAssignmentStateVerified) ...[
              _assignmentLoadStatePanel(),
              const SizedBox(height: AppSizes.spaceMedium),
            ],
            if (_viewModel.assignments.length > 1) ...[
              Text('Çalışan seç', style: context.textTheme.labelMedium),
              const SizedBox(height: AppSizes.spaceTiny),
              DropdownButton<String>(
                key: const ValueKey('assignment-selector'),
                value: assignment.id,
                isExpanded: true,
                items: [
                  for (
                    var index = 0;
                    index < _viewModel.assignments.length;
                    index++
                  )
                    DropdownMenuItem(
                      value: _viewModel.assignments[index].id,
                      child: Text(
                        _viewModel
                                    .assignments[index]
                                    .worker
                                    ?.fullName
                                    .isNotEmpty ==
                                true
                            ? _viewModel.assignments[index].worker!.fullName
                            : 'Çalışan ${index + 1}',
                      ),
                    ),
                ],
                onChanged:
                    _viewModel.isRunningAssignmentAction ||
                        !_viewModel.isAssignmentListVerified
                    ? null
                    : (id) {
                        if (id != null) {
                          unawaited(_viewModel.selectAssignment(id));
                        }
                      },
              ),
              const SizedBox(height: AppSizes.space),
            ],
            _assignmentStatusRow(assignment),
            const SizedBox(height: AppSizes.spaceSmall),
            _assignmentTimelineRow(assignment),
            if (_viewModel.workSessions.isNotEmpty) ...[
              const SizedBox(height: AppSizes.space),
              ..._viewModel.workSessions.map(_workSessionRow),
              const SizedBox(height: AppSizes.spaceSmall),
              _totalWorkedRow(),
            ] else if (_viewModel.workSessionsError == null) ...[
              const SizedBox(height: AppSizes.spaceSmall),
              Text(
                'Çalışan henüz mesai başlatmadı.',
                style: context.textTheme.bodyMedium?.copyWith(
                  color: context.textSecondary,
                ),
              ),
            ],
            ?_disputeEntry(),
            if (!_viewModel.isDisputeStateVerified) ...[
              const SizedBox(height: AppSizes.spaceMedium),
              _disputeStatePanel(assignment),
            ],
            if (assignment.needsEmployerPayment) ...[
              const SizedBox(height: AppSizes.spaceMedium),
              if (_viewModel.canStartPayment)
                _paymentButton()
              else
                _paymentPendingPanel(),
            ],
            if (_viewModel.canCompleteAssignment(assignment)) ...[
              const SizedBox(height: AppSizes.spaceMedium),
              _completeButton(),
            ],
            if (_viewModel.canReviewWorker(assignment)) ...[
              const SizedBox(height: AppSizes.spaceMedium),
              _reviewRow(assignment),
            ],
            ..._workerIdentitySection(assignment),
            ..._assignmentActions(assignment),
          ],
        ),
      ),
      const SizedBox(height: AppSizes.spaceLarge),
      _sectionTitle(context, 'Ödeme Denemeleri'),
      const SizedBox(height: AppSizes.space),
      BPaymentAttemptsSection(
        attempts: _viewModel.paymentAttempts,
        isLoading: _viewModel.arePaymentAttemptsLoading,
        errorMessage: _viewModel.paymentAttemptsError,
        onRetry: () => _viewModel.loadPaymentAttempts(),
      ),
      const SizedBox(height: AppSizes.spaceLarge),
    ];
  }

  Widget _assignmentLoadStatePanel() {
    final error = _viewModel.isAssignmentLoading
        ? null
        : _viewModel.assignmentSnapshotError;
    return Container(
      key: error == null
          ? const ValueKey('assignment-loading')
          : const ValueKey('assignment-load-error'),
      width: double.infinity,
      padding: AppPadding.card,
      decoration: _panelDecoration(context),
      child: Row(
        children: [
          Expanded(
            child: Text(
              error ?? 'Atama bilgileri güncelleniyor.',
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.textSecondary,
              ),
            ),
          ),
          if (error != null)
            TextButton(
              key: const ValueKey('retry-assignment-load'),
              onPressed: _viewModel.loadAssignment,
              child: const Text('Tekrar Dene'),
            ),
        ],
      ),
    );
  }

  Widget _disputeStatePanel(Assignment assignment) {
    return Container(
      width: double.infinity,
      padding: AppPadding.card,
      decoration: _panelDecoration(context),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _viewModel.areDisputesLoading
                  ? 'Uyuşmazlık durumu kontrol ediliyor.'
                  : 'Uyuşmazlık durumu doğrulanamadı.',
            ),
          ),
          if (!_viewModel.areDisputesLoading)
            TextButton(
              onPressed: () => _viewModel.loadDisputes(assignment.id),
              child: const Text('Yenile'),
            ),
        ],
      ),
    );
  }

  Widget _paymentPendingPanel() {
    final message = _viewModel.arePaymentAttemptsLoading
        ? 'Ödeme denemeleri kontrol ediliyor.'
        : _viewModel.paymentAttemptsError != null
        ? 'Ödeme durumu doğrulanamadı. Yeni ödeme başlatmadan önce yenile.'
        : 'Ödeme sonucu doğrulanıyor.';

    return Container(
      width: double.infinity,
      padding: AppPadding.card,
      decoration: _panelDecoration(context),
      child: Row(
        children: [
          Expanded(child: Text(message)),
          if (!_viewModel.arePaymentAttemptsLoading)
            TextButton(
              onPressed: () => _viewModel.loadPaymentAttempts(),
              child: const Text('Yenile'),
            ),
        ],
      ),
    );
  }

  Widget _paymentButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        key: const ValueKey('start-payment'),
        onPressed: _viewModel.isStartingPayment ? null : _requestPayment,
        icon: _viewModel.isStartingPayment
            ? const SizedBox.square(
                dimension: AppSizes.iconSmall,
                child: CircularProgressIndicator(strokeWidth: _spinnerStroke),
              )
            : const AppIcon(AppIcons.shield, size: AppSizes.iconSmall),
        label: const Text('Güvenli Ödemeyi Tamamla'),
      ),
    );
  }

  Future<bool?> _confirmPayment(BPricingBreakdown breakdown) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.secondaryCircular,
        ),
        title: Text(
          'Ödemeyi Onayla',
          style: dialogContext.textTheme.titleMedium,
        ),
        content: SingleChildScrollView(
          child: BPricingBreakdownCard(breakdown: breakdown),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ödemeye geç'),
          ),
        ],
      ),
    );
  }

  Widget _assignmentStatusRow(Assignment assignment) {
    return Row(
      children: [
        Text('Durum', style: context.textTheme.bodyMedium),
        const Spacer(),
        _badge(
          context,
          color: assignment.status == AssignmentStatus.inProgress
              ? AppColors.progress
              : context.accentColor,
          child: Text(
            assignment.status.displayName,
            style: context.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: assignment.status == AssignmentStatus.inProgress
                  ? AppColors.progress
                  : context.accentColor,
            ),
          ),
        ),
      ],
    );
  }

  /// Atamanın zaman çizelgesi: başvuru, kabul, ödeme, tamamlanma. Göndermeyen
  /// sunucuda "—" yazılıyor ki satırın neyi taşıdığı okunsun.
  Widget _assignmentTimelineRow(Assignment assignment) {
    final application = assignment.application;
    final securedAt = assignment.paymentSecuredAt;
    final paidOutAt = assignment.payout?.completedAt;
    final paymentDetail = assignment.paymentStatus.isPaid && paidOutAt != null
        ? ' (hesaba geçti: ${paidOutAt.toLocal().asShortDateTime})'
        : securedAt != null
        ? ' (emanete alındı: ${securedAt.toLocal().asShortDateTime})'
        : '';

    return Text(
      'Başvuru: ${_stamp(application?.applicationDateTime)}'
      ' · Kabul: ${_stamp(application?.answeredDateTime)}'
      ' · Ödeme: ${assignment.paymentStatus.displayName}$paymentDetail'
      ' · Tamamlandı: ${_stamp(assignment.actualCompletionDateTime)}',
      key: const ValueKey('assignment-timeline'),
      style: context.textTheme.bodySmall?.copyWith(
        color: context.textSecondary,
        height: _multilineHeight,
      ),
    );
  }

  static String _stamp(DateTime? value) =>
      value?.toLocal().asShortDateTime ?? '—';

  /// Açık oturumda çıkış yerine "sürüyor".
  Widget _workSessionRow(WorkSession session) {
    final start = session.checkInAt;
    final end = session.checkOutAt;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.spaceSmall),
      child: Row(
        children: [
          Icon(
            session.isOpen
                ? Icons.play_circle_outline_rounded
                : Icons.check_circle_outline_rounded,
            size: AppSizes.iconSmall,
            color: session.isOpen ? AppColors.progress : context.textTertiary,
          ),
          const SizedBox(width: AppSizes.spaceSmall),
          Expanded(
            child: Text(
              start == null
                  ? '—'
                  : '${start.asShortDate} · ${start.asShortTime}'
                        ' - ${end?.asShortTime ?? 'sürüyor'}',
              style: context.textTheme.bodyMedium,
            ),
          ),
          Text(
            session.elapsed.asWorkDuration,
            style: context.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  /// Toplam süre; açık oturum da sayılıyor, sunucunun `workHours`'ı yalnız
  /// kapanmışlardan, mesai sürerken farklı olabilir.
  Widget _totalWorkedRow() {
    final total = _viewModel.workSessions.fold<Duration>(
      Duration.zero,
      (sum, session) => sum + session.elapsed,
    );

    return Row(
      children: [
        Text(
          'Toplam',
          style: context.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const Spacer(),
        Text(
          total.asWorkDuration,
          style: context.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: context.accentColor,
          ),
        ),
      ],
    );
  }

  /// Uyuşmazlık girişi: açıksa uyarı bandı, sonuçlanmışsa özet (#215).
  /// Kararlardan sonra da sonuç ve kanıtlar görülebilmeli.
  Widget? _disputeEntry() {
    if (_viewModel.disputes.isEmpty) return null;

    final open = _viewModel.disputes
        .where((dispute) => dispute.isOpen)
        .firstOrNull;
    if (open != null) return _openDisputeBanner(open);

    final newest = Dispute.newestFirst(_viewModel.disputes).first;
    return Padding(
      padding: const EdgeInsets.only(top: AppSizes.spaceMedium),
      child: DisputeSummaryCard(
        dispute: newest,
        onOpen: () => _openDisputeScreen(newest),
      ),
    );
  }

  /// Açık uyuşmazlık parayı donduruyor; tamamlamanın neden beklediği
  /// söylenmeli.
  Widget _openDisputeBanner(Dispute open) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSizes.spaceMedium),
      child: Material(
        color: AppColors.warning.withValues(alpha: _tintAlpha),
        borderRadius: AppRadius.innerCircular,
        child: InkWell(
          key: const ValueKey('open-dispute-banner'),
          borderRadius: AppRadius.innerCircular,
          onTap: () => _openDisputeScreen(open),
          child: Padding(
            padding: AppPadding.primaryAll,
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Açık sorun bildirimi · ${open.status.displayName}',
                    style: context.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (open.reason != null) ...[
                    const SizedBox(height: AppSizes.spaceTiny),
                    Text(
                      open.reason!,
                      style: context.textTheme.bodyMedium?.copyWith(
                        color: context.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSizes.spaceTiny),
                  Text(
                    'Emanetteki ücret, Koala sonuçlandırana kadar dondurulur.',
                    style: context.textTheme.labelMedium?.copyWith(
                      color: context.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSizes.spaceSmall),
                  Text(
                    'Kanıt ekle ya da görüntüle',
                    style: context.textTheme.bodyMedium?.copyWith(
                      color: context.accentColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Sigorta için kimlik: düğme ya da açılmış kart. Sunucu `404` dediyse
  /// çizilmez; kart açıkken düğme yok, ikinci istek ikinci kayıt ve bildirim
  /// demek.
  List<Widget> _workerIdentitySection(Assignment assignment) {
    final identity = _viewModel.revealedIdentityFor(assignment);
    if (identity != null) {
      return [
        const SizedBox(height: AppSizes.spaceMedium),
        BWorkerIdentityCard(
          identity: identity,
          onCopyIdentityNumber: () => _copyIdentityNumber(identity),
          onHide: _viewModel.clearWorkerIdentity,
        ),
      ];
    }

    if (!_viewModel.canRevealWorkerIdentity(assignment)) return const [];

    return [
      const SizedBox(height: AppSizes.spaceMedium),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          key: const ValueKey('reveal-worker-identity'),
          onPressed:
              _viewModel.isRevealingIdentity ||
                  _viewModel.isRunningAssignmentAction
              ? null
              : () => _revealWorkerIdentity(assignment),
          icon: _viewModel.isRevealingIdentity
              ? const SizedBox.square(
                  dimension: AppSizes.iconSmall,
                  child: CircularProgressIndicator(strokeWidth: _spinnerStroke),
                )
              : const AppIcon(AppIcons.eyeOpen, size: AppSizes.iconSmall),
          label: const Text('Kimlik bilgilerini göster (sigorta için)'),
        ),
      ),
    ];
  }

  /// İptal iş kapanmadan; sorun bildirme para emanetteyken ve açık bildirim
  /// yokken. İkisi de sunucunun kapısı.
  List<Widget> _assignmentActions(Assignment assignment) {
    final canCancel = _viewModel.canCompleteAssignment(assignment);
    final canDispute = _viewModel.canOpenDisputeFor(assignment);

    if (!canCancel && !canDispute) return const [];

    return [
      const SizedBox(height: AppSizes.spaceSmall),
      Row(
        children: [
          if (canDispute)
            Expanded(
              child: TextButton(
                onPressed: _viewModel.isRunningAssignmentAction
                    ? null
                    : _openDispute,
                child: const Text('Sorun Bildir'),
              ),
            ),
          if (canCancel)
            Expanded(
              child: TextButton(
                onPressed: _viewModel.isRunningAssignmentAction
                    ? null
                    : _cancelAssignment,
                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                child: const Text('İşi İptal Et'),
              ),
            ),
        ],
      ),
    ];
  }

  /// Değerlendirme durumu ve düğmesi; çalışan tarafıyla aynı [ReviewStateRow].
  Widget _reviewRow(Assignment assignment) {
    return KeyedSubtree(
      key: const ValueKey('assignment-review'),
      child: ReviewStateRow(
        ownReview: _viewModel.ownReviewFor(assignment),
        hasReviewed: _viewModel.hasReviewed(assignment),
        counterpartyReviewed: assignment.counterpartyReviewed,
        pendingText: 'Çalışanı henüz değerlendirmediniz.',
        buttonLabel: 'Çalışanı Değerlendirin',
        buttonKey: const ValueKey('assignment-review-button'),
        onReview: _viewModel.isRunningAssignmentAction
            ? null
            : () => _reviewWorker(assignment),
      ),
    );
  }

  Widget _completeButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _viewModel.isCompleting ? null : _completeAssignment,
        style: ElevatedButton.styleFrom(
          backgroundColor: context.accentColor,
          foregroundColor: context.onAccentColor,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: AppSizes.space),
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadius.innerCircular,
          ),
          textStyle: context.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        child: _viewModel.isCompleting
            ? SizedBox(
                width: AppSizes.icon,
                height: AppSizes.icon,
                child: CircularProgressIndicator(
                  strokeWidth: _spinnerStroke,
                  color: context.onAccentColor,
                ),
              )
            : const Text('İşi Tamamla'),
      ),
    );
  }

  Future<bool?> _confirmCompletion(Assignment assignment) {
    final hasOpenSession = _viewModel.workSessions.any(
      (session) => session.isOpen,
    );

    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.secondaryCircular,
        ),
        title: Text('İşi tamamla', style: dialogContext.textTheme.titleMedium),
        content: Text(
          hasOpenSession
              ? 'Çalışanın mesaisi hâlâ açık. İşi şimdi tamamlarsan '
                    'emanetteki ücret ödemeye geçer ve bu geri alınamaz.'
              : 'Emanetteki ücret ödemeye geçer ve bu geri alınamaz. '
                    'İşin bittiğinden emin misin?',
          style: dialogContext.textTheme.bodyMedium?.copyWith(
            color: dialogContext.textSecondary,
            height: _multilineHeight,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Tamamla'),
          ),
        ],
      ),
    );
  }

  /// Aktif ilanda onaylananlar ve bekleyenler, kapanmışta işi alan kişi.
  /// Başvurular gelmediyse yükleme gösteriliyor, "henüz başvuru yok" değil.
  /// Onaylananlar üstte: kabul ilanı kapatmıyor.
  List<Widget> _peopleSection(
    BJobPost? post, {
    required bool isActive,
    required String? jobsError,
    required bool jobsLoading,
    required bool jobsHaveLoaded,
  }) {
    final sectionTitle = isActive ? 'Başvuranlar' : 'Yapan Kişi';
    if (post == null) {
      // Başkasının bireysel ilanı: sunucu başvuruları vermez, bölüm çizilmez.
      final settled = jobsError == null && !jobsLoading && jobsHaveLoaded;
      if (settled) return const [];

      return [
        _sectionTitle(context, sectionTitle),
        const SizedBox(height: AppSizes.space),
        if (jobsError != null)
          _applicantsErrorPanel(jobsError)
        else
          const Center(child: CircularProgressIndicator()),
      ];
    }

    final errorMessage = post.applicantsError;
    if (!post.applicantsLoaded && errorMessage == null) {
      return [
        _sectionTitle(context, sectionTitle),
        const SizedBox(height: AppSizes.space),
        const Center(child: CircularProgressIndicator()),
      ];
    }

    if (!post.applicantsLoaded) {
      return [
        _sectionTitle(context, sectionTitle),
        const SizedBox(height: AppSizes.space),
        _applicantsErrorPanel(errorMessage!),
      ];
    }

    if (!isActive) {
      return [
        _sectionTitle(context, sectionTitle),
        const SizedBox(height: AppSizes.space),
        if (errorMessage != null) ...[
          _applicantsErrorPanel(errorMessage),
          const SizedBox(height: AppSizes.space),
        ],
        if (post.worker != null || errorMessage == null)
          _workerSection(context, post.worker),
      ];
    }

    final accepted = post.acceptedApplicants;
    // Geri çekilenler de listede; kartları var, kabul/ret yok.
    final unanswered = post.unansweredApplicants;

    return [
      if (errorMessage != null) ...[
        _applicantsErrorPanel(errorMessage),
        const SizedBox(height: AppSizes.spaceLarge),
      ],
      if (accepted.isNotEmpty) ...[
        _sectionTitle(context, "Onaylananlar (${accepted.length})"),
        const SizedBox(height: AppSizes.space),
        for (final applicant in accepted)
          _applicantCard(context, applicant, isAccepted: true),
        const SizedBox(height: AppSizes.spaceLarge),
      ],
      if (unanswered.isNotEmpty || errorMessage == null) ...[
        _sectionTitle(context, "Başvuranlar (${unanswered.length})"),
        const SizedBox(height: AppSizes.space),
        _applicantsList(
          context,
          unanswered,
          hasAccepted: accepted.isNotEmpty,
          canRespond: errorMessage == null && !post.applicantsLoading,
        ),
      ],
    ];
  }

  Widget _applicantsErrorPanel(String message) {
    return Container(
      width: double.infinity,
      padding: AppPadding.card,
      decoration: _panelDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: context.textTheme.bodyMedium),
          const SizedBox(height: AppSizes.spaceSmall),
          OutlinedButton(
            key: const ValueKey('applicants-retry'),
            onPressed: _viewModel.retryApplicants,
            child: const Text('Tekrar Dene'),
          ),
        ],
      ),
    );
  }

  Widget _errorState(String message) {
    return Center(
      child: Padding(
        padding: AppPadding.primaryAll,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppIcon(
              AppIcons.alert,
              size: AppSizes.iconLarge,
              color: context.textTertiary,
            ),
            const SizedBox(height: AppSizes.space),
            Text(
              message,
              textAlign: TextAlign.center,
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.textSecondary,
              ),
            ),
            const SizedBox(height: AppSizes.spaceMedium),
            OutlinedButton(
              onPressed: _viewModel.loadDetail,
              child: const Text('Tekrar Dene'),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------- İlan kartı

  Widget _jobInfoCard(
    BuildContext context,
    JobDetail job, {
    required bool isActive,
  }) {
    return Container(
      width: double.infinity,
      margin: AppPadding.primaryHorizontal,
      padding: AppPadding.sheet,
      decoration: BoxDecoration(
        color: context.accentColor.withValues(alpha: 0.08),
        borderRadius: AppRadius.secondaryCircular,
        border: Border.all(color: context.accentColor.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSizes.spaceSmall,
            runSpacing: AppSizes.spaceSmall,
            children: [
              _categoryBadge(context, job),
              _statusBadge(context, job.status),
              _typeBadge(context, job),
            ],
          ),
          const SizedBox(height: AppSizes.spaceMedium),
          Text(
            job.title,
            style: context.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSizes.spaceTiny),
          Text(job.subtitle, style: context.textTheme.bodyMedium),
          const SizedBox(height: AppSizes.spaceMedium),
          _priceAndLocationRow(context, job),
        ],
      ),
    );
  }

  Widget _badge(
    BuildContext context, {
    required Color color,
    required Widget child,
  }) {
    return Container(
      padding: AppPadding.badge,
      decoration: BoxDecoration(
        color: color.withValues(alpha: _tintAlpha),
        borderRadius: AppRadius.smallCircular,
      ),
      child: child,
    );
  }

  Widget _categoryBadge(BuildContext context, JobDetail job) {
    return _badge(
      context,
      color: job.category.color,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(
            job.category.icon,
            size: AppSizes.iconSmall,
            color: job.category.color,
          ),
          const SizedBox(width: AppSizes.spaceTiny),
          Text(
            job.category.displayName,
            style: context.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: job.category.color,
            ),
          ),
        ],
      ),
    );
  }

  /// Gerçek durum: kapanmışla iptal edilmiş aynı şey değil.
  Widget _statusBadge(BuildContext context, JobStatus status) {
    final isLive = status == JobStatus.open;
    final color = switch (status) {
      JobStatus.open => AppColors.success,
      JobStatus.cancelled => AppColors.danger,
      _ => context.textTertiary,
    };

    return _labelBadge(
      context,
      label: status.displayName,
      tint: color,
      textColor: isLive ? color : context.textSecondary,
    );
  }

  /// İlan ve başvuru rozetlerinin ortak biçimi.
  Widget _labelBadge(
    BuildContext context, {
    required String label,
    required Color tint,
    required Color textColor,
  }) {
    return _badge(
      context,
      color: tint,
      child: Text(
        label,
        style: context.textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );
  }

  Widget _typeBadge(BuildContext context, JobDetail job) {
    return _badge(
      context,
      color: AppColors.info,
      child: Text(
        job.type.displayName,
        style: context.textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: AppColors.info,
        ),
      ),
    );
  }

  Widget _priceAndLocationRow(BuildContext context, JobDetail job) {
    return Row(
      children: [
        Icon(
          Icons.monetization_on_outlined,
          size: AppSizes.iconSmall,
          color: context.accentColor,
        ),
        const SizedBox(width: AppSizes.spaceTiny),
        Text(
          '₺${job.price.toStringAsFixed(0)}',
          style: context.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: context.accentColor,
          ),
        ),
        const SizedBox(width: AppSizes.spaceLarge),
        Icon(
          Icons.location_on_outlined,
          size: AppSizes.iconSmall,
          color: context.textSecondary,
        ),
        const SizedBox(width: AppSizes.spaceTiny),
        Expanded(
          child: Text(
            job.addressLabel ?? '—',
            style: context.textTheme.bodyMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- Detaylar

  Widget _detailsCard(BuildContext context, JobDetail job) {
    final start = job.startDateTime;
    final end = job.endDateTime;

    return Container(
      width: double.infinity,
      padding: AppPadding.primaryAll,
      decoration: _panelDecoration(context),
      child: Column(
        children: [
          if (start != null)
            _detailRow(
              context,
              AppIcons.calendar,
              'Başlangıç',
              start.asShortDateTime,
            ),
          if (end != null)
            _detailRow(context, AppIcons.clock, 'Bitiş', end.asShortDateTime),
          _detailRow(
            context,
            AppIcons.moneyBag,
            'Ücret Tipi',
            job.salaryType.displayName,
          ),
          if (job.sector != null)
            _detailRow(context, AppIcons.building, 'Sektör', job.sector!),
          if (job.position != null)
            _detailRow(context, AppIcons.user, 'Pozisyon', job.position!),
          if (job.duties != null)
            _detailRow(context, AppIcons.task, 'Görevler', job.duties!),
          if (job.dressCode != null)
            _detailRow(context, AppIcons.dress, 'Kıyafet', job.dressCode!),
          if (job.minAge != null || job.maxAge != null)
            _detailRow(
              context,
              AppIcons.userMultiple,
              'Yaş Aralığı',
              '${job.minAge ?? '-'} - ${job.maxAge ?? '-'} yaş',
            ),
          _detailRow(
            context,
            AppIcons.work,
            'Deneyim',
            job.experienceRequired ? 'Gerekli' : 'Gerekli Değil',
          ),
          _detailRow(
            context,
            AppIcons.shield,
            'Sigorta',
            job.insuranceRequired ? 'Gerekli' : 'Gerekli Değil',
          ),
        ],
      ),
    );
  }

  Widget _detailRow(
    BuildContext context,
    AppIconData icon,
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.space),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(icon, size: AppSizes.iconSmall, color: context.accentColor),
          const SizedBox(width: AppSizes.space),
          SizedBox(
            width: _detailLabelWidth,
            child: Text(
              label,
              style: context.textTheme.bodySmall?.copyWith(
                color: context.textTertiary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: context.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w500,
                color: context.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- Başvuranlar

  /// Yukarıda onaylı aday varken boş durum "henüz başvuru yok" demez.
  Widget _applicantsList(
    BuildContext context,
    List<JobApplicant> applicants, {
    bool hasAccepted = false,
    bool canRespond = true,
  }) {
    if (applicants.isEmpty) {
      return _emptyPanel(
        context,
        icon: AppIcons.userMultiple,
        title: hasAccepted ? 'Bekleyen başvuru yok' : 'Henüz başvuru yok',
        subtitle: hasAccepted
            ? 'Yeni başvurular geldiğinde burada görünecek'
            : 'Başvurular geldiğinde burada görünecek',
      );
    }

    return Column(
      children: [
        for (final applicant in applicants)
          _applicantCard(context, applicant, canRespond: canRespond),
      ],
    );
  }

  /// Aday kartı; [isAccepted] iken kabul/ret yerine yeşil rozet.
  Widget _applicantCard(
    BuildContext context,
    JobApplicant applicant, {
    bool isAccepted = false,
    bool canRespond = true,
  }) {
    final jobTitle = applicant.jobTitle;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSizes.space),
      padding: AppPadding.primaryAll,
      decoration: BoxDecoration(
        color: context.backgroundColor,
        borderRadius: AppRadius.innerCircular,
        border: Border.all(color: context.dividerColor),
        boxShadow: [
          BoxShadow(
            color: AppColors.barShadow,
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () =>
                context.push(BusinessRoutes.userProfile, extra: applicant),
            child: Row(
              children: [
                ProfileAvatar(
                  imageUrl: applicant.profilePictureUrl,
                  size: _applicantAvatar,
                ),
                const SizedBox(width: AppSizes.space),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        applicant.fullName,
                        style: context.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (jobTitle != null)
                        Text(jobTitle, style: context.textTheme.bodySmall),
                    ],
                  ),
                ),
                BTalentPoolButton(
                  worker: applicant.user,
                  iconSize: AppSizes.iconSmall,
                ),
                _applicantDates(context, applicant),
              ],
            ),
          ),
          if (applicant.hasCv) ...[
            const SizedBox(height: AppSizes.spaceSmall),
            _applicantCvLink(context, applicant),
          ],
          if (applicant.notes != null && applicant.notes!.isNotEmpty) ...[
            const SizedBox(height: AppSizes.space),
            Container(
              width: double.infinity,
              padding: AppPadding.card,
              decoration: BoxDecoration(
                color: context.tileColor,
                borderRadius: AppRadius.smallCircular,
              ),
              child: Text(
                applicant.notes!,
                style: context.textTheme.bodySmall?.copyWith(
                  color: context.textSecondary,
                  height: 1.4,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ],
          ..._applicantMessaging(context, applicant),
          if (isAccepted)
            _badge(
              context,
              color: AppColors.success,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon(
                    AppIcons.checkCircle,
                    size: AppSizes.iconSmall,
                    color: AppColors.successStrong,
                  ),
                  const SizedBox(width: AppSizes.spaceTiny),
                  Text(
                    'Onaylandı',
                    style: context.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.successStrong,
                    ),
                  ),
                ],
              ),
            )
          // Butonlar durumuna bakıyor: geri çekilmişe basmak `409` getirirdi.
          else if (applicant.isPending)
            _applicantActions(context, applicant, enabled: canRespond)
          else
            _applicationStatusBadge(context, applicant.status),
        ],
      ),
    );
  }

  /// Başvuru ve (varsa) yanıt anı.
  Widget _applicantDates(BuildContext context, JobApplicant applicant) {
    final answeredAt = applicant.answeredDateTime;
    final style = context.textTheme.labelMedium?.copyWith(
      color: context.textTertiary,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(applicant.applicationDateTime?.asShortDate ?? '', style: style),
        if (answeredAt != null)
          Text(
            '${applicant.status == ApplicationStatus.accepted ? 'Kabul' : 'Yanıt'}: '
            '${answeredAt.toLocal().asShortDate}',
            key: ValueKey('applicant-answered-${applicant.id}'),
            style: style,
          ),
      ],
    );
  }

  /// Sunucu sahipliği doğrulayıp kısa ömürlü adrese yönlendiriyor; harici
  /// tarayıcıda açılır.
  Widget _applicantCvLink(BuildContext context, JobApplicant applicant) {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        key: ValueKey('applicant-cv-${applicant.id}'),
        onPressed: () => _openCv(applicant),
        style: TextButton.styleFrom(
          padding: AppPadding.badge,
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: const AppIcon(AppIcons.fileText, size: AppSizes.iconSmall),
        label: const Text('Özgeçmişi Görüntüle'),
      ),
    );
  }

  /// Adayla mesajlaşma ya da yerine açıklama. **Atama yoksa hiçbir şey**:
  /// reddedilen ya da bekleyen adayla mesajlaşma yolu yok ve "ödeyince açılır"
  /// yanlış vaat olurdu. Atama listesi yüklenirken de çizilmez, yanlış izlenim
  /// bırakmasın.
  List<Widget> _applicantMessaging(
    BuildContext context,
    JobApplicant applicant,
  ) {
    if (_viewModel.isAssignmentLoading && !_viewModel.hasLoadedAssignments) {
      return const [];
    }

    final assignment = _viewModel.assignmentOf(applicant);
    if (assignment == null) return const [];

    final messaging = assignment.messaging;
    final note = messaging.noteFor(asEmployer: true);

    if (note == null) {
      return [
        const SizedBox(height: AppSizes.space),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            key: ValueKey('applicant-chat-${applicant.user.id}'),
            onPressed: _viewModel.openingChatUserId != null
                ? null
                : () => _openChat(applicant),
            icon: _viewModel.openingChatUserId == applicant.user.id
                ? const SizedBox.square(
                    dimension: AppSizes.iconSmall,
                    child: CircularProgressIndicator(
                      strokeWidth: _spinnerStroke,
                    ),
                  )
                : const AppIcon(AppIcons.chat, size: AppSizes.iconSmall),
            label: const Text('Mesaj Gönder'),
          ),
        ),
        const SizedBox(height: AppSizes.spaceSmall),
      ];
    }

    final canPay = messaging.needsPayment && assignment.needsEmployerPayment;

    return [
      const SizedBox(height: AppSizes.space),
      MessagingGateNote(
        key: ValueKey('applicant-chat-note-${applicant.user.id}'),
        message: note,
        action: canPay
            ? TextButton(
                key: ValueKey('applicant-pay-${applicant.user.id}'),
                onPressed: _viewModel.isStartingPayment
                    ? null
                    : () => _openPaymentFor(assignment),
                child: const Text('Ödemeye Git'),
              )
            : null,
      ),
      const SizedBox(height: AppSizes.spaceSmall),
    ];
  }

  /// Kabulün yeşili yalnız kabule ait; ret ve geri çekme nötr.
  Widget _applicationStatusBadge(
    BuildContext context,
    ApplicationStatus status,
  ) {
    return _labelBadge(
      context,
      label: status.displayName,
      tint: context.textTertiary,
      textColor: context.textSecondary,
    );
  }

  Widget _applicantActions(
    BuildContext context,
    JobApplicant applicant, {
    required bool enabled,
  }) {
    const padding = EdgeInsets.symmetric(vertical: AppSizes.spaceSmall);
    const shape = RoundedRectangleBorder(borderRadius: AppRadius.smallCircular);

    // Aynı başvuru iki kez yanıtlanırsa `400`.
    final isBusy = !enabled || _viewModel.respondingApplicationId != null;

    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: isBusy ? null : () => _reject(applicant),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              side: const BorderSide(color: AppColors.danger),
              shape: shape,
              padding: padding,
              textStyle: context.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Text('Reddet'),
          ),
        ),
        const SizedBox(width: AppSizes.space),
        Expanded(
          child: ElevatedButton(
            onPressed: isBusy ? null : () => _approve(applicant),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.accentColor,
              foregroundColor: context.onAccentColor,
              elevation: 0,
              shape: shape,
              padding: padding,
              textStyle: context.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Text('Onayla'),
          ),
        ),
      ],
    );
  }

  /// Gerekçe isteğe bağlı; backend zorunlu tutmuyor.
  Future<String?> _askRejectionReason(JobApplicant applicant) {
    final controller = TextEditingController();

    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.secondaryCircular,
        ),
        title: Text(
          'Başvuruyu reddet',
          style: dialogContext.textTheme.titleMedium,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${applicant.fullName} adlı adayın başvurusu reddedilecek.',
              style: dialogContext.textTheme.bodyMedium?.copyWith(
                color: dialogContext.textSecondary,
              ),
            ),
            const SizedBox(height: AppSizes.spaceMedium),
            MyTextfield(
              labelText: 'Gerekçe (isteğe bağlı)',
              controller: controller,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Reddet'),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------- Geçmiş işler: yapan kişi

  Widget _workerSection(BuildContext context, JobApplicant? worker) {
    if (worker == null) {
      return _emptyPanel(
        context,
        icon: AppIcons.user,
        title: 'Yapan kişi bilgisi yok',
      );
    }

    final jobTitle = worker.jobTitle;

    return GestureDetector(
      onTap: () => context.push(BusinessRoutes.userProfile, extra: worker),
      child: Container(
        padding: AppPadding.primaryAll,
        decoration: BoxDecoration(
          color: context.accentColor.withValues(alpha: 0.06),
          borderRadius: AppRadius.innerCircular,
          border: Border.all(color: context.accentColor.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            ProfileAvatar(
              imageUrl: worker.profilePictureUrl,
              size: _workerAvatar,
            ),
            const SizedBox(width: AppSizes.spaceMedium),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(worker.fullName, style: context.textTheme.titleSmall),
                  if (jobTitle != null) ...[
                    const SizedBox(height: AppSizes.smallGap),
                    Text(jobTitle, style: context.textTheme.bodySmall),
                  ],
                  const SizedBox(height: AppSizes.spaceTiny),
                  _badge(
                    context,
                    color: AppColors.success,
                    child: Text(
                      'Başvurusu Kabul Edildi',
                      style: context.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.successStrong,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: context.accentColor,
              size: AppSizes.icon,
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------------- Ortak parçalar

  BoxDecoration _panelDecoration(BuildContext context) => BoxDecoration(
    color: context.tileColor,
    borderRadius: AppRadius.innerCircular,
  );

  Widget _emptyPanel(
    BuildContext context, {
    required AppIconData icon,
    required String title,
    String? subtitle,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSizes.spaceXLarge),
      decoration: _panelDecoration(context),
      child: Column(
        children: [
          AppIcon(icon, size: AppSizes.iconLarge, color: context.dividerColor),
          const SizedBox(height: AppSizes.space),
          Text(
            title,
            style: context.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w500,
              color: context.textTertiary,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppSizes.spaceTiny),
            Text(
              subtitle,
              style: context.textTheme.bodySmall?.copyWith(
                color: context.textTertiary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) =>
      Text(title, style: context.textTheme.titleMedium);
}
