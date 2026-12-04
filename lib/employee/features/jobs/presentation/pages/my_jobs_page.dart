import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/core/widgets/employer_type_badge.dart';
import 'package:koala/product/widgets/messaging_gate_note.dart';
import 'package:koala/employee/features/home/models/job_start_on.dart';
import 'package:koala/employee/features/jobs/models/my_job.dart';
import 'package:koala/employee/features/jobs/models/review.dart';
import 'package:koala/employee/features/jobs/models/timesheet_event.dart';
import 'package:koala/employee/features/jobs/models/work_session.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/my_jobs_viewmodel.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/work_actions.dart';
import 'package:koala/employee/features/jobs/presentation/widgets/work_actions_view.dart';
import 'package:koala/employee/features/jobs/presentation/widgets/timesheet_queue_status.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/extensions/date_extensions.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/empty_state.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/notification_bell.dart';

enum _AssignmentAction { cancel, dispute }

enum _ApplicationAction { withdraw }

class MyJobsPage extends StatefulWidget {
  const MyJobsPage({super.key, required this.viewModel});

  final MyJobsViewModel viewModel;

  @override
  State<MyJobsPage> createState() => _MyJobsPageState();
}

class _MyJobsPageState extends State<MyJobsPage>
    with WorkActionsView<MyJobsPage> {
  MyJobsViewModel get _viewModel => widget.viewModel;

  WorkActions get _actions => _viewModel.actions;

  @override
  WorkActions get workActions => _actions;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.afterRouteTransition(_viewModel.load);
      unawaited(startWorkActions());
    });
  }

  @override
  void dispose() {
    stopWorkActions();
    super.dispose();
  }

  /// Detayda durum değişmiş olabilir; dönüşte liste tazelenir.
  Future<void> openDetail(MyJob job) async {
    await context.push('/work-detail', extra: job);
    if (mounted) await _viewModel.reload();
  }

  void navigateToCompany(MyJob job) {
    final companyId = job.companyId;
    if (companyId == null) return;
    context.push('/company-detail', extra: companyId);
  }

  static const double _inlineButtonHeight = 36;

  static const double _mutedAlpha = 0.5;
  static const double _dividerAlpha = 0.2;
  static const double _dateAlpha = 0.6;
  static const double _linkAlpha = 0.7;

  /// Varsayılan 4 bu boyutta dolu daire gibi.
  static const double _spinnerStroke = 2;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => _page(),
    );
  }

  Widget _page() {
    final queuedEvents = _actions.queuedEvents;
    if (_viewModel.loading) {
      return Scaffold(
        appBar: MyAppbar(
          title: 'İşlerim',
          showBackButton: false,
          actions: const [NotificationBell(route: '/notifications')],
        ),
        body: queuedEvents.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : _queueLoadState(queuedEvents, showLoading: true),
      );
    }

    // "Hiç işim yok" ile "yüklenemedi" ayrılabilsin.
    final error = _viewModel.errorMessage;
    if (error != null && _viewModel.assignments.isEmpty) {
      return Scaffold(
        appBar: MyAppbar(
          title: 'İşlerim',
          showBackButton: false,
          actions: const [NotificationBell(route: '/notifications')],
        ),
        body: _errorState(error, queuedEvents: queuedEvents),
      );
    }

    final pendingJobs = _viewModel.jobsByStatus(MyJobStatus.pending);
    final inProgressJobs = _viewModel.jobsByStatus(MyJobStatus.inProgress);
    final awaitingJobs = _viewModel.jobsByStatus(MyJobStatus.awaitingApproval);
    final approvedJobs = _viewModel.jobsByStatus(MyJobStatus.approved);
    final completedJobs = _viewModel.jobsByStatus(MyJobStatus.completed);
    final closedJobs = _viewModel.closedJobs;

    final isEmpty =
        pendingJobs.isEmpty &&
        inProgressJobs.isEmpty &&
        awaitingJobs.isEmpty &&
        approvedJobs.isEmpty &&
        completedJobs.isEmpty &&
        closedJobs.isEmpty;

    if (isEmpty) {
      return Scaffold(
        appBar: MyAppbar(
          title: 'İşlerim',
          showBackButton: false,
          actions: const [NotificationBell(route: '/notifications')],
        ),
        body: queuedEvents.isEmpty
            ? RefreshIndicator(
                onRefresh: _viewModel.reload,
                child: const EmptyState(
                  icon: AppIcons.work,
                  title: 'Henüz bir işin yok',
                  description:
                      'Bir ilana başvurduğunda başvurun ve işlerin burada '
                      'görünecek.',
                ),
              )
            : _queueLoadState(queuedEvents),
      );
    }

    return Scaffold(
      appBar: MyAppbar(
        title: 'İşlerim',
        showBackButton: false,
        actions: const [NotificationBell(route: '/notifications')],
      ),
      body: RefreshIndicator(
        onRefresh: _viewModel.reload,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding: AppPadding.primaryHorizontal,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Süren iş en üstte; çıkış butonu elinin altında olsun.
                if (inProgressJobs.isNotEmpty) ...[
                  _inProgressSection(inProgressJobs),
                  const SizedBox(height: AppSizes.spaceLarge),
                ],
                // İş onaylanmadan başlamıyor.
                if (awaitingJobs.isNotEmpty) ...[
                  _awaitingSection(awaitingJobs),
                  const SizedBox(height: AppSizes.spaceLarge),
                ],
                if (approvedJobs.isNotEmpty) ...[
                  _approvedSection(approvedJobs),
                  const SizedBox(height: AppSizes.spaceLarge),
                ],
                if (completedJobs.isNotEmpty) ...[
                  _completedSection(completedJobs),
                  const SizedBox(height: AppSizes.spaceLarge),
                ],
                if (pendingJobs.isNotEmpty) ...[
                  _pendingSection(pendingJobs),
                  const SizedBox(height: AppSizes.spaceLarge),
                ],
                if (closedJobs.isNotEmpty) _pastJobsSection(closedJobs),
                const SizedBox(height: AppSizes.navBarClearance),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _errorState(
    String message, {
    List<TimesheetEvent> queuedEvents = const [],
  }) {
    return Center(
      child: Padding(
        padding: AppPadding.primaryAll,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (queuedEvents.isNotEmpty) ...[
              TimesheetQueueStatus(
                events: queuedEvents,
                onSupport: () => context.push('/reports'),
              ),
              const SizedBox(height: AppSizes.spaceMedium),
            ],
            Text(
              message,
              textAlign: TextAlign.center,
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.textSecondary,
              ),
            ),
            const SizedBox(height: AppSizes.spaceMedium),
            OutlinedButton(
              onPressed: _viewModel.reload,
              child: const Text('Tekrar Dene'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _queueLoadState(
    List<TimesheetEvent> events, {
    bool showLoading = false,
  }) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: AppPadding.primaryAll,
      children: [
        TimesheetQueueStatus(
          events: events,
          onSupport: () => context.push('/reports'),
        ),
        if (showLoading) ...[
          const SizedBox(height: AppSizes.spaceLarge),
          const Center(child: CircularProgressIndicator()),
        ],
      ],
    );
  }

  // ------------------------------------------------------------- Bölümler

  Widget _approvedSection(List<MyJob> jobs) {
    // Zemin yeşil; üstündeki her şey temadan bağımsız beyaz.
    return _sectionCard(
      background: context.accentColor,
      foreground: AppColors.onAccent,
      header: _sectionHeader(
        icon: Icons.directions_walk_rounded,
        title: 'Gitmeniz Gereken İşler',
        count: jobs.length,
        foreground: AppColors.onAccent,
        chipColor: AppColors.onAccent,
        chipTextColor: context.accentColor,
      ),
      child: _jobList(
        jobs: jobs,
        foreground: AppColors.onAccent,
        itemBuilder: _approvedTile,
      ),
    );
  }

  Widget _inProgressSection(List<MyJob> jobs) {
    return _sectionCard(
      background: context.progressSurface,
      foreground: context.textPrimary,
      header: _sectionHeader(
        icon: Icons.timer_outlined,
        title: 'Devam Eden İş',
        count: jobs.length,
        foreground: context.textPrimary,
        chipColor: AppColors.progress,
        chipTextColor: AppColors.onAccent,
      ),
      child: _jobList(
        jobs: jobs,
        foreground: context.textPrimary,
        itemBuilder: _inProgressTile,
      ),
    );
  }

  Widget _awaitingSection(List<MyJob> jobs) {
    return _sectionCard(
      background: context.awaitingSurface,
      foreground: context.textPrimary,
      header: _sectionHeader(
        icon: Icons.how_to_reg_rounded,
        title: 'Onayını Bekleyen İşler',
        count: jobs.length,
        foreground: context.textPrimary,
        chipColor: AppColors.info,
        chipTextColor: AppColors.onAccent,
      ),
      child: _jobList(
        jobs: jobs,
        foreground: context.textPrimary,
        itemBuilder: _awaitingTile,
      ),
    );
  }

  Widget _pendingSection(List<MyJob> jobs) {
    return _sectionCard(
      background: context.pendingSurface,
      foreground: context.textPrimary,
      header: _sectionHeader(
        icon: Icons.hourglass_top_rounded,
        title: 'Başvurularım',
        count: jobs.length,
        foreground: context.textPrimary,
        chipColor: AppColors.pending,
        chipTextColor: AppColors.onAccent,
      ),
      child: _jobList(
        jobs: jobs,
        foreground: context.textPrimary,
        itemBuilder: (job) => _jobTile(
          job,
          context.textPrimary,
          menu: _applicationMenu(job, context.textPrimary),
        ),
      ),
    );
  }

  Widget _completedSection(List<MyJob> jobs) {
    return _sectionCard(
      background: context.payoutSurface,
      foreground: context.textPrimary,
      header: _sectionHeader(
        icon: Icons.account_balance_wallet_rounded,
        title: 'Ödeme Bekleniyor',
        count: jobs.length,
        foreground: context.textPrimary,
        chipColor: AppColors.warning,
        chipTextColor: AppColors.onAccent,
      ),
      child: _jobList(
        jobs: jobs,
        foreground: context.textPrimary,
        itemBuilder: (job) => _completedTile(
          job,
          alreadyReviewed: _viewModel.hasReviewed(job.assignment),
        ),
      ),
    );
  }

  Widget _pastJobsSection(List<MyJob> pastJobs) {
    final visibleCount = _viewModel.showAllPastJobs
        ? pastJobs.length
        : MyJobsViewModel.collapsedPastJobCount;
    final hiddenCount = pastJobs.length - MyJobsViewModel.collapsedPastJobCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _sectionHeader(
          icon: Icons.history_rounded,
          title: 'Geçmiş',
          count: pastJobs.length,
          foreground: context.textPrimary,
          chipColor: context.textTertiary,
          chipTextColor: AppColors.onAccent,
        ),
        const SizedBox(height: AppSizes.space),
        _jobList(
          jobs: pastJobs.take(visibleCount).toList(),
          foreground: context.textPrimary,
          itemBuilder: _pastJobTile,
        ),
        if (hiddenCount > 0)
          Center(
            child: Padding(
              padding: const EdgeInsets.only(top: AppSizes.spaceSmall),
              child: TextButton.icon(
                onPressed: _viewModel.togglePastJobs,
                icon: Icon(
                  _viewModel.showAllPastJobs
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  color: context.accentColor,
                ),
                label: Text(
                  _viewModel.showAllPastJobs
                      ? "Daha az göster"
                      : "Daha fazla göster ($hiddenCount daha)",
                  style: context.textTheme.bodyMedium?.copyWith(
                    color: context.accentColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  // --------------------------------------------------------- Ortak parçalar

  /// Zemin `Material`: renkli `DecoratedBox` altında `ListTile` mürekkebi
  /// görünmez.
  Widget _sectionCard({
    required Color background,
    required Color foreground,
    required Widget header,
    required Widget child,
  }) {
    return Material(
      color: background,
      borderRadius: AppRadius.secondaryCircular,
      child: Padding(
        padding: AppPadding.primaryAll,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            header,
            const SizedBox(height: AppSizes.space),
            child,
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader({
    required IconData icon,
    required String title,
    required int count,
    required Color foreground,
    required Color chipColor,
    required Color chipTextColor,
  }) {
    return Row(
      children: [
        Icon(icon, color: foreground, size: AppSizes.icon),
        const SizedBox(width: AppSizes.spaceSmall),
        Text(
          title,
          style: context.textTheme.titleLarge?.copyWith(color: foreground),
        ),
        const SizedBox(width: AppSizes.spaceSmall),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.spaceSmall,
            vertical: AppSizes.smallGap,
          ),
          decoration: BoxDecoration(
            color: chipColor,
            borderRadius: AppRadius.innerCircular,
          ),
          child: Text(
            '$count',
            style: context.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: chipTextColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _jobList({
    required List<MyJob> jobs,
    required Color foreground,
    required Widget Function(MyJob job) itemBuilder,
  }) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: AppPadding.zero,
      itemCount: jobs.length,
      separatorBuilder: (context, index) => Divider(
        color: foreground.withValues(alpha: _dividerAlpha),
        thickness: 1,
        height: 1,
      ),
      itemBuilder: (context, index) => itemBuilder(jobs[index]),
    );
  }

  Widget _tappableCompanyName(MyJob job, Color foreground) {
    final hasTapAction = job.companyId != null;
    final linkColor = foreground == AppColors.onAccent
        ? AppColors.onAccent
        : context.accentColor;

    return GestureDetector(
      onTap: hasTapAction ? () => navigateToCompany(job) : null,
      child: Text(
        job.company,
        style: context.textTheme.bodySmall?.copyWith(
          color: hasTapAction
              ? linkColor
              : foreground.withValues(alpha: _linkAlpha),
          fontWeight: hasTapAction ? FontWeight.w600 : FontWeight.w400,
          decoration: hasTapAction
              ? TextDecoration.underline
              : TextDecoration.none,
          decorationColor: hasTapAction ? linkColor : null,
        ),
      ),
    );
  }

  Widget _tileTitle(String title, Color foreground) => Text(
    title,
    style: context.textTheme.titleSmall?.copyWith(color: foreground),
  );

  /// `answeredDateTime` yalnız başvuru satırında: orada satırın tarihi başvuru
  /// günü.
  Widget _tileSubtitle(MyJob job, Color foreground, {int? maxLines}) {
    final answeredAt = job.application == null ? null : job.answeredDateTime;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(child: _tappableCompanyName(job, foreground)),
            const SizedBox(width: AppSizes.spaceSmall),
            EmployerTypeBadge(
              type: job.employerType,
              color: foreground.withValues(alpha: _linkAlpha),
            ),
          ],
        ),
        const SizedBox(height: AppSizes.smallGap),
        Text(
          job.subtitle,
          style: context.textTheme.labelMedium?.copyWith(
            color: foreground.withValues(alpha: _mutedAlpha),
          ),
          maxLines: maxLines,
          overflow: maxLines == null ? null : TextOverflow.ellipsis,
        ),
        if (answeredAt != null)
          Text(
            'Yanıtlandı: ${answeredAt.toLocal().asShortDate}',
            key: ValueKey('job-answered-${job.id}'),
            style: context.textTheme.labelSmall?.copyWith(
              color: foreground.withValues(alpha: _mutedAlpha),
            ),
          ),
      ],
    );
  }

  // ------------------------------------------------------------- Satırlar

  /// Sohbet açık değilse altına sebebi yazılır; düğme yalnız sunucu "açık"
  /// deyince, `403` yedirilmez.
  Widget _jobTile(
    MyJob job,
    Color foreground, {
    EdgeInsetsGeometry contentPadding = const EdgeInsets.symmetric(
      vertical: AppSizes.spaceTiny,
    ),
    Widget? menu,
  }) {
    final offersChat = job.offersChat;
    final gateNote = offersChat
        ? job.messaging.noteFor(asEmployer: false)
        : null;

    final tile = ListTile(
      contentPadding: contentPadding,
      onTap: () => openDetail(job),
      title: _tileTitle(job.title, foreground),
      subtitle: _tileSubtitle(job, foreground, maxLines: 1),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _priceAndDate(job, foreground),
          if (offersChat && job.messaging.isAvailable)
            IconButton(
              key: ValueKey('job-chat-${job.jobId}'),
              tooltip: 'İşverenle mesajlaş',
              onPressed: _actions.openingChatJobId != null
                  ? null
                  : () => openChat(job),
              icon: _actions.openingChatJobId == job.jobId
                  ? const SizedBox.square(
                      dimension: AppSizes.iconSmall,
                      child: CircularProgressIndicator(
                        strokeWidth: _spinnerStroke,
                      ),
                    )
                  : AppIcon(
                      AppIcons.chat,
                      color: foreground,
                      size: AppSizes.icon,
                    ),
            ),
          ?menu,
        ],
      ),
    );

    if (gateNote == null) return tile;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        tile,
        Padding(
          padding: const EdgeInsets.only(bottom: AppSizes.spaceTiny),
          child: MessagingGateNote(
            key: ValueKey('job-chat-note-${job.jobId}'),
            message: gateNote,
            color: foreground.withValues(alpha: _dateAlpha),
          ),
        ),
      ],
    );
  }

  Widget _priceAndDate(MyJob job, Color foreground) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          '₺${job.price.toStringAsFixed(0)}',
          style: context.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: foreground,
          ),
        ),
        Text(
          job.date,
          style: context.textTheme.labelMedium?.copyWith(
            color: foreground.withValues(alpha: _dateAlpha),
          ),
        ),
      ],
    );
  }

  /// İptal ve sorun bildirme nadir ve geri dönüşü zor; menüde. Kapalı işlerde
  /// menü yok.
  Widget? _assignmentMenu(MyJob job, Color foreground) {
    final canCancel = job.canCancel;
    final canDispute = job.canDispute;
    if (!canCancel && !canDispute) return null;

    return PopupMenuButton<_AssignmentAction>(
      enabled: _actions.assignmentActionId == null,
      icon: Icon(Icons.more_vert, color: foreground),
      onSelected: (action) => switch (action) {
        _AssignmentAction.cancel => cancelAssignment(job),
        _AssignmentAction.dispute => openDispute(job),
      },
      itemBuilder: (_) => [
        if (canCancel)
          const PopupMenuItem(
            value: _AssignmentAction.cancel,
            child: Text('İşi İptal Et'),
          ),
        if (canDispute)
          const PopupMenuItem(
            value: _AssignmentAction.dispute,
            child: Text('Sorun Bildir'),
          ),
      ],
    );
  }

  /// Yalnız bekleyen başvuruda; atama satırı elenir, geri çekme başvurunun
  /// kimliğini istiyor.
  Widget? _applicationMenu(MyJob job, Color foreground) {
    if (!job.canWithdraw) return null;

    return PopupMenuButton<_ApplicationAction>(
      // Provider tek isteği izliyor; geri çekme sürerken diğer menüler kapalı.
      enabled: !_actions.withdrawing,
      icon: AppIcon(AppIcons.more, color: foreground),
      onSelected: (action) => switch (action) {
        _ApplicationAction.withdraw => withdrawApplication(job),
      },
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: _ApplicationAction.withdraw,
          child: Text('Başvurumu Geri Çek'),
        ),
      ],
    );
  }

  /// Butonlar satırın altında: `trailing`'e sığmıyorlar ve geri alınamayan ret
  /// kabulün yanında durmalı.
  Widget _awaitingTile(MyJob job) {
    final foreground = context.textPrimary;
    final isResponding = _actions.respondingAssignmentId == job.assignmentId;
    // Liste cevaptan sonra baştan çekiliyor; arada ikinci cevap tutarsız olur.
    final isLocked = _actions.respondingAssignmentId != null;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSizes.spaceSmall),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding: AppPadding.zero,
            onTap: () => openDetail(job),
            title: _tileTitle(job.title, foreground),
            subtitle: _tileSubtitle(job, foreground, maxLines: 1),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '₺${job.price.toStringAsFixed(0)}',
                  style: context.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: foreground,
                  ),
                ),
                Text(
                  job.date,
                  style: context.textTheme.labelMedium?.copyWith(
                    color: foreground.withValues(alpha: _dateAlpha),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSizes.spaceSmall),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: _inlineButtonHeight,
                  child: OutlinedButton(
                    onPressed: isLocked ? null : () => confirmReject(job),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                      padding: AppPadding.zero,
                      textStyle: context.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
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
                  height: _inlineButtonHeight,
                  child: ElevatedButton(
                    onPressed: isLocked
                        ? null
                        : () => respondToAssignment(job, accepted: true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.accentColor,
                      foregroundColor: context.onAccentColor,
                      elevation: 0,
                      padding: AppPadding.zero,
                      textStyle: context.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppRadius.smallCircular,
                      ),
                    ),
                    child: isResponding
                        ? SizedBox(
                            width: AppSizes.iconSmall,
                            height: AppSizes.iconSmall,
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
          ),
        ],
      ),
    );
  }

  /// Yalnız atama satırında; başvurunun mesaisi olamaz.
  Widget _approvedTile(MyJob job) {
    if (job.assignmentId == null) return _jobTile(job, AppColors.onAccent);
    final queuedEvents = _actions.queuedEventsFor(job.assignmentId!);
    final lastQueuedAction = queuedEvents.lastOrNull?.action;
    final needsSupport = queuedEvents.any((event) => event.requiresSupport);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSizes.spaceSmall),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _jobTile(
            job,
            AppColors.onAccent,
            contentPadding: AppPadding.zero,
            menu: _assignmentMenu(job, AppColors.onAccent),
          ),
          if (queuedEvents.isNotEmpty) ...[
            const SizedBox(height: AppSizes.spaceSmall),
            TimesheetQueueStatus(
              events: queuedEvents,
              onSupport: () => openTimesheetSupport(job),
            ),
          ],
          const SizedBox(height: AppSizes.spaceSmall),
          // Para emanete geçmeden mesai başlamıyor; `409` yerine sebep yazılır.
          if (!job.isPaymentSecured)
            Text(
              'İşveren ücreti henüz güvenceye almadı; mesaiyi o zaman '
              'başlatabilirsin.',
              style: context.textTheme.labelMedium?.copyWith(
                color: AppColors.onAccent.withValues(alpha: _dateAlpha),
              ),
            )
          else if (!needsSupport &&
              lastQueuedAction != TimesheetEventAction.checkOut)
            SizedBox(
              width: double.infinity,
              height: _inlineButtonHeight,
              child: ElevatedButton.icon(
                onPressed: _actions.timesheetBusyAssignmentId != null
                    ? null
                    : () => lastQueuedAction == TimesheetEventAction.checkIn
                          ? checkOut(job)
                          : checkIn(job),
                icon: _timesheetIcon(
                  job,
                  icon: lastQueuedAction == TimesheetEventAction.checkIn
                      ? Icons.stop_rounded
                      : Icons.play_arrow_rounded,
                  color: context.accentColor,
                ),
                label: Text(
                  lastQueuedAction == TimesheetEventAction.checkIn
                      ? 'Mesaiyi Bitir'
                      : 'Mesaiyi Başlat',
                ),
                style: _timesheetButtonStyle(
                  background: AppColors.onAccent,
                  foreground: context.accentColor,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _inProgressTile(MyJob job) {
    final foreground = context.textPrimary;
    final session = _viewModel.openSessionOf(job.assignmentId);
    final queuedEvents = job.assignmentId == null
        ? const <TimesheetEvent>[]
        : _actions.queuedEventsFor(job.assignmentId!);
    final lastQueuedAction = queuedEvents.lastOrNull?.action;
    final needsSupport = queuedEvents.any((event) => event.requiresSupport);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSizes.spaceSmall),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _jobTile(
            job,
            foreground,
            contentPadding: AppPadding.zero,
            menu: _assignmentMenu(job, foreground),
          ),
          if (session != null) ...[
            const SizedBox(height: AppSizes.spaceSmall),
            _sessionLine(session),
          ],
          if (queuedEvents.isNotEmpty) ...[
            const SizedBox(height: AppSizes.spaceSmall),
            TimesheetQueueStatus(
              events: queuedEvents,
              onSupport: () => openTimesheetSupport(job),
            ),
          ],
          const SizedBox(height: AppSizes.spaceSmall),
          if (!needsSupport &&
              lastQueuedAction != TimesheetEventAction.checkOut)
            SizedBox(
              width: double.infinity,
              height: _inlineButtonHeight,
              child: ElevatedButton.icon(
                onPressed: _actions.timesheetBusyAssignmentId != null
                    ? null
                    : () => checkOut(job),
                icon: _timesheetIcon(
                  job,
                  icon: Icons.stop_rounded,
                  color: AppColors.onAccent,
                ),
                label: const Text('Mesaiyi Bitir'),
                style: _timesheetButtonStyle(
                  background: AppColors.progress,
                  foreground: AppColors.onAccent,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Süre `DateTime.now()` ile; dakikada bir yeniden çiziliyor.
  Widget _sessionLine(WorkSession session) {
    final startedAt = session.checkInAt;

    return Row(
      children: [
        const Icon(
          Icons.schedule_rounded,
          size: AppSizes.iconSmall,
          color: AppColors.progress,
        ),
        const SizedBox(width: AppSizes.spaceTiny),
        Text(
          startedAt == null
              ? session.elapsed.asWorkDuration
              : "${IstanbulCalendar.wallClockOf(startedAt).asShortTime}'de başladın · "
                    '${session.elapsed.asWorkDuration}',
          style: context.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.progress,
          ),
        ),
      ],
    );
  }

  Widget _timesheetIcon(
    MyJob job, {
    required IconData icon,
    required Color color,
  }) {
    if (_actions.timesheetBusyAssignmentId != job.assignmentId) {
      return Icon(icon, size: AppSizes.icon, color: color);
    }

    return SizedBox(
      width: AppSizes.iconSmall,
      height: AppSizes.iconSmall,
      child: CircularProgressIndicator(
        strokeWidth: _spinnerStroke,
        color: color,
      ),
    );
  }

  ButtonStyle _timesheetButtonStyle({
    required Color background,
    required Color foreground,
  }) {
    return ElevatedButton.styleFrom(
      backgroundColor: background,
      foregroundColor: foreground,
      elevation: 0,
      padding: AppPadding.zero,
      textStyle: context.textTheme.bodySmall?.copyWith(
        fontWeight: FontWeight.w600,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadius.smallCircular,
      ),
    );
  }

  Widget _completedTile(MyJob job, {required bool alreadyReviewed}) {
    final foreground = context.textPrimary;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: AppSizes.spaceTiny),
      onTap: () => openDetail(job),
      title: _tileTitle(job.title, foreground),
      subtitle: _tileSubtitle(job, foreground),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          alreadyReviewed
              ? _reviewedBadge()
              : _reviewButton(job, background: AppColors.warning),
          ?_assignmentMenu(job, foreground),
        ],
      ),
    );
  }

  /// Değerlendirme tamamlanınca açık, ödemeyi beklemiyor; hem "Ödeme
  /// Bekleniyor" hem "Geçmiş"te.
  Widget _reviewButton(MyJob job, {required Color background}) {
    return SizedBox(
      height: _inlineButtonHeight,
      child: ElevatedButton(
        onPressed: () =>
            context.push('/review', extra: ReviewSubject.fromMyJob(job)),
        style: ElevatedButton.styleFrom(
          backgroundColor: background,
          foregroundColor: AppColors.onAccent,
          elevation: 0,
          padding: AppPadding.primaryHorizontal,
          textStyle: context.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadius.smallCircular,
          ),
        ),
        child: const Text('Değerlendir'),
      ),
    );
  }

  Widget _reviewedBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.space,
        vertical: AppSizes.spaceSmall,
      ),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.15),
        borderRadius: AppRadius.smallCircular,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.check_circle,
            color: AppColors.success,
            size: AppSizes.iconSmall,
          ),
          const SizedBox(width: AppSizes.spaceTiny),
          Text(
            'Değerlendirildi',
            style: context.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.successStrong,
            ),
          ),
        ],
      ),
    );
  }

  Widget _pastJobTile(MyJob job) {
    final foreground = context.textPrimary;
    // Ödenen iş buraya taşınıyor; buton yalnız orada olsaydı hızlı ödeyen
    // işveren değerlendirilemezdi. İptal ve red değerlendirilemez.
    final canReview =
        job.status == MyJobStatus.past &&
        job.assignmentId != null &&
        !_viewModel.hasReviewed(job.assignment);

    if (canReview) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _pastJobRow(job, foreground),
          Padding(
            padding: const EdgeInsets.only(bottom: AppSizes.spaceSmall),
            child: _reviewButton(job, background: context.accentColor),
          ),
        ],
      );
    }

    return _pastJobRow(job, foreground);
  }

  Widget _pastJobRow(MyJob job, Color foreground) {
    // İptal ve reddedilende para kazanılmadı; aynı yeşil tutar yanlış bilgi.
    final isDone = job.status == MyJobStatus.past;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: AppSizes.spaceTiny),
      onTap: () => openDetail(job),
      title: _tileTitle(job.title, foreground),
      subtitle: _tileSubtitle(job, foreground, maxLines: 1),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            isDone
                ? '₺${job.price.toStringAsFixed(0)}'
                : job.status.displayName,
            style: context.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: isDone ? AppColors.successStrong : AppColors.danger,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(job.date, style: context.textTheme.labelMedium),
              const SizedBox(width: AppSizes.spaceTiny),
              Icon(
                isDone ? Icons.check_circle : Icons.cancel,
                color: isDone ? AppColors.success : AppColors.danger,
                size: AppSizes.iconSmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
