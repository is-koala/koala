import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:koala/employee/features/auth/models/current_user.dart';
import 'package:koala/employee/features/auth/models/pending_verification.dart';
import 'package:koala/employee/features/profile/presentation/widgets/profile_avatar.dart';
import 'package:koala/employee/features/settings/models/identity_review.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/features/account/account_routes.dart';
import 'package:koala/product/features/account/presentation/viewmodels/account_info_viewmodel.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/product/widgets/form_page_body.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/button_navbar.dart';
import 'package:koala/product/widgets/locked_field.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/my_textfield.dart';
import 'package:koala/product/widgets/settings_hint.dart';

/// Hesap bilgileri. Çalışana özgü alanlar yalnız `isEmployer == false` iken.
/// Kimliği doğrulanmış kullanıcının adı çipten geliyor ve sunucu değişikliği
/// reddediyor (#151); o zaman [LockedField] olarak çiziliyor.
class AccountInfoPage extends StatefulWidget {
  const AccountInfoPage({super.key, required this.viewModel});

  final AccountInfoViewModel viewModel;

  static const String title = 'Hesabı Düzenle';

  @override
  State<AccountInfoPage> createState() => _AccountInfoPageState();
}

class _AccountInfoPageState extends State<AccountInfoPage> {
  static const double _avatarSize = 100;

  static const double _aboutHeight = 120;

  static const double _multilineHeight = 90;

  AccountInfoViewModel get _viewModel => widget.viewModel;

  CurrentUser get user => _viewModel.user;

  bool get canEditName => _viewModel.canEditName;

  bool get showsWorkerFields => _viewModel.showsWorkerFields;

  late TextEditingController firstNameController;
  late TextEditingController lastNameController;
  late TextEditingController occupationController;
  late TextEditingController phoneController;
  late TextEditingController emailController;
  late TextEditingController locationController;
  late TextEditingController ibanController;
  late TextEditingController aboutController;
  late TextEditingController qualificationsController;
  late TextEditingController interestsController;

  @override
  void initState() {
    super.initState();

    firstNameController = TextEditingController(text: user.firstName);
    lastNameController = TextEditingController(text: user.lastName);
    occupationController = TextEditingController(text: user.jobTitle ?? '');
    phoneController = TextEditingController(text: user.phoneNumber ?? '');
    emailController = TextEditingController(text: user.email);
    locationController = TextEditingController(
      text: user.address?.shortLabel ?? '',
    );
    // IBAN maskeli geliyor; maske alana yazılsa kaydedince IBAN diye
    // gönderilirdi. Alan boş açılır, maske ipucu olur.
    ibanController = TextEditingController();
    aboutController = TextEditingController(text: user.about ?? '');
    qualificationsController = TextEditingController(
      text: user.qualifications ?? '',
    );
    interestsController = TextEditingController(text: user.interests ?? '');
  }

  @override
  void dispose() {
    firstNameController.dispose();
    lastNameController.dispose();
    occupationController.dispose();
    phoneController.dispose();
    emailController.dispose();
    locationController.dispose();
    ibanController.dispose();
    aboutController.dispose();
    qualificationsController.dispose();
    interestsController.dispose();
    super.dispose();
  }

