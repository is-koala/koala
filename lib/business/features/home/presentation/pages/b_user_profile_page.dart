import 'package:material_ui/material_ui.dart';
import 'package:koala/business/features/home/presentation/widgets/b_candidate_reputation_section.dart';
import 'package:koala/business/features/home/presentation/widgets/b_talent_pool_button.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icon_data.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/extensions/date_extensions.dart';
import 'package:koala/product/models/report.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/block_user_action.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/profile_cover.dart';
import 'package:koala/product/widgets/report_sheet.dart';
import 'package:koala/product/widgets/availability_view.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_user_profile_viewmodel.dart';
import 'package:url_launcher/url_launcher.dart';

/// Adayın profili; durum ve yükleme [BUserProfileViewModel]'de.
class BUserProfilePage extends StatefulWidget {
  const BUserProfilePage({super.key, required this.viewModel});

  final BUserProfileViewModel viewModel;

  @override
  State<BUserProfilePage> createState() => _BUserProfilePageState();
}

class _BUserProfilePageState extends State<BUserProfilePage> {
  static const double _infoLabelWidth = 100;

  static const String _missing = '—';

  BUserProfileViewModel get _viewModel => widget.viewModel;

  bool _isOpeningCv = false;

  /// Sunucu sahipliği doğrulayıp kısa ömürlü adrese yönlendiriyor; harici
  /// tarayıcı yeterli.
  Future<void> _openCv() async {
    final url = _viewModel.cvUrl;
    if (url == null || _isOpeningCv) return;

    setState(() => _isOpeningCv = true);

    final opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );

    if (!mounted) return;
    setState(() => _isOpeningCv = false);

