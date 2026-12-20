import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/home/presentation/viewmodels/list_explore_viewmodel.dart';
import 'package:koala/employee/features/home/presentation/widgets/explore_brand_title.dart';
import 'package:koala/employee/features/home/presentation/widgets/job_card.dart';
import 'package:koala/employee/features/home/presentation/widgets/job_filter_sheet.dart';
import 'package:koala/employee/features/home/presentation/widgets/job_sort_sheet.dart';
import 'package:koala/employee/features/home/presentation/widgets/job_start_on_chips.dart';
import 'package:koala/product/constants/app_icon_data.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/filter_pill.dart';

class ListExplorePage extends StatefulWidget {
  const ListExplorePage({super.key, required this.viewModel});

  final ListExploreViewModel viewModel;

  @override
  State<ListExplorePage> createState() => _ListExplorePageState();
}

class _ListExplorePageState extends State<ListExplorePage>
    with AutomaticKeepAliveClientMixin<ListExplorePage> {
  /// Dibe değmeden yükleme başlasın.
  static const double _loadMoreThreshold = 240;

  bool isOpen = true;

  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  ListExploreViewModel get _viewModel => widget.viewModel;

  /// Sekme değişince liste ve kaydırma konumu korunur.
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _viewModel.load();
    });
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final remaining =
        _scrollController.position.maxScrollExtent -
        _scrollController.position.pixels;
    if (remaining <= _loadMoreThreshold) _viewModel.loadMore();
  }

  void _clearSearch() {
    _searchController.clear();
    _viewModel.clearSearch();
  }

  /// Yalnız "Uygula"da değer döner; vazgeçilirse sorgu değişmez.
  Future<void> _openFilterSheet() async {
    final picked = await JobFilterSheet.show(
      context,
      selection: _viewModel.selection,
      categories: _viewModel.categories,
      hasLocation: _viewModel.hasLocation,
      onRequestLocation: _viewModel.requestLocation,
    );
    if (picked == null || !mounted) return;
    _viewModel.applySelection(picked);
  }

  Future<void> _openSortSheet() async {
    final picked = await JobSortSheet.show(
      context,
      selected: _viewModel.selection.sort,
      hasLocation: _viewModel.hasLocation,
    );
    if (picked == null || !mounted) return;
    _viewModel.setSort(picked);
  }

  /// Açılıp kapanmadığı için genişletilmiş ve toplanmış değer aynı.
  static const double _appBarHeight = 124;

  static const double _collapsedSearchWidth = 50;

  static const double _activeFilterAlpha = 0.15;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => _page(_viewModel),
    );
  }

  Widget _page(ListExploreViewModel search) {
    final jobs = search.jobs;

    return GestureDetector(
      onTap: () => _searchFocusNode.unfocus(),
      child: Scaffold(
        // Zemin sayfa rengi, kartlar `tileColor`: uygulamanın geri kalanıyla
        // aynı.
        backgroundColor: context.backgroundColor,
        extendBody: true,
        extendBodyBehindAppBar: false,
        body: RefreshIndicator(
          onRefresh: _viewModel.refresh,
          child: CustomScrollView(
            controller: _scrollController,
            // Liste kısayken de aşağı çekilebilsin.
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              appBar(context),
              filters(),
              if (_searchController.text.isNotEmpty)
                SliverToBoxAdapter(child: _searchSummary(search)),
              SliverToBoxAdapter(child: _listHeader()),
              if (search.isLoading && jobs.isEmpty)
                SliverToBoxAdapter(child: _centered(_loadingIndicator()))
              else if (jobs.isEmpty)
                SliverToBoxAdapter(child: _centered(_emptyState(search)))
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    if (index >= jobs.length) return _loadMoreIndicator();
                    final job = jobs[index];
                    return JobCard(job: job);
                  }, childCount: jobs.length + (search.hasMore ? 1 : 0)),
                ),
              if (search.errorMessage != null && jobs.isNotEmpty)
                SliverToBoxAdapter(child: _errorStrip(search.errorMessage!)),
              const SliverToBoxAdapter(
                child: SizedBox(height: AppSizes.navBarClearance),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------------------- Bölümler

  Widget _centered(Widget child) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSizes.spaceXLarge),
      child: child,
    ),
  );

  Widget _loadingIndicator() =>
      Center(child: CircularProgressIndicator(color: context.accentColor));

  Widget _loadMoreIndicator() => Padding(
    padding: AppPadding.primaryAll,
    child: Center(child: CircularProgressIndicator(color: context.accentColor)),
  );

  /// Bölüm başlığı `titleLarge`: kart başlığıyla aynı boyda kaybolup kartlara
  /// yapışıyordu.
  Widget _listHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppPadding.primary,
        AppSizes.spaceMedium,
        AppPadding.primary,
        AppSizes.space,
      ),
      child: Text('Yakındaki İşler', style: context.textTheme.titleLarge),
    );
  }

  /// Sayfa eklenemedi şeridi; liste kalır, ilanları silmek kullanıcıyı geri
  /// atardı.
  Widget _errorStrip(String message) {
    return Padding(
      padding: AppPadding.primaryAll,
      child: Row(
        children: [
          AppIcon(
            AppIcons.alert,
            size: AppSizes.iconSmall,
            color: context.textSecondary,
          ),
          const SizedBox(width: AppSizes.spaceSmall),
          Expanded(
            child: Text(
              message,
              style: context.textTheme.labelMedium?.copyWith(
                color: context.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: _viewModel.loadMore,
            child: Text(
              'Tekrar Dene',
              style: context.textTheme.labelLarge?.copyWith(
                color: context.accentColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchSummary(ListExploreViewModel search) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppPadding.primary,
        AppSizes.spaceMedium,
        AppPadding.primary,
        0,
      ),
      child: Row(
        children: [
          Text(
            '"${_searchController.text}" için ${search.totalElements} sonuç',
            style: context.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
              color: context.textSecondary,
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: _clearSearch,
            child: Text(
              'Temizle',
              style: context.textTheme.labelLarge?.copyWith(
                color: context.accentColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Boş listenin üç sebebi var, çıkışları farklı; ayrımı uygulanan sorgu
  /// anlatıyor.
  String _emptyMessage(ListExploreViewModel search) {
    final query = search.query;
    if (search.errorMessage != null) return search.errorMessage!;
    if (query.hasQuery) return '"${query.query}" ile eşleşen iş bulunamadı';
    if (query.hasFilters) return 'Bu filtreye uygun iş bulunamadı';
    return 'Yakınında henüz ilan yok';
  }

  Widget _emptyState(ListExploreViewModel search) {
    final query = search.query;
    final hasSearch = query.hasQuery;

    return Column(
      children: [
        AppIcon(
          search.errorMessage != null ? AppIcons.alert : AppIcons.searchList,
          size: AppSizes.iconHuge,
          color: context.textTertiary,
        ),
        const SizedBox(height: AppSizes.spaceMedium),
        Text(
          _emptyMessage(search),
          textAlign: TextAlign.center,
          style: context.textTheme.bodyLarge?.copyWith(
            color: context.textSecondary,
          ),
        ),
        if (search.errorMessage != null) ...[
          const SizedBox(height: AppSizes.space),
          TextButton(
            onPressed: _viewModel.retry,
            child: Text(
              'Tekrar Dene',
              style: context.textTheme.labelLarge?.copyWith(
                color: context.accentColor,
              ),
            ),
          ),
        ] else if (hasSearch) ...[
          const SizedBox(height: AppSizes.space),
          TextButton(
            onPressed: _clearSearch,
            child: Text(
              'Aramayı Temizle',
              style: context.textTheme.labelLarge?.copyWith(
                color: context.accentColor,
              ),
            ),
          ),
        ] else if (query.hasFilters) ...[
          const SizedBox(height: AppSizes.space),
          TextButton(
            onPressed: _viewModel.clearFilters,
            child: Text(
              'Filtreleri Temizle',
              style: context.textTheme.labelLarge?.copyWith(
                color: context.accentColor,
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ----------------------------------------------------------- Filtre çubuğu

  /// Tek "Süzgeçler" düğmesi + rozet ve "Sırala"; on bir süzgeç alanı yatay
  /// çubuğa sığmıyor.
  SliverToBoxAdapter filters() {
    final activeCount = _viewModel.selection.activeCount;

    return SliverToBoxAdapter(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppPadding.primary,
          vertical: AppSizes.spaceSmall,
        ),
        color: context.backgroundColor,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _buildFilterButton(
                  icon: AppIcons.filter,
                  label: 'Filtreler',
                  isActive: activeCount > 0,
                  badge: activeCount,
                  onTap: _openFilterSheet,
                ),
                const SizedBox(width: AppSizes.spaceSmall),
                _buildFilterButton(
                  icon: AppIcons.sort,
                  label: 'Sırala',
                  isActive: !_viewModel.selection.sort.isDefault,
                  onTap: _openSortSheet,
                ),
              ],
            ),
            const SizedBox(height: AppSizes.spaceSmall),
            JobStartOnChips(
              selected: _viewModel.selection.startOn,
              onChanged: _viewModel.setStartOn,
              scrollable: true,
            ),
            if (activeCount > 0) _activeFilterChips(),
          ],
        ),
      ),
    );
  }

  /// Her çip kendi alanını temizler; sonda hepsini kaldıran çıkış.
  Widget _activeFilterChips() {
    return Padding(
      padding: const EdgeInsets.only(top: AppSizes.spaceSmall),
      child: Wrap(
        spacing: AppSizes.spaceSmall,
        runSpacing: AppSizes.spaceSmall,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final filter in _viewModel.selection.activeFilters)
            FilterPill(
              label: filter.label,
              isSelected: true,
              onRemove: () => _viewModel.removeFilter(filter.field),
            ),
          TextButton(
            onPressed: _viewModel.clearFilters,
            child: Text(
              'Tümünü Temizle',
              style: context.textTheme.labelLarge?.copyWith(
                color: context.accentColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterButton({
    required AppIconData icon,
    required String label,
    required VoidCallback onTap,
    bool isActive = false,
    int badge = 0,
  }) {
    final activeColor = context.accentColor;
    final foreground = isActive ? activeColor : context.textSecondary;

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: AppSizes.filterButton,
          padding: AppPadding.horizontalSmall,
          decoration: BoxDecoration(
            color: isActive
                ? activeColor.withValues(alpha: _activeFilterAlpha)
                : context.tileColor,
            borderRadius: AppRadius.secondaryCircular,
            border: Border.all(
              color: isActive ? activeColor : context.dividerColor,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(icon, size: AppSizes.iconSmall, color: foreground),
              const SizedBox(width: AppSizes.spaceTiny),
              Flexible(
                child: Text(
                  label,
                  style: context.textTheme.labelMedium?.copyWith(
                    color: foreground,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (badge > 0) ...[
                const SizedBox(width: AppSizes.spaceTiny),
                _badge(badge),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Vurgu "kaç tane" sorusunu yanıtlamıyor.
  Widget _badge(int count) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.spaceSmall,
        vertical: 1,
      ),
      decoration: BoxDecoration(
        color: context.accentColor,
        borderRadius: AppRadius.stadiumCircular,
      ),
      child: Text(
        '$count',
        style: context.textTheme.labelSmall?.copyWith(
          color: context.onAccentColor,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ AppBar

  SliverAppBar appBar(BuildContext context) {
    return SliverAppBar(
      pinned: true,
      floating: true,
      snap: false,
      stretch: true,
      expandedHeight: _appBarHeight,
      collapsedHeight: _appBarHeight,
      elevation: 0,
      backgroundColor: context.backgroundColor,
      surfaceTintColor: context.backgroundColor,
      clipBehavior: Clip.hardEdge,
      title: const ExploreBrandTitle(),
      centerTitle: false,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadius.secondaryBottom,
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: BoxDecoration(
            borderRadius: AppRadius.secondaryBottom,
            color: context.backgroundColor,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _searchField(),
                  const SizedBox(height: AppSizes.space),
                ],
              ),
              const SizedBox(width: AppSizes.spaceMedium),
            ],
          ),
        ),
      ),
    );
  }

  Widget _searchField() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      width: isOpen
          ? context.width - AppPadding.primary * 2
          : _collapsedSearchWidth,
      height: AppSizes.fieldHeight,
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocusNode,
        onChanged: _viewModel.setSearchText,
        style: context.textTheme.bodyLarge,
        decoration: InputDecoration(
          hintText: "İş, şirket veya konum ara...",
          hintStyle: context.textTheme.bodyLarge?.copyWith(
            color: context.textTertiary,
          ),
          filled: true,
          fillColor: isOpen ? context.tileColor : Colors.transparent,
          border: const OutlineInputBorder(
            borderRadius: AppRadius.stadiumCircular,
            borderSide: BorderSide.none,
          ),
          prefixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    Icons.close,
                    size: AppSizes.iconMedium,
                    color: context.textSecondary,
                  ),
                  onPressed: _clearSearch,
                )
              : null,
          suffixIcon: IconButton(
            icon: const AppIcon(AppIcons.search, size: AppSizes.icon),
            style: ButtonStyle(
              backgroundColor: WidgetStatePropertyAll(context.accentColor),
              padding: const WidgetStatePropertyAll(AppPadding.iconButton),
            ),
            color: context.onAccentColor,
            onPressed: () {
              if (_searchFocusNode.hasFocus) {
                _searchFocusNode.unfocus();
              } else {
                _searchFocusNode.requestFocus();
              }
            },
          ),
        ),
      ),
    );
  }
}
