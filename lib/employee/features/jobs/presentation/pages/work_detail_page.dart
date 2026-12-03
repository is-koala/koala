import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/core/directions_links.dart';
import 'package:koala/employee/core/widgets/employer_type_badge.dart';
import 'package:koala/employee/core/widgets/job_detail_bottom_sheet.dart';
import 'package:koala/employee/core/widgets/job_location_card.dart';
import 'package:koala/employee/features/chat/models/chat_participant.dart';
import 'package:koala/employee/features/home/models/job.dart';
import 'package:koala/employee/features/home/models/job_start_on.dart';
import 'package:koala/employee/features/jobs/models/assignment.dart';
import 'package:koala/employee/features/jobs/models/my_job.dart';
import 'package:koala/employee/features/jobs/models/review.dart';
import 'package:koala/employee/features/jobs/models/timesheet_event.dart';
import 'package:koala/employee/features/jobs/models/work_timeline.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/work_actions.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/work_detail_viewmodel.dart';
import 'package:koala/employee/features/jobs/presentation/widgets/work_actions_view.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/employee/features/jobs/presentation/widgets/cancellation_card.dart';
import 'package:koala/employee/features/jobs/presentation/widgets/employer_card.dart';
import 'package:koala/employee/features/jobs/presentation/widgets/review_state_row.dart';
import 'package:koala/employee/features/jobs/presentation/widgets/seat_picker_sheet.dart';
import 'package:koala/employee/features/jobs/presentation/widgets/timesheet_queue_status.dart';
import 'package:koala/employee/features/jobs/presentation/widgets/work_transport_card.dart';
import 'package:koala/employee/features/jobs/presentation/widgets/work_timeline_view.dart';
import 'package:koala/employee/features/profile/models/public_profile_args.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/extensions/date_extensions.dart';
import 'package:koala/product/features/dispute/dispute_routes.dart';
import 'package:koala/product/features/dispute/presentation/widgets/dispute_summary_card.dart';
import 'package:koala/product/features/transport/models/transport_plan.dart';
import 'package:koala/product/formatters/turkish_money_formatter.dart';
import 'package:koala/product/router/employee_routes.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/messaging_gate_note.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/option_sheet.dart';
import 'package:url_launcher/url_launcher.dart';

enum _WorkMenuAction { cancel, dispute, withdraw }

/// Rotanın `extra`'sı: kayıt + açılış bağlamı. `SEAT_DROPPED` push'u ulaşım
/// kartını "yeniden seçin" hâlinde açtırır (#197).
class WorkDetailArgs {
  const WorkDetailArgs({required this.job, this.seatDropped = false});

  final MyJob job;

  final bool seatDropped;

  /// Başka türse rota eskisi gibi fırlatır.
  static WorkDetailArgs fromExtra(Object? extra) => switch (extra) {
    final WorkDetailArgs args => args,
    _ => WorkDetailArgs(job: extra as MyJob),
  };
}

/// Başvurunun ya da atamanın detay sayfası (#177): açık adres, işveren, kazanç,
/// ödeme, çizelge, iptal ve satırdaki eylemlerin aynısı ([WorkActions]).
class WorkDetailPage extends StatefulWidget {
  const WorkDetailPage({
    super.key,
    required this.viewModel,
    this.openExternalUrl,
    this.seatDropped = false,
  });

  final WorkDetailViewModel viewModel;

  final bool seatDropped;

  /// Testler hangi adresin açıldığını ölçüyor; verilmezse `url_launcher`.
  final Future<bool> Function(Uri url)? openExternalUrl;

  @override
  State<WorkDetailPage> createState() => _WorkDetailPageState();
}