    if (!opened) {
      AppToast.error(context, 'Özgeçmiş açılamadı');
    }
  }

  /// Kimliksiz başvuruda çizilmez: hedefsiz şikayet `400` alırdı.
  Widget? _reportAction() {
    final userId = _viewModel.profileUserId;
    if (userId.isEmpty) return null;

    return IconButton(
      tooltip: 'Şikayet Et',
      icon: AppIcon(AppIcons.flag, color: context.textPrimary),
      onPressed: () => ReportSheet.show(
        context,
        ReportTarget.user(userId: userId, name: _viewModel.displayName),
      ),
    );
  }

  /// Engelleme; kimliksiz başvuruda çizilmez. Ekran kapanmaz: işveren başvuruyu
  /// görmeye devam etmeli.
  Widget? _blockAction() {
    final userId = _viewModel.profileUserId;
    if (userId.isEmpty) return null;

    return IconButton(
      tooltip: 'Engelle',
      icon: const AppIcon(AppIcons.userBlock, color: AppColors.danger),
      onPressed: () => BlockUserAction.confirmAndBlock(
        context,
        userId: userId,
        name: _viewModel.displayName,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => _buildPage(context),
    );
  }

  Widget _buildPage(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: MyAppbar(
        title: "Profil",
        actions: [
          if (_viewModel.poolWorker != null)
            BTalentPoolButton(worker: _viewModel.poolWorker!),
          ?_reportAction(),
          ?_blockAction(),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            _profileHeader(context),
            Padding(
              padding: AppPadding.primaryAll,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: AppSizes.spaceSmall),
                  if (_viewModel.errorMessage != null) ...[
                    _errorNotice(),
                    const SizedBox(height: AppSizes.spaceLarge),
                  ],
                  if (_viewModel.isFromApplication) ...[
                    _coverLetterSection(context),
                    const SizedBox(height: AppSizes.spaceLarge),
                  ],
                  _aboutSection(context),
                  const SizedBox(height: AppSizes.spaceLarge),
                  _infoSection(context),
                  const SizedBox(height: AppSizes.spaceLarge),
                  AvailabilityView(
                    availability: _viewModel.availability,
                    isLoading: _viewModel.isAvailabilityLoading,
                    errorMessage: _viewModel.availabilityErrorMessage,
                    onRetry: _viewModel.loadAvailability,
                  ),
                  const SizedBox(height: AppSizes.spaceLarge),
                  BCandidateReputationSection(
                    summary: _viewModel.effectiveRatingSummary,
                    summaryFailed: _viewModel.ratingSummaryFailed,
                    reviews: _viewModel.reviews,
                    badges: _viewModel.effectiveBadges,
                    badgesFailed: _viewModel.badgesFailed,
                    completedJobCount: _viewModel.completedJobCount,
                    isLoading: _viewModel.isReputationLoading,
                    errorMessage: _viewModel.reputationErrorMessage,
                    onRetry: _viewModel.loadReputation,
                  ),
                  if (_viewModel.showsCvSection) ...[
                    const SizedBox(height: AppSizes.spaceLarge),
                    _cvSection(context),
                  ],
                  const SizedBox(height: AppSizes.navBarClearance),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Profil çekilemedi şeridi; başvurudan gelen bilgiler zaten elde.
  Widget _errorNotice() {
    return Container(
      width: double.infinity,
      padding: AppPadding.chip,
      decoration: BoxDecoration(
        color: context.tileColor,
        borderRadius: AppRadius.innerCircular,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(
            AppIcons.alert,
            size: AppSizes.iconSmall,
            color: context.textTertiary,
          ),
          const SizedBox(width: AppSizes.spaceSmall),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _viewModel.errorMessage!,
                  style: context.textTheme.bodySmall?.copyWith(
                    color: context.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSizes.spaceTiny),
                GestureDetector(
                  onTap: _viewModel.loadProfile,
                  child: Text(
                    'Tekrar dene',
                    style: context.textTheme.bodySmall?.copyWith(
                      color: context.accentColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------- Kapak

  Widget _profileHeader(BuildContext context) {
    return ProfileCover(
      name: _viewModel.displayName,
      imageUrl: _viewModel.photoUrl,
      subtitle: _viewModel.jobTitle,
      location: _viewModel.profile?.locationLabel,
    );
  }

  // ------------------------------------------------------------- Bölümler

  /// Uydurulmuyor: boşsa öyle yazıyor.
  Widget _coverLetterSection(BuildContext context) {
    final notes = _viewModel.applicant?.notes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(context, 'Ön Yazı'),
        const SizedBox(height: AppSizes.spaceSmall),
        Container(
          width: double.infinity,
          padding: AppPadding.primaryAll,
          decoration: _panelDecoration(context),
          child: Text(
            notes?.isNotEmpty == true ? notes! : 'Aday bir ön yazı bırakmamış.',
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.textSecondary,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _aboutSection(BuildContext context) {
    final about = _viewModel.profile?.about;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(context, 'Hakkında'),
        const SizedBox(height: AppSizes.spaceSmall),
        Container(
          width: double.infinity,
          padding: AppPadding.primaryAll,
          decoration: _panelDecoration(context),
          child: _viewModel.isLoading
              ? _loadingLine()
              : Text(
                  about?.isNotEmpty == true
                      ? about!
                      : 'Aday profiline bir açıklama eklememiş.',
                  style: context.textTheme.bodyMedium?.copyWith(
                    color: context.textSecondary,
                    height: 1.5,
                  ),
                ),
        ),
      ],
    );
  }

  Widget _infoSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(context, 'Bilgiler'),
        const SizedBox(height: AppSizes.space),
        Container(
          width: double.infinity,
          padding: AppPadding.primaryAll,
          decoration: _panelDecoration(context),
          child: Column(
            children: [
              _infoRow(
                context,
                AppIcons.user,
                'Ad Soyad',
                _viewModel.displayName,
              ),
              _infoRow(
                context,
                AppIcons.work,
                'Meslek',
                _viewModel.jobTitle ?? _missing,
              ),
              if (_viewModel.isFromApplication)
                _infoRow(
                  context,
                  AppIcons.calendar,
                  'Başvuru Tarihi',
                  _viewModel.applicant!.applicationDateTime?.asShortDate ??
                      _missing,
                ),
              _infoRow(
                context,
                AppIcons.location,
                'Konum',
                _viewModel.profile?.locationLabel ?? _missing,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------- Özgeçmiş

  /// Bağlantı yoksa aday yüklememiş demektir.
  Widget _cvSection(BuildContext context) {
    final hasCv = _viewModel.cvUrl != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(context, 'Özgeçmiş'),
        const SizedBox(height: AppSizes.space),
        Material(
          color: context.tileColor,
          borderRadius: AppRadius.innerCircular,
          child: InkWell(
            borderRadius: AppRadius.innerCircular,
            onTap: hasCv ? _openCv : null,
            child: Padding(
              padding: AppPadding.primaryAll,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSizes.spaceSmall),
                    decoration: BoxDecoration(
                      color: context.accentColor.withValues(
                        alpha: hasCv ? 0.15 : 0.06,
                      ),
                      borderRadius: AppRadius.smallCircular,
                    ),
                    child: AppIcon(
                      AppIcons.fileText,
                      size: AppSizes.icon,
                      color: hasCv ? context.accentColor : context.textTertiary,
                    ),
                  ),
                  const SizedBox(width: AppSizes.space),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hasCv ? 'Özgeçmişi Görüntüle' : 'Özgeçmiş yok',
                          style: context.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: AppSizes.smallGap),
                        Text(
                          hasCv
                              ? 'Tarayıcıda açılır'
                              : 'Aday henüz özgeçmiş yüklememiş',
                          style: context.textTheme.labelMedium?.copyWith(
                            color: context.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_isOpeningCv)
                    SizedBox(
                      width: AppSizes.iconMedium,
                      height: AppSizes.iconMedium,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          context.accentColor,
                        ),
                      ),
                    )
                  else if (hasCv)
                    AppIcon(
                      AppIcons.arrowRight,
                      size: AppSizes.iconMedium,
                      color: context.accentColor,
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------------- Ortak parçalar

  Widget _loadingLine() {
    return Row(
      children: [
        SizedBox(
          width: AppSizes.iconMedium,
          height: AppSizes.iconMedium,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(context.accentColor),
          ),
        ),
        const SizedBox(width: AppSizes.space),
        Text(
          'Profil yükleniyor...',
          style: context.textTheme.bodyMedium?.copyWith(
            color: context.textTertiary,
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(BuildContext context, String title) =>
      Text(title, style: context.textTheme.titleMedium);

  BoxDecoration _panelDecoration(BuildContext context) => BoxDecoration(
    color: context.tileColor,
    borderRadius: AppRadius.innerCircular,
  );

  Widget _infoRow(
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
            width: _infoLabelWidth,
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
}
