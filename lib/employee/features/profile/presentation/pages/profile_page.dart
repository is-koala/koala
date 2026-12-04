import 'package:material_ui/material_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/auth/models/current_user.dart';
import 'package:koala/employee/features/auth/models/experience.dart';
import 'package:koala/employee/features/auth/models/user_badge.dart';
import 'package:koala/employee/features/auth/models/education.dart';
import 'package:koala/employee/features/profile/presentation/viewmodels/profile_viewmodel.dart';
import 'package:koala/employee/features/profile/presentation/widgets/education_sheet.dart';
import 'package:koala/employee/features/profile/presentation/widgets/cv_actions_sheet.dart';
import 'package:koala/employee/features/profile/presentation/widgets/timeline_card.dart';
import 'package:koala/employee/features/profile/presentation/widgets/profile_avatar.dart';
import 'package:koala/employee/features/profile/presentation/widgets/experience_sheet.dart';
import 'package:koala/employee/features/profile/presentation/widgets/profile_reviews.dart';
import 'package:koala/employee/features/jobs/services/review_service.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/features/account/account_routes.dart';
import 'package:koala/product/utils/command.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/confirm_dialog.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/availability_view.dart';
import 'package:koala/product/widgets/identity_status_badge.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.viewModel, this.reviewService});

  final ProfileViewModel viewModel;

  /// Testlerde sahte sunucu; üretimde `null`.
  final ReviewService? reviewService;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage>
    with AutomaticKeepAliveClientMixin<ProfilePage> {
  static const double _avatarSize = 100;

  static const double _badgeStripHeight = 150;

  static const double _bottomClearance = AppSizes.navBarClearance;

  static const double _errorIconSize = 64;

  ProfileViewModel get _viewModel => widget.viewModel;

  /// Sekme değişince sayfa yeniden kurulmasın; kaydırma konumu da korunur.
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _viewModel.uploadCv.addListener(_onUploadCvResult);
    _viewModel.deleteCv.addListener(_onDeleteCvResult);
    for (final command in _viewModel.recordCommands) {
      command.addListener(() => _onRecordResult(command));
    }
    // Sayfa `PageView`'da bir kez kurulup canlı kalıyor; yükleme tek sefer.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.afterRouteTransition(_viewModel.load);
    });
  }

  @override
  void dispose() {
    _viewModel.uploadCv.removeListener(_onUploadCvResult);
    _viewModel.deleteCv.removeListener(_onDeleteCvResult);
    super.dispose();
  }

  void _onUploadCvResult() =>
      _toastResult(_viewModel.uploadCv, success: 'Özgeçmişin yüklendi.');

  void _onDeleteCvResult() =>
      _toastResult(_viewModel.deleteCv, success: 'Özgeçmişin kaldırıldı.');

  void _onRecordResult(Command<String> command) {
    final message = command.result?.valueOrNull;
    _toastResult(command, success: message ?? '');
  }

  void _toastResult<T>(Command<T> command, {required String success}) {
    final result = command.result;
    if (result == null || !mounted) return;
    command.clearResult();
    switch (result) {
      case Ok():
        AppToast.success(context, success);
      case Failure(:final error):
        AppToast.error(context, error.message);
    }
  }

  Future<void> _navigateToAccountInfo() async {
    await context.push(AccountRoutes.accountInfo);
    if (mounted) await _viewModel.refreshUser();
  }

  Future<void> _openSettings() async {
    await context.push('/settings');
    if (mounted) await _viewModel.refreshUser();
  }

  Future<void> _pickCv() async {
    final selection = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'doc', 'docx'],
    );
    final path = selection?.path;
    if (path == null || !mounted) return;
    await _viewModel.uploadCv.execute(path);
  }

  Future<void> _showCvActions(CurrentUser user) {
    final hasCv = user.cvUrl?.isNotEmpty ?? false;
    return CvActionsSheet.show(
      context,
      hasCv: hasCv,
      onUpload: _pickCv,
      onDelete: _viewModel.deleteCv.execute,
    );
  }

  /// Not ortalaması girilmemişse yazılmaz; "0.0" kötü not gibi okunur.
  String _educationDuration(Education education) {
    final parts = <String>[
      education.durationLabel,
      education.type.displayName,
      if (education.gpa != null) 'GNO ${education.gpa!.toStringAsFixed(2)}',
    ];

    return parts.where((part) => part.isNotEmpty).join(' · ');
  }

  Future<void> _addEducation() async {
    final form = await EducationSheet.show(context);
    if (form == null || !mounted) return;
    await _viewModel.addEducation.execute(form);
  }

  Future<void> _editEducation(Education education) async {
    final form = await EducationSheet.show(context, initial: education);
    if (form == null || !mounted) return;
    await _viewModel.updateEducation.execute((education, form));
  }

  /// Geri alınamadığı için önce onay.
  Future<void> _deleteEducation(Education education) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Eğitimi sil',
      message:
          '"${education.universityName ?? 'Bu kayıt'}" silinecek ve geri '
          'alınamayacak.',
      actionLabel: 'Sil',
    );
    if (confirmed != true || !mounted) return;
    await _viewModel.deleteEducation.execute(education);
  }

  Future<void> _addExperience() async {
    final form = await ExperienceSheet.show(context);
    if (form == null || !mounted) return;
    await _viewModel.addExperience.execute(form);
  }

  Future<void> _editExperience(Experience experience) async {
    final form = await ExperienceSheet.show(context, initial: experience);
    if (form == null || !mounted) return;
    await _viewModel.updateExperience.execute((experience, form));
  }

  /// Geri alınamadığı için önce onay.
  Future<void> _deleteExperience(Experience experience) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Deneyimi sil',
      message: '"${experience.title}" kaydı silinecek ve geri alınamayacak.',
      actionLabel: 'Sil',
    );
    if (confirmed != true || !mounted) return;
    await _viewModel.deleteExperience.execute(experience);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return Scaffold(
      appBar: MyAppbar(
        title: "Profilim",
        isLarge: true,
        showBackButton: false,
        actions: [
          IconButton(
            onPressed: () => context.push('/followed-companies'),
            icon: AppIcon(AppIcons.building, color: context.textPrimary),
            tooltip: 'Takip ettiklerim',
          ),
          IconButton(
            onPressed: _openSettings,
            icon: AppIcon(AppIcons.settings, color: context.textPrimary),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) => switch ((
          _viewModel.user,
          _viewModel.userLoading,
          _viewModel.userError,
        )) {
          (null, true, _) => const Center(child: CircularProgressIndicator()),
          (null, _, final String message) => _errorState(message),
          (null, _, _) => const SizedBox.shrink(),
          (final CurrentUser value, _, _) => _content(value),
        },
      ),
    );
  }

  Widget _errorState(String message) {
    return Center(
      child: Padding(
        padding: AppPadding.primaryAll,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              AppIcons.alert,
              size: _errorIconSize,
              color: context.dividerColor,
            ),
            const SizedBox(height: AppSizes.spaceMedium),
            Text(
              message,
              textAlign: TextAlign.center,
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.textSecondary,
              ),
            ),
            const SizedBox(height: AppSizes.spaceMedium),
            OutlinedButton(
              onPressed: _viewModel.retryUser,
              child: const Text("Tekrar Dene"),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(CurrentUser user) {
    return RefreshIndicator(
      onRefresh: _viewModel.refresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Padding(
          padding: AppPadding.primaryAll,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              profileHeader(user),
              const SizedBox(height: AppSizes.spaceLarge),
              ProfileReviews(userId: user.id, service: widget.reviewService),
              const SizedBox(height: AppSizes.spaceLarge),
              aboutProfile(user),
              const SizedBox(height: AppSizes.spaceLarge),
              cvArea(user),
              const SizedBox(height: AppSizes.spaceLarge),
              rosettes(user),
              AvailabilityView(
                availability: _viewModel.availability,
                isLoading: _viewModel.availabilityLoading,
                errorMessage: _viewModel.availabilityError,
                onRetry: _viewModel.retryAvailability,
                onEdit: () => context.push('/availability'),
              ),
              const SizedBox(height: AppSizes.spaceLarge),
              experienceSection(user),
              const SizedBox(height: AppSizes.spaceMedium),
              educationSection(user),
              const SizedBox(height: _bottomClearance),
            ],
          ),
        ),
      ),
    );
  }

  Widget editProfileButton(CurrentUser user) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _navigateToAccountInfo,
        icon: const AppIcon(AppIcons.edit, size: AppSizes.iconSmall),
        label: const Text("Profili Düzenle"),
        style: OutlinedButton.styleFrom(
          foregroundColor: context.accentColor,
          side: BorderSide(color: context.accentColor),
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadius.innerCircular,
          ),
          padding: const EdgeInsets.symmetric(vertical: AppSizes.space),
          textStyle: context.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  /// Rozeti olmayana boş şerit yerine bölüm hiç çizilmez; yokluk vurgulanmasın.
  Widget rosettes(CurrentUser user) {
    if (user.badges.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle("Rozetler"),
        SizedBox(
          height: _badgeStripHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: user.badges.length,
            separatorBuilder: (_, _) =>
                const SizedBox(width: AppSizes.spaceSmall),
            itemBuilder: (context, index) => _badge(user.badges[index]),
          ),
        ),
        const SizedBox(height: AppSizes.spaceLarge),
      ],
    );
  }

  /// Uygulamada yalnız Gezgin altın/gümüş görseli var; diğerleri sunucu
  /// ikonuna, o da yoksa ada düşer, rozet hiç görünmez olmasın.
  Widget _badge(UserBadge badge) {
    final asset = badge.localAsset;
    final url = badge.iconUrl;

    final Widget visual;
    if (asset != null) {
      visual = Image.asset(asset);
    } else if (url != null && url.isNotEmpty) {
      visual = Image.network(
        url,
        errorBuilder: (_, _, _) => _badgeFallback(badge),
      );
    } else {
      visual = _badgeFallback(badge);
    }

    return Tooltip(message: badge.description ?? badge.name, child: visual);
  }

  Widget _badgeFallback(UserBadge badge) {
    return Center(
      child: Text(
        badge.name,
        textAlign: TextAlign.center,
        style: context.textTheme.bodySmall?.copyWith(
          color: context.textSecondary,
        ),
      ),
    );
  }

  /// Boşken de çiziliyor: yoksa kullanıcı deneyim ekleyebileceğini fark etmez.
  Widget experienceSection(CurrentUser user) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _sectionTitle("Tecrübe"),
            const Spacer(),
            IconButton(
              onPressed: _addExperience,
              icon: Icon(Icons.add, color: context.accentColor),
              tooltip: 'Deneyim ekle',
            ),
          ],
        ),
        const SizedBox(height: AppSizes.spaceTiny),
        if (user.experiences.isEmpty)
          Text(
            'Henüz bir deneyim eklemedin.',
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.textTertiary,
            ),
          )
        else
          ...user.experiences.asMap().entries.map((entry) {
            final experience = entry.value;
            return TimelineCard(
              title: experience.title,
              subtitle: experience.subtitle,
              duration: experience.durationLabel,
              description: experience.description ?? '',
              isLast: entry.key == user.experiences.length - 1,
              onEdit: () => _editExperience(experience),
              onDelete: () => _deleteExperience(experience),
            );
          }),
      ],
    );
  }

  /// Deneyimle aynı: boşken de çiziliyor.
  Widget educationSection(CurrentUser user) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _sectionTitle("Eğitim"),
            const Spacer(),
            IconButton(
              onPressed: _addEducation,
              icon: Icon(Icons.add, color: context.accentColor),
              tooltip: 'Eğitim ekle',
            ),
          ],
        ),
        const SizedBox(height: AppSizes.spaceTiny),
        if (user.educations.isEmpty)
          Text(
            'Henüz bir eğitim eklemedin.',
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.textTertiary,
            ),
          )
        else
          ...user.educations.asMap().entries.map((entry) {
            final education = entry.value;
            return TimelineCard(
              title: education.universityName ?? 'Üniversite',
              subtitle: education.subtitle,
              subtitleIcon: Icons.school,
              duration: _educationDuration(education),
              description: '',
              isLast: entry.key == user.educations.length - 1,
              onEdit: () => _editEducation(education),
              onDelete: () => _deleteEducation(education),
            );
          }),
      ],
    );
  }

  Column aboutProfile(CurrentUser user) {
    final about = user.about;
    final isEmpty = about == null || about.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle("Hakkımda"),
        const SizedBox(height: AppSizes.spaceTiny),
        Text(
          isEmpty ? "Henüz bir tanıtım yazısı eklemedin." : about,
          style: context.textTheme.bodyMedium?.copyWith(
            color: isEmpty ? context.textTertiary : null,
          ),
        ),
        // Yetkinlik ve ilgi alanı **boşken çizilmiyor**: isteğe bağlılar, üç
        // boş başlık eksiklik hissi verir.
        ?_textSection("Yetkinlikler", user.qualifications),
        ?_textSection("İlgi Alanları", user.interests),
      ],
    );
  }

  Widget? _textSection(String title, String? value) {
    if (value == null || value.trim().isEmpty) return null;

    return Padding(
      padding: const EdgeInsets.only(top: AppSizes.spaceMedium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(title),
          const SizedBox(height: AppSizes.spaceTiny),
          Text(value, style: context.textTheme.bodyMedium),
        ],
      ),
    );
  }

  Widget cvArea(CurrentUser user) {
    return InkWell(
      key: const ValueKey('cv-actions'),
      onTap: () => _showCvActions(user),
      borderRadius: AppRadius.smallCircular,
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: AppSizes.spaceSmall,
          horizontal: AppSizes.spaceLarge,
        ),
        decoration: BoxDecoration(
          color: context.accentColor,
          borderRadius: AppRadius.smallCircular,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Özgeçmiş",
                  style: context.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: context.onAccentColor,
                  ),
                ),
                Text(
                  user.cvUrl == null || user.cvUrl!.isEmpty
                      ? "Henüz yüklenmedi"
                      : "Yüklendi",
                  style: context.textTheme.bodyMedium?.copyWith(
                    color: context.onAccentColor,
                  ),
                ),
              ],
            ),
            AppIcon(AppIcons.attachment, color: context.onAccentColor),
          ],
        ),
      ),
    );
  }

  Row profileHeader(CurrentUser user) {
    final location = user.address?.shortLabel;
    final occupation = user.jobTitle;

    return Row(
      children: [
        ProfileAvatar(imageUrl: user.profilePictureUrl, size: _avatarSize),
        const SizedBox(width: AppSizes.spaceLarge),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.fullName,
                style: context.textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (occupation != null && occupation.isNotEmpty)
                Text(occupation, style: context.textTheme.bodyMedium),
              if (location != null)
                Text(location, style: context.textTheme.bodyMedium),
              const SizedBox(height: AppSizes.spaceSmall),
              // Başvurunun ilk şartı; kullanıcı nerede durduğunu her açılışta
              // görsün.
              IdentityStatusBadge(user: user),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(String title) => Text(
    title,
    style: context.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
  );
}