class _WorkDetailPageState extends State<WorkDetailPage>
    with WorkActionsView<WorkDetailPage> {
  static const double _spinnerStroke = 2;

  /// Çalışana snapshot gelmiyor ve ücret birim taşımıyor; uygulama yalnız TRY.
  static const String _defaultCurrency = 'TRY';

  WorkDetailViewModel get _viewModel => widget.viewModel;

  MyJob get job => _viewModel.job;

  @override
  WorkActions get workActions => _viewModel.actions;

  @override
  void initState() {
    super.initState();
    _viewModel.addListener(_onViewModelChanged);
    _viewModel.load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(startWorkActions());
      unawaited(_viewModel.startBoardingQueue());
    });
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onViewModelChanged);
    stopWorkActions();
    super.dispose();
  }

  void _onViewModelChanged() {
    final failure = _viewModel.takeRefreshFailure();
    if (failure != null && mounted) AppToast.error(context, failure.message);
  }

  /// Dönünce özet tazelenir; karar verilmiş olabilir.
  Future<void> openDisputeScreen() async {
    final assignmentId = job.assignmentId;
    if (assignmentId == null) return;

    await context.push(DisputeRoutes.location(assignmentId));
    if (!mounted) return;
    unawaited(_viewModel.reloadRecords());
  }

  Future<void> openBoardingScan(ShuttleDirection direction) async {
    final assignmentId = job.assignmentId;
    if (assignmentId == null) return;
    await context.push<bool>(
      EmployeeRoutes.boardingScanLocation(
        assignmentId: assignmentId,
        direction: direction.code,
        shuttleId: _viewModel.transport?.seatFor(direction)?.shuttleId,
      ),
    );
    if (mounted) await _viewModel.reloadTransport();
  }

  Future<void> openMyBoardingQr(ShuttleDirection direction) async {
    final assignmentId = job.assignmentId;
    if (assignmentId == null) return;
    await context.push<void>(
      EmployeeRoutes.boardingQrLocation(assignmentId, direction.code),
    );
    if (mounted) await _viewModel.reloadTransport();
  }

  /// Yön için koltuk seçtirir; hata sunucunun mesajıyla gösterilir.
  Future<void> selectSeat(ShuttleDirection direction) async {
    final current = _viewModel.transport;
    if (current == null || _viewModel.seatBusyDirection != null) return;

    final choice = await SeatPickerSheet.show(
      context,
      direction: direction,
      shuttles: current.shuttlesFor(direction),
      selected: current.seatFor(direction),
    );
    if (choice == null || !mounted) return;

    final result = await _viewModel.selectSeat(
      direction,
      shuttleId: choice.shuttleId,
      stopId: choice.stopId,
    );
    if (result == null || !mounted) return;
    switch (result) {
      case Ok():
        AppToast.success(context, 'Koltuk seçiminiz kaydedildi.');
      case Failure(:final error):
        AppToast.error(context, error.message);
    }
  }

  Future<void> callDriver(String phone) async {
    final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    final opened = await _openExternal(Uri(scheme: 'tel', path: digits));
    if (!mounted || opened) return;
    AppToast.error(context, 'Arama başlatılamadı');
  }

  /// iOS'ta Apple / Google Haritalar seçtirilir, Google yoksa evrensel
  /// bağlantı; Android'de doğrudan evrensel bağlantı. Kullanıcının konumu
  /// bağlantıda yok.
  Future<void> openDirections(DirectionsTarget target) async {
    final Uri primary;
    Uri? fallback;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final app = await OptionSheet.show<DirectionsApp>(
        context,
        title: 'Yol tarifini nerede açalım?',
        options: DirectionsApp.values,
        labelOf: (app) => app.label,
        iconOf: (_) => AppIcons.route,
      );
      if (app == null || !mounted) return;
      switch (app) {
        case DirectionsApp.apple:
          primary = DirectionsLinks.appleMaps(target);
        case DirectionsApp.google:
          primary = DirectionsLinks.googleMapsApp(target);
          fallback = DirectionsLinks.googleMapsWeb(target);
      }
    } else {
      primary = DirectionsLinks.googleMapsWeb(target);
    }

    var opened = await _openExternal(primary);
    if (!opened && fallback != null) opened = await _openExternal(fallback);
    if (!mounted || opened) return;
    AppToast.error(context, 'Harita uygulaması açılamadı');
  }

  /// Android'de işleyicisi olmayan şema `PlatformException` fırlatabilir; o da
  /// "açılamadı" sayılır.
  Future<bool> _openExternal(Uri url) async {
    final open =
        widget.openExternalUrl ??
        (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
    try {
      return await open(url);
    } on PlatformException {
      return false;
    }
  }

  VoidCallback? get openCompany {
    final companyId = _viewModel.companyId;
    if (companyId == null) return null;
    return () => context.push('/company-detail', extra: companyId);
  }

  /// Yalnız bireysel ilanda (#182).
  VoidCallback? get openEmployerProfile {
    final person = _viewModel.individualEmployer;
    if (person == null || person.id.isEmpty) return null;
    return () => context.push(
      EmployeeRoutes.publicProfile(person.id),
      extra: PublicProfileArgs(
        userId: person.id,
        name: person.fullName.isEmpty ? null : person.fullName,
        imageUrl: person.profilePictureUrl,
        role: ChatParticipantRole.employer,
      ),
    );
  }

  Future<void> withdraw() async {
    final withdrawn = await withdrawApplication(job);
    if (withdrawn && mounted) _viewModel.onWithdrawn();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => _page(),
    );
  }

  Widget _page() {
    final entries = WorkTimeline.build(
      job,
      sessions: _viewModel.sessions,
      cancellation: _viewModel.cancellation,
    );
    final cancellationRecord =
        _viewModel.cancellation ?? job.assignment?.cancellation;

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: MyAppbar(title: 'İş Detayı', actions: [?_menu()]),
      body: RefreshIndicator(
        onRefresh: _viewModel.refreshWork,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: AppPadding.primaryAll,
          children: [
            if (_viewModel.detailError != null) ...[
              _detailErrorStrip(),
              const SizedBox(height: AppSizes.space),
            ],
            _headerCard(),
            const SizedBox(height: AppSizes.space),
            _employerCard(),
            const SizedBox(height: AppSizes.space),
            _addressCard(),
            if (_viewModel.transport != null) ...[
              const SizedBox(height: AppSizes.space),
              _transportCard(_viewModel.transport!),
            ],
            if (job.paymentStatus != null) ...[
              const SizedBox(height: AppSizes.space),
              _paymentCard(),
            ],
            if (entries.isNotEmpty) ...[
              const SizedBox(height: AppSizes.space),
              _card(
                title: 'Zaman Çizelgesi',
                child: WorkTimelineView(entries: entries),
              ),
            ],
            if (cancellationRecord != null) ...[
              const SizedBox(height: AppSizes.space),
              CancellationCard(cancellation: cancellationRecord),
            ],
            if (_viewModel.disputes.isNotEmpty) ...[
              const SizedBox(height: AppSizes.space),
              DisputeSummaryCard(
                dispute: _viewModel.disputes.first,
                onOpen: openDisputeScreen,
              ),
            ],
            if (_canReview) ...[
              const SizedBox(height: AppSizes.space),
              _reviewCard(),
            ],
            if (job.offersChat) ...[
              const SizedBox(height: AppSizes.space),
              _messageCard(),
            ],
            ..._queueStatus(),
            SizedBox(height: context.padding.bottom + AppSizes.spaceLarge),
          ],
        ),
      ),
      bottomNavigationBar: _actionBar(),
    );
  }

  // ------------------------------------------------------------- Üst menü

  /// Koşullar [MyJob]'da; İşlerim menüsüyle aynı.
  Widget? _menu() {
    final canCancel = job.canCancel;
    final canDispute = job.canDispute;
    final canWithdraw = job.canWithdraw;
    if (!canCancel && !canDispute && !canWithdraw) return null;

    final busy =
        workActions.assignmentActionId != null ||
        _viewModel.refreshing ||
        workActions.withdrawing;

    return PopupMenuButton<_WorkMenuAction>(
      key: const ValueKey('work-detail-menu'),
      enabled: !busy,
      icon: AppIcon(AppIcons.more, color: context.textPrimary),
      onSelected: (action) => switch (action) {
        _WorkMenuAction.cancel => cancelAssignment(job),
        _WorkMenuAction.dispute => openDispute(job),
        _WorkMenuAction.withdraw => withdraw(),
      },
      itemBuilder: (_) => [
        if (canCancel)
          const PopupMenuItem(
            value: _WorkMenuAction.cancel,
            child: Text('İşi İptal Et'),
          ),
        if (canDispute)
          const PopupMenuItem(
            value: _WorkMenuAction.dispute,
            child: Text('Sorun Bildir'),
          ),
        if (canWithdraw)
          const PopupMenuItem(
            value: _WorkMenuAction.withdraw,
            child: Text('Başvurumu Geri Çek'),
          ),
      ],
    );
  }

  // ------------------------------------------------------------- Kartlar

  Widget _card({required String title, required Widget child}) {
    return Container(
      padding: AppPadding.primaryAll,
      decoration: BoxDecoration(
        color: context.tileColor,
        borderRadius: AppRadius.innerCircular,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: context.textTheme.titleSmall),
          const SizedBox(height: AppSizes.space),
          child,
        ],
      ),
    );
  }

  Widget _detailErrorStrip() {
    return Container(
      padding: AppPadding.card,
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: AppColors.surfaceTintAlpha),
        borderRadius: AppRadius.innerCircular,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'İlan bilgileri alınamadı: ${_viewModel.detailError}',
              style: context.textTheme.bodySmall?.copyWith(
                color: context.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: AppSizes.spaceSmall),
          TextButton(
            onPressed: _viewModel.retryDetail,
            child: const Text('Tekrar dene'),
          ),
        ],
      ),
    );
  }

  Widget _headerCard() {
    final summary = _viewModel.summaryJob;
    final description = _viewModel.detail?.description ?? job.description;

    return Container(
      padding: AppPadding.primaryAll,
      decoration: BoxDecoration(
        color: context.tileColor,
        borderRadius: AppRadius.innerCircular,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _statusChip(),
              const Spacer(),
              EmployerTypeBadge(type: job.employerType),
            ],
          ),
          const SizedBox(height: AppSizes.spaceSmall),
          Text(
            job.status.description,
            style: context.textTheme.labelMedium?.copyWith(
              color: context.textSecondary,
            ),
          ),
          const SizedBox(height: AppSizes.space),
          Text(
            job.title,
            style: context.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (summary != null) ...[
            const SizedBox(height: AppSizes.spaceTiny),
            Row(
              children: [
                AppIcon(
                  summary.category.icon,
                  size: AppSizes.iconSmall,
                  color: summary.category.color,
                ),
                const SizedBox(width: AppSizes.spaceTiny),
                Text(
                  '${summary.category.displayName} · '
                  '${summary.type.displayName}',
                  style: context.textTheme.labelMedium?.copyWith(
                    color: context.textSecondary,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSizes.space),
          _dateLine(summary),
          const SizedBox(height: AppSizes.space),
          _priceBlock(),
          if (description.isNotEmpty) ...[
            const SizedBox(height: AppSizes.space),
            Text(
              description,
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.textSecondary,
              ),
            ),
          ],
          if (summary != null) ...[
            const SizedBox(height: AppSizes.spaceSmall),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const ValueKey('work-detail-open-job'),
                onPressed: () => JobDetailBottomSheet.show(context, summary),
                icon: AppIcon(
                  AppIcons.fileText,
                  size: AppSizes.iconSmall,
                  color: context.accentColor,
                ),
                label: const Text('İlanı görüntüle'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusChip() {
    final color = _statusColor(job.status);

    return Container(
      padding: AppPadding.badge,
      decoration: BoxDecoration(
        color: color.withValues(alpha: AppColors.surfaceTintAlpha),
        borderRadius: AppRadius.stadiumCircular,
        border: Border.all(color: color),
      ),
      child: Text(
        job.status.displayName,
        style: context.textTheme.labelMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Color _statusColor(MyJobStatus status) => switch (status) {
    MyJobStatus.pending => AppColors.pending,
    MyJobStatus.awaitingApproval => AppColors.info,
    MyJobStatus.approved => context.accentColor,
    MyJobStatus.inProgress => AppColors.progress,
    MyJobStatus.completed => AppColors.warning,
    MyJobStatus.past => AppColors.successStrong,
    MyJobStatus.rejected ||
    MyJobStatus.applicationRejected ||
    MyJobStatus.cancelled => AppColors.danger,
    MyJobStatus.withdrawn || MyJobStatus.unknown => context.textTertiary,
  };

  Widget _dateLine(Job? summary) {
    final start = summary?.startDateTime;
    final end = summary?.endDateTime;
    final String label;
    if (start != null && end != null) {
      label = start.day == end.day && start.month == end.month
          ? '${start.asShortDate} · ${start.asShortTime} – ${end.asShortTime}'
          : '${start.asShortDateTime} – ${end.asShortDateTime}';
    } else if (start != null) {
      label = start.asShortDateTime;
    } else {
      label = job.date.isEmpty ? 'Tarih belirtilmemiş' : job.date;
    }

    return Row(
      children: [
        AppIcon(
          AppIcons.calendar,
          size: AppSizes.iconSmall,
          color: context.accentColor,
        ),
        const SizedBox(width: AppSizes.spaceSmall),
        Expanded(child: Text(label, style: context.textTheme.bodyMedium)),
      ],
    );
  }

  /// Atamada çalışanın kazancı, başvuruda ilan ücreti. Hizmet bedeli ve işveren
  /// toplamı bu kabukta hiçbir koşulda çizilmez (`worker_fee_guard_test`).
  Widget _priceBlock() {
    final payoutLabel = TurkishMoneyFormatter.format(
      job.price.toStringAsFixed(2),
      _defaultCurrency,
    );

    return Row(
      key: const ValueKey('work-detail-price'),
      children: [
        AppIcon(
          AppIcons.moneyBag,
          size: AppSizes.iconSmall,
          color: context.accentColor,
        ),
        const SizedBox(width: AppSizes.spaceSmall),
        Text(
          job.assignment == null ? 'İlan ücreti' : 'Kazancınız',
          style: context.textTheme.bodyMedium,
        ),
        const Spacer(),
        Text(
          payoutLabel,
          style: context.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: context.accentColor,
          ),
        ),
      ],
    );
  }

  /// Şirket ilanında ad + logo + şirket, bireyselde ad + fotoğraf + profil.
  /// Kaynak: atama, sonra ilan detayı, sonra özet.
  Widget _employerCard() {
    final assignment = job.assignment;
    final isCompany = job.employerType == JobEmployerType.company;

    final String? name;
    final String? imageUrl;
    if (isCompany) {
      name =
          assignment?.company?.name ??
          _viewModel.detail?.company?.name ??
          job.company;
      imageUrl =
          assignment?.company?.logoUrl ??
          _viewModel.detail?.company?.logoUrl ??
          _viewModel.summaryJob?.companyLogoUrl;
    } else {
      final person = _viewModel.individualEmployer;
      final fullName = person?.fullName;
      name = fullName == null || fullName.isEmpty ? null : fullName;
      imageUrl = person?.profilePictureUrl;
    }

    return EmployerCard(
      employerType: job.employerType,
      name: name,
      imageUrl: imageUrl,
      onOpenCompany: isCompany ? openCompany : null,
      onOpenProfile: isCompany ? null : openEmployerProfile,
    );
  }

  /// Adres: `EXACT` ise açık adres ve tarif, değilse ilçe/il. Kesinliğe detay
  /// karar verir; bilinmiyorsa yaklaşık. Yaklaşıkta gövdede gelse bile sokak
  /// yazılmaz (ADR-0003). "Yol tarifi al" da aynı kapının arkasında (#188).
  Widget _addressCard() {
    final address = _viewModel.detail?.address;
    final precision = _viewModel.addressPrecision;
    final isApproximate = precision.isApproximate;
    final label =
        (isApproximate ? null : _viewModel.detail?.addressLabel) ??
        address?.shortLabel ??
        _viewModel.summaryJob?.locationLabel ??
        'Konum belirtilmemiş';
    final target = _viewModel.directionsTarget;

    return JobLocationCard(
      precision: precision,
      label: label,
      directions: isApproximate
          ? null
          : address?.components?.additionalDirections,
      onDirections: target == null ? null : () => openDirections(target),
      arrival: target?.arrival,
    );
  }

  /// Ulaşım kartı (#197); plan yoksa çizilmez.
  Widget _transportCard(AssignmentTransport transport) {
    return WorkTransportCard(
      transport: transport,
      canSelectSeat: _viewModel.canSelectSeat,
      seatDropped: widget.seatDropped,
      droppedDirections: _viewModel.droppedSeatDirections,
      busyDirection: _viewModel.seatBusyDirection,
      onSelectSeat: selectSeat,
      onCall: callDriver,
      onDirections: openDirections,
      canBoard: _viewModel.canBoard,
      onScanShuttleQr: openBoardingScan,
      onShowMyQr: openMyBoardingQr,
      pendingBoardings: _viewModel.pendingBoardings(transport),
      onDismissBoarding: _viewModel.hasBoardingQueue
          ? _viewModel.dismissBoarding
          : null,
    );
  }

  Widget _paymentCard() {
    final status = job.paymentStatus!;
    final payout = job.assignment?.payout;
    final completedAt = payout?.completedAt;

    return _card(
      title: 'Ödeme',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            status.workerLabel,
            key: const ValueKey('work-detail-payment-status'),
            style: context.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: _paymentColor(status),
            ),
          ),
          const SizedBox(height: AppSizes.spaceTiny),
          Text(
            status.workerNote,
            style: context.textTheme.bodySmall?.copyWith(
              color: context.textSecondary,
            ),
          ),
          if (payout != null && !status.isPaid) ...[
            const SizedBox(height: AppSizes.spaceTiny),
            Text(
              'Hakediş: ${payout.status.displayName}',
              style: context.textTheme.labelMedium?.copyWith(
                color: context.textSecondary,
              ),
            ),
          ],
          if (completedAt != null) ...[
            const SizedBox(height: AppSizes.spaceTiny),
            Text(
              'Hakediş ${completedAt.toLocal().asShortDateTime} tarihinde '
              'ödendi.',
              style: context.textTheme.labelMedium?.copyWith(
                color: context.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Color _paymentColor(PaymentStatus status) => switch (status) {
    PaymentStatus.pendingCollection => AppColors.warning,
    PaymentStatus.heldInEscrow => AppColors.progress,
    PaymentStatus.releasedToWorker => AppColors.successStrong,
    PaymentStatus.failed || PaymentStatus.refunded => AppColors.danger,
  };

  /// Durum sunucudan (`myReview`); iş tamamlanınca çıkar, ödemeyi beklemez.
  bool get _canReview =>
      job.assignmentId != null &&
      (job.status == MyJobStatus.completed || job.status == MyJobStatus.past);

  Widget _reviewCard() {
    final assignment = job.assignment;

    return _card(
      title: 'Değerlendirme',
      child: ReviewStateRow(
        ownReview: _viewModel.ownReview,
        hasReviewed: _viewModel.hasReviewed,
        counterpartyReviewed: assignment?.counterpartyReviewed ?? false,
        pendingText: 'İşvereni henüz değerlendirmediniz.',
        buttonLabel: 'Değerlendir',
        buttonKey: const ValueKey('work-detail-review'),
        onReview: () =>
            context.push('/review', extra: ReviewSubject.fromMyJob(job)),
      ),
    );
  }

  Widget _messageCard() {
    final note = job.messaging.noteFor(asEmployer: false);

    return _card(
      title: 'İletişim',
      child: job.messaging.isAvailable
          ? SizedBox(
              width: double.infinity,
              height: AppSizes.actionButtonHeight,
              child: OutlinedButton.icon(
                key: const ValueKey('work-detail-chat'),
                onPressed: workActions.openingChatJobId != null
                    ? null
                    : () => openChat(job),
                icon: workActions.openingChatJobId == job.jobId
                    ? const SizedBox.square(
                        dimension: AppSizes.iconSmall,
                        child: CircularProgressIndicator(
                          strokeWidth: _spinnerStroke,
                        ),
                      )
                    : AppIcon(
                        AppIcons.chat,
                        size: AppSizes.iconMedium,
                        color: context.accentColor,
                      ),
                label: const Text('İşverenle mesajlaş'),
                style: context.accentOutlinedButtonStyle,
              ),
            )
          : MessagingGateNote(
              key: const ValueKey('work-detail-chat-note'),
              message: note ?? 'Mesajlaşma şu an kapalı.',
            ),
    );
  }

  List<Widget> _queueStatus() {
    final assignmentId = job.assignmentId;
    if (assignmentId == null) return const [];
    final events = workActions.queuedEventsFor(assignmentId);
    if (events.isEmpty) return const [];

    return [
      const SizedBox(height: AppSizes.space),
      TimesheetQueueStatus(
        events: events,
        onSupport: () => openTimesheetSupport(job),
      ),
    ];
  }

  // ---------------------------------------------------------- Alt çubuk

  /// Birincil eylem, satırdakiyle aynı koşullarda. Ödeme bekleyen işte sebep
  /// ödeme kartında, çubuk yok.
  Widget? _actionBar() {
    final content = switch (job.status) {
      MyJobStatus.awaitingApproval => _respondButtons(),
      MyJobStatus.approved => job.isPaymentSecured ? _timesheetButton() : null,
      MyJobStatus.inProgress => _timesheetButton(),
      _ => null,
    };
    if (content == null) return null;

    return Container(
      padding: AppPadding.bottomBar.copyWith(
        bottom: context.padding.bottom + AppPadding.bottomBar.bottom,
      ),
      decoration: BoxDecoration(
        color: context.backgroundColor,
        border: Border(top: BorderSide(color: context.dividerColor)),
      ),
      child: content,
    );
  }

  Widget _respondButtons() {
    if (job.assignmentId == null) return const SizedBox.shrink();
    final isResponding = workActions.respondingAssignmentId == job.assignmentId;
    final isLocked =
        workActions.respondingAssignmentId != null || _viewModel.refreshing;

    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: AppSizes.actionButtonHeight,
            child: OutlinedButton(
              key: const ValueKey('work-detail-reject'),
              onPressed: isLocked ? null : () => confirmReject(job),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
                side: const BorderSide(color: AppColors.danger),
                shape: const RoundedRectangleBorder(
                  borderRadius: AppRadius.smallCircular,
                ),
              ),
              child: const Text('Reddet'),
            ),
          ),
        ),
        const SizedBox(width: AppSizes.spaceSmall),
        Expanded(
          child: SizedBox(
            height: AppSizes.actionButtonHeight,
            child: ElevatedButton(
              key: const ValueKey('work-detail-accept'),
              onPressed: isLocked
                  ? null
                  : () => respondToAssignment(job, accepted: true),
              style: ElevatedButton.styleFrom(
                backgroundColor: context.accentColor,
                foregroundColor: context.onAccentColor,
                elevation: 0,
                shape: const RoundedRectangleBorder(
                  borderRadius: AppRadius.smallCircular,
                ),
              ),
              child: isResponding
                  ? SizedBox.square(
                      dimension: AppSizes.iconSmall,
                      child: CircularProgressIndicator(
                        strokeWidth: _spinnerStroke,
                        color: context.onAccentColor,
                      ),
                    )
                  : const Text('Kabul Et'),
            ),
          ),
        ),
      ],
    );
  }

  /// Açık oturum (ya da kuyruktaki giriş) varsa "Bitir", yoksa "Başlat". Destek
  /// gerektiren kayıt varken buton yok.
  Widget? _timesheetButton() {
    final assignmentId = job.assignmentId;
    if (assignmentId == null) return null;

    final queued = workActions.queuedEventsFor(assignmentId);
    final lastQueued = queued.lastOrNull?.action;
    if (queued.any((event) => event.requiresSupport)) return null;
    if (lastQueued == TimesheetEventAction.checkOut) return null;

    final isCheckOut =
        lastQueued == TimesheetEventAction.checkIn ||
        (lastQueued == null &&
            (_viewModel.openSession != null ||
                job.status == MyJobStatus.inProgress));
    final busy =
        workActions.timesheetBusyAssignmentId != null || _viewModel.refreshing;
    final session = _viewModel.openSession;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (session?.checkInAt != null) ...[
          Text(
            "${IstanbulCalendar.wallClockOf(session!.checkInAt!).asShortTime}'de başladınız · "
            '${session.elapsed.asWorkDuration}',
            style: context.textTheme.labelMedium?.copyWith(
              color: AppColors.progress,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSizes.spaceSmall),
        ],
        SizedBox(
          height: AppSizes.actionButtonHeight,
          child: ElevatedButton.icon(
            key: ValueKey(
              isCheckOut ? 'work-detail-check-out' : 'work-detail-check-in',
            ),
            onPressed: busy
                ? null
                : () => isCheckOut ? checkOut(job) : checkIn(job),
            icon: workActions.timesheetBusyAssignmentId == assignmentId
                ? SizedBox.square(
                    dimension: AppSizes.iconSmall,
                    child: CircularProgressIndicator(
                      strokeWidth: _spinnerStroke,
                      color: context.onAccentColor,
                    ),
                  )
                : AppIcon(
                    isCheckOut ? AppIcons.close : AppIcons.clock,
                    size: AppSizes.iconMedium,
                    color: context.onAccentColor,
                  ),
            label: Text(isCheckOut ? 'Mesaiyi Bitir' : 'Mesaiyi Başlat'),
            style: ElevatedButton.styleFrom(
              backgroundColor: isCheckOut
                  ? AppColors.progress
                  : context.accentColor,
              foregroundColor: context.onAccentColor,
              elevation: 0,
              shape: const RoundedRectangleBorder(
                borderRadius: AppRadius.smallCircular,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
