import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/business/features/home/models/received_application.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_applications_viewmodel.dart';
import 'package:koala/business/features/home/presentation/widgets/b_received_application_card.dart';
import 'package:koala/employee/features/jobs/models/job_application.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/router/business_routes.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/empty_state.dart';
import 'package:koala/product/widgets/filter_pill.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/option_sheet.dart';

/// İlanlar arası başvuru kutusu (#213). Kapsamı sunucu kuruyor; ekran yalnız
/// süzüyor ve **karar vermiyor**: karta dokunmak ilanın kabul/ret ekranını
/// açar.
class BApplicationsPage extends StatefulWidget {
  const BApplicationsPage({super.key, required this.viewModel});

  final BApplicationsViewModel viewModel;

  @override
  State<BApplicationsPage> createState() => _BApplicationsPageState();
}

/// `id` boşsa "Tüm ilanlar".
typedef _JobChoice = ({String? id, String title});

class _BApplicationsPageState extends State<BApplicationsPage> {
  static const double _loadMoreThreshold = 240;

  /// `unknown` yok: sunucu bilinmeyen duruma `400` veriyor.
  static const List<ApplicationStatus> _filterStatuses = [
    ApplicationStatus.applied,
    ApplicationStatus.accepted,
    ApplicationStatus.rejected,
    ApplicationStatus.withdrawn,
  ];

