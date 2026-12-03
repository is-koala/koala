import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:koala/employee/features/auth/models/current_user.dart';
import 'package:koala/employee/features/auth/models/pending_verification.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/employee/features/profile/presentation/widgets/profile_avatar.dart';
import 'package:koala/employee/features/settings/models/identity_review.dart';
import 'package:koala/employee/features/settings/presentation/providers/identity_review_provider.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/features/account/account_routes.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/product/widgets/form_page_body.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/button_navbar.dart';
import 'package:koala/product/widgets/locked_field.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/my_textfield.dart';
import 'package:koala/product/widgets/settings_hint.dart';
import 'package:provider/provider.dart';

part 'account_info_pagemodel.dart';

/// Hesap bilgileri. Çalışana özgü alanlar yalnız `isEmployer == false` iken.
/// Kimliği doğrulanmış kullanıcının adı çipten geliyor ve sunucu değişikliği
/// reddediyor (#151); o zaman [LockedField] olarak çiziliyor.
class AccountInfoPage extends StatefulWidget {
  const AccountInfoPage({super.key});

  static const String title = 'Hesabı Düzenle';

  @override
  State<AccountInfoPage> createState() => _AccountInfoPageState();
}

class _AccountInfoPageState extends AccountInfoPagemodel {
  static const double _avatarSize = 100;

  static const double _aboutHeight = 120;

  static const double _multilineHeight = 90;

  @override
  Widget build(BuildContext context) {
    final isSaving = context.watch<UserProvider>().isLoading;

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
      review: context.watch<IdentityReviewProvider>().review,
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
    final visibleUser = context.watch<UserProvider>().requireUser;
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
