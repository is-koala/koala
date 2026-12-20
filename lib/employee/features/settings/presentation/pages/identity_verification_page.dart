import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/auth/presentation/widgets/auth_divider.dart';
import 'package:koala/employee/features/settings/models/identity_chip_result.dart';
import 'package:koala/employee/features/settings/models/identity_declaration.dart';
import 'package:koala/employee/features/settings/presentation/pages/identity_chip_page.dart';
import 'package:koala/employee/features/settings/presentation/widgets/identity_chip_card.dart';
import 'package:koala/employee/features/settings/presentation/widgets/identity_declaration_fields.dart';
import 'package:koala/employee/features/settings/presentation/widgets/identity_photo_path_card.dart';
import 'package:koala/product/widgets/locked_field.dart';
import 'package:koala/product/widgets/settings_hint.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/extensions/date_extensions.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/button_navbar.dart';
import 'package:koala/product/widgets/form_page_body.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/employee/features/settings/presentation/viewmodels/identity_verification_viewmodel.dart';
import 'package:koala/product/utils/result.dart';

/// Kimlik doğrulamanın giriş ekranı; başvurunun ilk şartı.
///
/// Açılışta yol seçilir ([IdentityVerificationViewModel.enter]): bekleyen ya da
/// onaylı inceleme varsa, iOS'ta (çip okuma bu sürümde yok) ya da NFC yoksa
/// **doğrudan fotoğraf akışı**. Aksi hâlde tepede fotoğraf yolu, altında çip
/// kartı ve beyan formu.
///
/// Çip okunduğunda beş alan kanıttan türer ve salt okunur; elle düzenlemeye
/// dönüş yalnız "Okumayı Kaldır" ya da `IDENTITY_CHALLENGE_INVALID` ile (#136).
/// Doğrulamadan sonra ad ve soyad kilitlenir.
class IdentityVerificationPage extends StatefulWidget {
  const IdentityVerificationPage({super.key, required this.viewModel});

  static const String title = 'Kimlik Doğrulama';

  final IdentityVerificationViewModel viewModel;

  @override
  State<IdentityVerificationPage> createState() =>
      _IdentityVerificationPageState();
}

class _IdentityVerificationPageState extends State<IdentityVerificationPage> {
  /// Elle beyanın taslağı; çip okunduğunda dokunulmuyor, okuma kalkınca geri
  /// gelir.
  late final TextEditingController _firstName;
  late final TextEditingController _lastName;
  final TextEditingController _tcIdentity = TextEditingController();
  final TextEditingController _tcDocument = TextEditingController();
  DateTime? _birthDate;

  IdentityVerificationViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    final user = _viewModel.user;
    _firstName = TextEditingController(text: user.firstName);
    _lastName = TextEditingController(text: user.lastName);
    _birthDate = user.birthDate;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _enter();
    });
  }

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _tcIdentity.dispose();
    _tcDocument.dispose();
    super.dispose();
  }

  IdentityDeclaration get _declaration => _viewModel.declaration(
    ManualDeclaration(
      firstName: _firstName.text.trim(),
      lastName: _lastName.text.trim(),
      tcIdentityNumber: _tcIdentity.text.trim(),
      tcDocumentNumber: _tcDocument.text.trim(),
      birthDate: _birthDate,
    ),
  );

  Future<void> _enter() async {
    final toPhotos = await _viewModel.enter();
    if (!toPhotos || !mounted) return;

    final result = await context.push<bool>('/identity-documents');
    if (mounted) context.pop(result ?? false);
  }

  Future<void> _openPhotos() async {
    final result = await context.push<bool>('/identity-documents');
    if (!mounted) return;

    if (_viewModel.closesAfterPhotos(result)) context.pop(result ?? false);
  }

  /// Çip ekranını açar: kanıt forma yazılır, `photos` fotoğraf akışını açar,
  /// `null`'da bir şey değişmez; geçerli okuma boşuna atılmaz.
  Future<void> _readChip() async {
    final result = await context.push<Object>('/identity-chip');
    if (!mounted) return;

    switch (result) {
      case IdentityChipResult read:
        _viewModel.useChip(read);
      case IdentityChipHandoff.photos:
        await _openPhotos();
      default:
        break;
    }
  }

  Future<void> _submit() async {
    final result = await _viewModel.submit(_declaration);
    if (result == null || !mounted) return;

    switch (result) {
      case Ok():
        AppToast.success(context, 'Kimliğin doğrulandı');
        context.pop(true);
      case Failure(:final error):
        AppToast.error(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => _scaffold(),
    );
  }

  Widget _scaffold() {
    final declaration = _declaration;

    if (!_viewModel.isReady) {
      // Karar verilene kadar boş sayfa; formu bir an gösterip kaldırmak sekme
      // gibi görünür.
      return Scaffold(
        appBar: MyAppbar(title: IdentityVerificationPage.title),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: MyAppbar(title: IdentityVerificationPage.title),
      bottomNavigationBar: ButtonNavbar(
        onPressed: declaration.isComplete ? _submit : null,
        title: 'Doğrula',
        isLoading: _viewModel.isSubmitting,
      ),
      body: FormPageBody(
        padding: AppPadding.primaryAll,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // İki yol arasında "YA DA": üstte fotoğraf, altta bilgiler ve
            // "Doğrula".
            _intro(),
            const SizedBox(height: AppSizes.spaceLarge),
            _photoPath(),
            const SizedBox(height: AppSizes.spaceLarge),
            const AuthDivider(),
            const SizedBox(height: AppSizes.spaceLarge),
            Text('Bilgilerinle doğrula', style: context.textTheme.titleMedium),
            const SizedBox(height: AppSizes.space),
            IdentityChipCard(
              result: _viewModel.chip,
              onRead: _readChip,
              onRemove: _viewModel.removeChip,
            ),
            const SizedBox(height: AppSizes.spaceLarge),
            // Formu beyanın tipi seçiyor; ayrı "kilitli mi" bayrağı
            // ayrışabilirdi.
            ...switch (declaration) {
              ManualDeclaration() => _manualFields(),
              ChipDeclaration(:final chip) => _lockedFields(chip),
            },
            const SizedBox(height: AppSizes.spaceLarge),
          ],
        ),
      ),
    );
  }

  /// Ana yol tepede. Ret gerekçesi ya da az önceki çip hatası kartta yazılır;
  /// kullanıcı tıkandığı yerde çıkışı görsün.
  Widget _photoPath() {
    final rejected = _viewModel.rejectedReview;
    final chipFailed = _viewModel.chipFailed;
    if (rejected != null && !chipFailed) {
      final reason = rejected.rejectionReason;
      return IdentityPhotoPathCard(
        onContinue: _openPhotos,
        title: 'Belgelerin reddedildi',
        message: reason == null
            ? 'Personel gönderdiğin fotoğrafları onaylamadı. Yeni fotoğraflarla '
                  'tekrar gönderebilir ya da kartını okutabilirsin.'
            : 'Personel gerekçesi: $reason. Yeni fotoğraflarla tekrar '
                  'gönderebilir ya da kartını okutabilirsin.',
        buttonLabel: 'Yeni Fotoğraflarla Gönder',
        isWarning: true,
      );
    }
    if (!chipFailed) return IdentityPhotoPathCard(onContinue: _openPhotos);

    return IdentityPhotoPathCard(
      onContinue: _openPhotos,
      title: 'Çip yolu bu sefer tamamlanamadı',
      message:
          'Kimliğini dört fotoğrafla incelemeye gönderebilirsin; personel '
          'onaylayınca doğrulanmış olur. Kartı yeniden okutmayı da '
          'deneyebilirsin.',
      buttonLabel: 'Fotoğrafla Devam Et',
      isWarning: true,
    );
  }

  List<Widget> _manualFields() {
    return [
      IdentityDeclarationFields(
        firstName: _firstName,
        lastName: _lastName,
        tcIdentity: _tcIdentity,
        tcDocument: _tcDocument,
        birthDate: _birthDate,
        onChanged: () => setState(() {}),
        onBirthDateChanged: (picked) => setState(() => _birthDate = picked),
      ),
    ];
  }

  /// Değerler doğrudan kanıttan; denetleyicilere bakılmıyor.
  List<Widget> _lockedFields(IdentityChipResult read) {
    final holder = read.holder;
    return [
      LockedField(label: 'Ad', value: holder.firstName),
      const SizedBox(height: AppSizes.spaceMedium),
      LockedField(label: 'Soyad', value: holder.lastName),
      const SizedBox(height: AppSizes.spaceMedium),
      LockedField(label: 'TC Kimlik No', value: holder.nationalIdentityNumber),
      const SizedBox(height: AppSizes.spaceMedium),
      LockedField(label: 'Seri No', value: holder.documentNumber),
      const SizedBox(height: AppSizes.spaceMedium),
      LockedField(label: 'Doğum tarihi', value: holder.birthDate.asShortDate),
      const SettingsHint(
        'Bu bilgiler kartın çipinden okundu; değiştirmek için okumayı kaldır.',
      ),
    ];
  }

  Widget _intro() {
    return Text(
      'İşe başvurabilmen ve ücretini alabilmen için kimliğini bir kez '
      'doğrulaman gerekiyor. Bilgiler kimlik kartındakiyle birebir aynı '
      'olmalı; doğrulandıktan sonra adın, soyadın ve doğum tarihin '
      'değiştirilemez.',
      style: context.textTheme.bodyMedium?.copyWith(
        color: context.textSecondary,
        height: _lineHeight,
      ),
    );
  }

  static const double _lineHeight = 1.4;
}