  Future<void> pickProfilePicture() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 88,
      maxWidth: 1600,
    );
    if (image == null || !mounted) return;

    final result = await _viewModel.uploadProfilePicture(image.path);
    if (!mounted) return;
    switch (result) {
      case Ok():
        AppToast.success(context, 'Profil fotoğrafınız güncellendi.');
      case Failure(:final error):
        AppToast.error(context, error.message);
    }
  }

  Future<void> save() async {
    final result = await _viewModel.save((
      firstName: firstNameController.text,
      lastName: lastNameController.text,
      jobTitle: occupationController.text,
      phoneNumber: phoneController.text,
      email: emailController.text,
      iban: ibanController.text,
      about: aboutController.text,
      qualifications: qualificationsController.text,
      interests: interestsController.text,
    ));
    if (!mounted) return;

    switch (result) {
      case Failure(:final error):
        AppToast.error(context, error.message);
      case Ok(value: final pending) when pending.isEmpty:
        AppToast.success(context, "Profiliniz güncellendi.");
        context.pop();
      case Ok(value: final pending):
        await _collectVerifications(pending);
    }
  }

  /// Bekleyen doğrulamaları sırayla kod ekranına götürür (tek `PATCH` hem
  /// telefonu hem e-postayı değiştirebilir). Kullanıcı vazgeçerse sıra kesilir.
  Future<void> _collectVerifications(List<PendingVerification> pending) async {
    for (final verification in pending) {
      final verified = await context.push<bool>(
        AccountRoutes.verification,
        extra: verification,
      );
      if (!mounted) return;
      if (verified != true) break;
    }

    if (!mounted) return;
    _syncVerifiedFields();
  }

  /// Kontrolcüler bir kez dolduruluyor; doğrulamadan sonra güncel değerler
  /// buradan yansır.
  void _syncVerifiedFields() {
    final refreshed = _viewModel.user;

    setState(() {
      emailController.text = refreshed.email;
      phoneController.text = refreshed.phoneNumber ?? '';
    });
  }

  Future<void> openAddress() async {
    await context.push(AccountRoutes.address);
    if (!mounted) return;
    setState(() => locationController.text = user.address?.shortLabel ?? '');
  }

  /// Doğrulama adı soyadı kilitleyip NVİ'deki haliyle yazıyor; yalnız bu iki
  /// alan tazeleniyor, öbür alanlardaki kaydedilmemiş düzenleme kalıyor.
  Future<void> openIdentityVerification() async {
    await context.push('/identity-verification');
    if (!mounted) return;
    setState(() {
      firstNameController.text = user.firstName;
      lastNameController.text = user.lastName;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => _scaffold(),
    );
  }

  Widget _scaffold() {
    final isSaving = _viewModel.isSaving;

    return Scaffold(
      appBar: MyAppbar(title: AccountInfoPage.title),
      bottomNavigationBar: ButtonNavbar(
        onPressed: isSaving ? null : save,
        title: "Kaydet",
        isLoading: isSaving,
      ),
      body: FormPageBody(
        child: Padding(
          padding: AppPadding.primaryAll,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: _avatar()),
              const SizedBox(height: AppSizes.sectionSpace),
              ..._nameFields(),
              if (showsWorkerFields) ...[
                const SizedBox(height: AppSizes.spaceMedium),
                MyTextfield(
                  labelText: "Meslek",
                  controller: occupationController,
                ),
              ],
              const SizedBox(height: AppSizes.spaceMedium),
              MyTextfield(
                labelText: "Telefon",
                controller: phoneController,
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: AppSizes.spaceMedium),
              MyTextfield(
                labelText: "E-posta",
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
              ),
              SettingsHint(
                "Telefonunuzu ya da e-postanızı değiştirirseniz yeni değere "
                "bir kod gönderiyoruz; kodu girene kadar eskisi geçerli "
                "kalıyor.",
              ),
              const SizedBox(height: AppSizes.spaceMedium),
              // Adres kendi ekranında: uç toptan yazıyor ve onaylı koordinat
              // istiyor.
              _addressRow(),
              const SizedBox(height: AppSizes.spaceMedium),
              _identityRow(),
              if (showsWorkerFields) ..._workerFields(),
              const SizedBox(height: AppSizes.sectionSpace),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _nameFields() {
    if (canEditName) {
      return [
        MyTextfield(labelText: "Ad", controller: firstNameController),
        const SizedBox(height: AppSizes.spaceMedium),
        MyTextfield(labelText: "Soyad", controller: lastNameController),
      ];
    }

    return [
      LockedField(label: 'Ad', value: user.firstName),
      const SizedBox(height: AppSizes.spaceMedium),
      LockedField(label: 'Soyad', value: user.lastName),
      SettingsHint(
        "Kimliğiniz doğrulandığı için ad ve soyad değiştirilemiyor.",
      ),
    ];
  }

  List<Widget> _workerFields() {
    return [
      const SizedBox(height: AppSizes.spaceMedium),
      MyTextfield(
        labelText: "IBAN",
        controller: ibanController,
        keyboardType: TextInputType.text,
      ),
      SettingsHint(
        user.maskedIban == null
            ? "İşe başvurabilmeniz için ücretinizi alacağınız IBAN'ı "
                  "eklemeniz gerekiyor."
            : "Kayıtlı: ${user.maskedIban}. Değiştirmek "
                  "istemiyorsanız boş bırakın.",
      ),
      const SizedBox(height: AppSizes.spaceMedium),
      _aboutTextField(),
      const SizedBox(height: AppSizes.spaceMedium),
      MyTextfield(
        labelText: "Yetkinlikler",
        controller: qualificationsController,
        expands: true,
        height: _multilineHeight,
      ),
      SettingsHint(
        "Yaptığınız işte öne çıkan taraflarınız. İşveren başvurunuzda "
        "bunları görüyor.",
      ),
      const SizedBox(height: AppSizes.spaceMedium),
      MyTextfield(
        labelText: "İlgi alanları",
        controller: interestsController,
        expands: true,
        height: _multilineHeight,
      ),
    ];
  }

  Widget _addressRow() {
    final label = locationController.text;

    return _linkRow(
      key: const ValueKey('account-address-row'),
      label: "Adres",
      value: label.isEmpty ? "Eklenmedi" : label,
      isMissing: label.isEmpty,
      onTap: openAddress,
    );
  }

  /// Kimlik satırı. Doğrulanmamışsa incelemenin durumunu gösterir ve kimlik
  /// ekranını açar.
  Widget _identityRow() {
    final status = IdentityStatus.resolve(
      identityVerified: user.identityVerified,
      review: _viewModel.identityReview,
    );

    return switch (status) {
      IdentityStatus.verified => _linkRow(
        label: "Kimlik",
        value: "Doğrulandı",
        isMissing: false,
        onTap: null,
      ),
      IdentityStatus.pending => _linkRow(
        label: "Kimlik",
        value: "İncelemede",
        isMissing: false,
        onTap: openIdentityVerification,
      ),
      IdentityStatus.rejected => _linkRow(
        label: "Kimlik",
        value: "Reddedildi",
        isMissing: true,
        onTap: openIdentityVerification,
      ),
      IdentityStatus.unverified => _linkRow(
        label: "Kimlik",
        value: "Doğrulanmadı",
        isMissing: true,
        onTap: openIdentityVerification,
      ),
    };
  }

  /// Eksik bilgi vurgulu: adres ve kimlik çalışanda başvurunun, işverende
  /// ödemenin ön koşulu.
  Widget _linkRow({
    Key? key,
    required String label,
    required String value,
    required bool isMissing,
    required VoidCallback? onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: AppRadius.innerCircular,
      child: Container(
        width: double.infinity,
        padding: AppPadding.primaryAll,
        decoration: BoxDecoration(
          borderRadius: AppRadius.innerCircular,
          border: Border.all(
            color: isMissing ? AppColors.warning : context.dividerColor,
          ),
        ),
        child: Row(
          children: [
            Text(
              label,
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.textSecondary,
              ),
            ),
            const Spacer(),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                overflow: TextOverflow.ellipsis,
                style: context.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: isMissing ? AppColors.warning : context.textPrimary,
                ),
              ),
            ),
            if (onTap != null)
              Icon(Icons.chevron_right, color: context.textTertiary),
          ],
        ),
      ),
    );
  }

  Widget _avatar() {
    final visibleUser = _viewModel.user;
    return GestureDetector(
      key: const ValueKey('profile-picture-picker'),
      onTap: pickProfilePicture,
      child: Stack(
        children: [
          ProfileAvatar(
            imageUrl: visibleUser.profilePictureUrl,
            size: _avatarSize,
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(AppSizes.spaceTiny),
              decoration: BoxDecoration(
                color: context.accentColor,
                shape: BoxShape.circle,
              ),
              child: AppIcon(
                AppIcons.camera,
                color: context.onAccentColor,
                size: AppSizes.iconSmall,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _aboutTextField() {
    return MyTextfield(
      labelText: "Hakkımda",
      controller: aboutController,
      height: _aboutHeight,
      expands: true,
      // Tam yuvarlak köşe bu yükseklikte metni sıkıştırıyor.
      borderRadius: AppRadius.innerCircular,
    );
  }
}