  BApplicationsViewModel get _inbox => widget.viewModel;

  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    unawaited(_inbox.load());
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
    if (remaining <= _loadMoreThreshold) unawaited(_inbox.loadMore());
  }

  /// Eldeki satırlar varken başarısızlık toast'la söylenir; boş ekran kendi
  /// hatasını çizer.
  Future<void> _onRefresh() async {
    final hadItems = _inbox.items.isNotEmpty;
    final ok = await _inbox.refresh();
    if (ok || !hadItems || !mounted) return;
    AppToast.error(context, _inbox.errorMessage ?? 'Başvurular yenilenemedi.');
  }

  Future<void> _pickJob() async {
    const all = (id: null, title: 'Tüm ilanlar');
    final List<_JobChoice> jobs = _inbox.knownJobs;
    // "Tüm ilanlar" da bir seçim; `null` vazgeçmek demek.
    final picked = await OptionSheet.show<_JobChoice>(
      context,
      title: 'İlana göre süz',
      options: [all, ...jobs],
      labelOf: (job) => job.title,
      selected: jobs.where((job) => job.id == _inbox.jobId).firstOrNull ?? all,
    );
    if (picked == null || !mounted) return;
    final id = picked.id;
    unawaited(id == null ? _inbox.clearJob() : _inbox.setJob(id, picked.title));
  }

  /// İlanın karar ekranını açar; dönünce liste derinlik korunarak tazelenir,
  /// başarısızsa söylenir ki bayat durum güncel sanılmasın.
  Future<void> _openReview(ReceivedApplication application) async {
    await context.push('/business/job-detail', extra: application.jobId);
    if (!mounted) return;
    unawaited(_onRefresh());
  }

  Future<void> _openProfile(ReceivedApplication application) {
    return context.push(
      BusinessRoutes.userProfile,
      extra: application.toJobApplicant(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: const MyAppbar(title: 'Başvurular'),
      body: ListenableBuilder(
        listenable: _inbox,
        builder: (context, _) => Column(
          children: [
            _filters(context),
            Expanded(child: _content(context)),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- Süzgeç

  /// Durum çipleri her zaman; şirket çipleri üyelik varsa; ilan çipi seçilecek
  /// ilan biliniyorsa.
  Widget _filters(BuildContext context) {
    final companies = _inbox.companies;
    final showJobPill = _inbox.jobId != null || _inbox.knownJobs.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(
        top: AppSizes.spaceSmall,
        bottom: AppSizes.spaceSmall,
      ),
      child: Column(
        children: [
          _pillRow([
            FilterPill(
              key: const ValueKey('inbox-status-all'),
              label: 'Tümü',
              isSelected: _inbox.status == null,
              onTap: () => _inbox.setStatus(null),
            ),
            for (final status in _filterStatuses)
              FilterPill(
                key: ValueKey('inbox-status-${status.code}'),
                label: status.inboxFilterLabel,
                isSelected: _inbox.status == status,
                onTap: () => _inbox.setStatus(status),
              ),
          ]),
          if (companies.isNotEmpty) ...[
            const SizedBox(height: AppSizes.spaceSmall),
            _pillRow([
              FilterPill(
                key: const ValueKey('inbox-company-all'),
                label: 'Tüm şirketler',
                isSelected: _inbox.companyId == null,
                onTap: () => _inbox.setCompany(null),
              ),
              for (final company in companies)
                FilterPill(
                  key: ValueKey('inbox-company-${company.companyId}'),
                  label: company.companyName,
                  isSelected: _inbox.companyId == company.companyId,
                  onTap: () => _inbox.setCompany(company.companyId),
                ),
            ]),
          ],
          if (showJobPill) ...[
            const SizedBox(height: AppSizes.spaceSmall),
            _pillRow([
              FilterPill(
                key: const ValueKey('inbox-job-pill'),
                label: _inbox.jobId == null
                    ? 'İlana göre'
                    : 'İlan: ${_inbox.jobTitle}',
                isSelected: _inbox.jobId != null,
                onTap: _pickJob,
                onRemove: _inbox.jobId == null ? null : _inbox.clearJob,
              ),
            ]),
          ],
        ],
      ),
    );
  }

  Widget _pillRow(List<Widget> pills) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: AppPadding.primaryHorizontal,
      child: Row(
        children: [
          for (var index = 0; index < pills.length; index++) ...[
            if (index > 0) const SizedBox(width: AppSizes.spaceSmall),
            pills[index],
          ],
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ İçerik

  /// Yükleniyor, hata, süzgeçli/süzgeçsiz boş ve liste ayrı: ulaşılamayan
  /// sunucuda "başvuru yok" demek yanlış olur.
  Widget _content(BuildContext context) {
    if (_inbox.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final message = _inbox.errorMessage;
    final items = _inbox.items;
    if (message != null && items.isEmpty) {
      return _refreshable(_errorState(context, message));
    }
    if (items.isEmpty) return _refreshable(_emptyState());

    return _refreshable(
      ListView.separated(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(
          AppPadding.primary,
          AppSizes.spaceSmall,
          AppPadding.primary,
          AppPadding.primary,
        ),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: items.length + (_hasFooter ? 1 : 0),
        separatorBuilder: (context, index) =>
            const SizedBox(height: AppSizes.spaceSmall),
        itemBuilder: (context, index) {
          if (index >= items.length) return _footer(context);
          final application = items[index];
          return BReceivedApplicationCard(
            key: ValueKey('application-${application.id}'),
            application: application,
            onOpen: () => _openReview(application),
            onOpenProfile: () => _openProfile(application),
          );
        },
      ),
    );
  }

  Widget _refreshable(Widget child) {
    return RefreshIndicator(onRefresh: _onRefresh, child: child);
  }

  bool get _hasFooter => _inbox.isLoadingMore || _inbox.loadMoreError != null;

  Widget _footer(BuildContext context) {
    final error = _inbox.loadMoreError;
    if (error == null) {
      return const Padding(
        padding: AppPadding.primaryVertical,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Column(
      children: [
        Text(
          error,
          textAlign: TextAlign.center,
          style: context.textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSizes.spaceSmall),
        OutlinedButton(
          key: const ValueKey('inbox-load-more-retry'),
          onPressed: _inbox.retryLoadMore,
          child: const Text('Tekrar Dene'),
        ),
      ],
    );
  }

  Widget _emptyState() {
    if (_inbox.isFiltered) {
      return EmptyState(
        icon: AppIcons.userMultiple,
        title: 'Bu filtrede başvuru yok',
        description:
            'Başka bir durum, şirket ya da ilan seçerek diğer başvurulara '
            'bakabilirsiniz.',
        action: OutlinedButton(
          key: const ValueKey('inbox-clear-filters'),
          onPressed: _inbox.clearFilters,
          child: const Text('Filtreleri Temizle'),
        ),
      );
    }

    return const EmptyState(
      icon: AppIcons.userMultiple,
      title: 'Henüz başvuru yok',
      description:
          'Açtığınız bireysel ilanlara ve yetkilisi olduğunuz şirketlerin '
          'ilanlarına gelen başvurular burada görünecek.',
    );
  }

  Widget _errorState(BuildContext context, String message) {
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
          message,
          textAlign: TextAlign.center,
          style: context.textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSizes.spaceMedium),
        Center(
          child: OutlinedButton(
            key: const ValueKey('inbox-retry'),
            onPressed: _inbox.load,
            child: const Text('Tekrar Dene'),
          ),
        ),
      ],
    );
  }
}
