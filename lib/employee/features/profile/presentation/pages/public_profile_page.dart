import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/auth/models/public_profile.dart';
import 'package:koala/employee/features/home/models/job_detail.dart';
import 'package:koala/employee/features/jobs/services/review_service.dart';
import 'package:koala/employee/features/profile/models/public_profile_args.dart';
import 'package:koala/employee/features/profile/presentation/viewmodels/public_profile_viewmodel.dart';
import 'package:koala/employee/features/profile/presentation/widgets/profile_reviews.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/models/report.dart';
import 'package:koala/product/router/employee_routes.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/empty_state.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/profile_cover.dart';
import 'package:koala/product/widgets/report_sheet.dart';

/// Başka bir kullanıcının herkese açık profili (#182): grup sohbeti katılımcısı
/// ya da bireysel ilanın işvereni.
///
/// Kapak [PublicProfileArgs] ile hemen çizilir; meslek, konum ve hakkında `GET
/// /users/{id}`'den, yorumlar sonra gelir. Profil gelmeden yorum ve ilan uçları
/// istenmez.
///
/// **Tek hata durumu:** `404` ile `403` aynı görünüyor; ileride görünürlük
/// kuralı gelirse hesabın varlığı sızmasın. Yalnız geçici hatalarda *Tekrar
/// Dene* var. Kendi kimliğiyle açılırsa profil sekmesine yönlenir. Engelleme
/// yok: sunucu grupta engeli uygulamıyor.
class PublicProfilePage extends StatefulWidget {
  const PublicProfilePage({
    super.key,
    required this.viewModel,
    this.reviewService,
  });

  final PublicProfileViewModel viewModel;

  final ReviewService? reviewService;

  static const String title = 'Profil';

  static const String unavailableTitle = 'Profil görüntülenemiyor';

  /// Kesin ret: iki sebebi de söylüyor, hangisi olduğunu söylemiyor.
  static const String unavailableNote =
      'Bu profil silinmiş ya da erişiminize kapalı olabilir.';

  static const String retryNote =
      'Profil şu an yüklenemedi. Biraz sonra tekrar deneyin.';

  static const Duration companyRevealDuration = Duration(milliseconds: 200);

  /// Başkasına konuşuyor, profilin sahibine değil.
  static const String noReviewsNote = 'Henüz değerlendirme yok.';

  @override
  State<PublicProfilePage> createState() => _PublicProfilePageState();
}

class _PublicProfilePageState extends State<PublicProfilePage> {
  PublicProfileViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    if (_viewModel.isOwnProfile) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(EmployeeRoutes.ownProfile);
      });
      return;
    }
    _viewModel.load();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => Scaffold(
        backgroundColor: context.backgroundColor,
        appBar: MyAppbar(
          title: PublicProfilePage.title,
          actions: [?_reportAction()],
        ),
        body: _body(context),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_viewModel.failure != null) return _unavailable();
    if (_viewModel.isOwnProfile ||
        (_viewModel.isLoading && _viewModel.args.name == null)) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      child: Column(
        children: [
          ProfileCover(
            name: _viewModel.displayName,
            imageUrl: _viewModel.photoUrl,
            subtitle: _viewModel.profile?.jobTitle,
            roleLabel: _viewModel.args.role.label,
            location: _viewModel.profile?.locationLabel,
          ),
          if (_viewModel.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSizes.spaceLarge),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            _sections(context, _viewModel.profile!),
        ],
      ),
    );
  }

  Widget _sections(BuildContext context, PublicProfile loaded) {
    final about = loaded.about;

    return Padding(
      padding: AppPadding.primaryAll,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _companySlot(context),
          if (about != null && about.isNotEmpty) ...[
            _aboutSection(context, about),
            const SizedBox(height: AppSizes.spaceLarge),
          ],
          ProfileReviews(
            userId: _viewModel.args.userId,
            service: widget.reviewService,
            emptyMessage: PublicProfilePage.noReviewsNote,
            // Özet profil yanıtında geldi.
            summary: _viewModel.ratingSummary,
          ),
          const SizedBox(height: AppSizes.spaceLarge),
        ],
      ),
    );
  }

  Widget _aboutSection(BuildContext context, String about) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Hakkında',
          style: context.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: AppSizes.spaceSmall),
        Container(
          width: double.infinity,
          padding: AppPadding.primaryAll,
          decoration: BoxDecoration(
            color: context.tileColor,
            borderRadius: AppRadius.innerCircular,
          ),
          child: Text(
            about,
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.textSecondary,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _companyRow(BuildContext context, JobCompany company) {
    return Material(
      color: context.tileColor,
      borderRadius: AppRadius.innerCircular,
      child: InkWell(
        key: const ValueKey('public-profile-company'),
        borderRadius: AppRadius.innerCircular,
        onTap: () => context.push('/company-detail', extra: company.id),
        child: Padding(
          padding: AppPadding.primaryAll,
          child: Row(
            children: [
              AppIcon(
                AppIcons.building,
                size: AppSizes.iconMedium,
                color: context.accentColor,
              ),
              const SizedBox(width: AppSizes.space),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Şirket',
                      style: context.textTheme.labelMedium?.copyWith(
                        color: context.textTertiary,
                      ),
                    ),
                    const SizedBox(height: AppSizes.smallGap),
                    Text(
                      company.name,
                      style: context.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: context.accentColor,
                      ),
                    ),
                  ],
                ),
              ),
              AppIcon(
                AppIcons.arrowRight,
                size: AppSizes.iconMedium,
                color: context.accentColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Şirket satırının yeri: geç gelen satır içeriği aşağı sıçratmasın diye
  /// boyut animasyonla açılıyor.
  Widget _companySlot(BuildContext context) {
    final found = _viewModel.company;

    return AnimatedSize(
      duration: PublicProfilePage.companyRevealDuration,
      alignment: Alignment.topCenter,
      child: found == null
          ? const SizedBox(width: double.infinity)
          : Column(
              children: [
                _companyRow(context, found),
                const SizedBox(height: AppSizes.spaceLarge),
              ],
            ),
    );
  }

  /// Şikayet yalnız profil geldikten sonra: önce açılsa ve profil `404` dönse
  /// kullanıcı var olmayan birini bildirmiş olurdu.
  Widget? _reportAction() {
    if (_viewModel.profile == null ||
        _viewModel.failure != null ||
        _viewModel.isOwnProfile) {
      return null;
    }

    return IconButton(
      tooltip: 'Şikayet Et',
      icon: AppIcon(AppIcons.flag, color: context.textPrimary),
      onPressed: () => ReportSheet.show(
        context,
        ReportTarget.user(
          userId: _viewModel.args.userId,
          name: _viewModel.displayName,
        ),
      ),
    );
  }

  /// Kesin retlerde tekrar deneme yok; düğme geçicilik ima ederdi.
  Widget _unavailable() {
    return EmptyState(
      icon: AppIcons.user,
      title: PublicProfilePage.unavailableTitle,
      description: _viewModel.isRefused
          ? PublicProfilePage.unavailableNote
          : PublicProfilePage.retryNote,
      action: _viewModel.isRefused
          ? null
          : OutlinedButton(
              onPressed: _viewModel.load,
              child: const Text('Tekrar Dene'),
            ),
    );
  }
}
