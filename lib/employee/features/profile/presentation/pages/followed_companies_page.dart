import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/profile/models/followed_company.dart';
import 'package:koala/employee/features/profile/presentation/viewmodels/followed_companies_viewmodel.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/empty_state.dart';
import 'package:koala/product/widgets/my_appbar.dart';

/// Takip edilen şirketler. Takibi bırakmak burada yok, şirket ekranında; iki
/// doğruluk kaynağı olmasın.
class FollowedCompaniesPage extends StatefulWidget {
  const FollowedCompaniesPage({super.key, required this.viewModel});

  final FollowedCompaniesViewModel viewModel;

  @override
  State<FollowedCompaniesPage> createState() => _FollowedCompaniesPageState();
}

class _FollowedCompaniesPageState extends State<FollowedCompaniesPage> {
  final ScrollController _controller = ScrollController();

  static const double _loadMoreThreshold = 240;

  static const double _logoBox = 48;

  FollowedCompaniesViewModel get _viewModel => widget.viewModel;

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
    if (remaining <= _loadMoreThreshold) _viewModel.loadMore();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: const MyAppbar(title: 'Takip Ettiklerim'),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) => _body(),
      ),
    );
  }

  Widget _body() {
    final companies = _viewModel.companies;
    if (_viewModel.isLoading && companies.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (companies.isEmpty && _viewModel.errorMessage != null) {
      return EmptyState(
        icon: AppIcons.alert,
        title: 'Liste açılamadı',
        description: _viewModel.errorMessage!,
        action: TextButton(
          onPressed: _viewModel.load,
          child: const Text('Tekrar Dene'),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _viewModel.refresh,
      child: companies.isEmpty
          ? const EmptyState(
              icon: AppIcons.building,
              title: 'Takip ettiğin şirket yok',
              description:
                  'Bir şirketi takip ettiğinde yeni ilanları için '
                  'bildirim alırsın.',
            )
          : ListView.builder(
              controller: _controller,
              padding: const EdgeInsets.only(
                top: AppSizes.spaceSmall,
                bottom: AppSizes.space,
              ),
              itemCount: companies.length + (_viewModel.isLast ? 0 : 1),
              itemBuilder: (context, index) {
                if (index >= companies.length) {
                  return const Padding(
                    padding: AppPadding.primaryAll,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                return _tile(companies[index]);
              },
            ),
    );
  }

  Widget _tile(FollowedCompany company) {
    return ListTile(
      contentPadding: AppPadding.tile,
      leading: _logo(company),
      title: Text(
        company.name,
        style: context.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${company.followerCount} takipçi',
        style: context.textTheme.labelMedium?.copyWith(
          color: context.textTertiary,
        ),
      ),
      onTap: () => context.push('/company-detail', extra: company.companyId),
    );
  }

  Widget _logo(FollowedCompany company) {
    final logoUrl = company.logoUrl;

    if (logoUrl != null && logoUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: AppRadius.innerCircular,
        child: Image.network(
          logoUrl,
          width: _logoBox,
          height: _logoBox,
          fit: BoxFit.cover,
          // Logo açılmazsa harf kutusuna düşülür.
          errorBuilder: (_, _, _) => _logoFallback(company),
        ),
      );
    }

    return _logoFallback(company);
  }

  Widget _logoFallback(FollowedCompany company) {
    return Container(
      width: _logoBox,
      height: _logoBox,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.accentColor.withValues(
          alpha: AppColors.surfaceTintAlpha,
        ),
        borderRadius: AppRadius.innerCircular,
      ),
      child: AppIcon(
        AppIcons.building,
        size: AppSizes.icon,
        color: context.accentColor,
      ),
    );
  }
}
