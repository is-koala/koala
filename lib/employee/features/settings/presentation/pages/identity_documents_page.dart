import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/settings/models/identity_declaration.dart';
import 'package:koala/employee/features/settings/models/identity_photo_slot.dart';
import 'package:koala/employee/features/settings/presentation/widgets/identity_declaration_fields.dart';
import 'package:koala/employee/features/settings/presentation/widgets/identity_photo_source_sheet.dart';
import 'package:koala/employee/features/settings/presentation/widgets/identity_photo_tile.dart';
import 'package:koala/employee/features/settings/presentation/widgets/identity_review_status_view.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_info.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/widgets/form_page_body.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/button_navbar.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/my_button.dart';
import 'package:koala/employee/features/settings/presentation/viewmodels/identity_documents_viewmodel.dart';

/// Fotoğraflı kimlik doğrulama (ana yol): beyan, dört kare, tek istek; personel
/// onayından sonra kimlik damgalanır. Son incelemeye göre çizilir:
///
/// - yok → form; `REJECTED` → gerekçe + form
/// - `PENDING` → bekleme; `APPROVED` → onay, `/users/me` tazelenip `true`
///
/// Gönderim `true` ile **kapanmaz**: çağıran kapılar `true`'yu "doğrulandı"
/// sayıyor, bekleyen inceleme öyle gösterilmemeli.
class IdentityDocumentsPage extends StatefulWidget {
  const IdentityDocumentsPage({super.key, required this.viewModel});

  static const String title = 'Fotoğrafla Doğrulama';

  final IdentityDocumentsViewModel viewModel;

  @override
  State<IdentityDocumentsPage> createState() => _IdentityDocumentsPageState();
}

class _IdentityDocumentsPageState extends State<IdentityDocumentsPage> {
  late final TextEditingController _firstName;
  late final TextEditingController _lastName;
  final TextEditingController _tcIdentity = TextEditingController();
  final TextEditingController _tcDocument = TextEditingController();
  DateTime? _birthDate;

  IdentityDocumentsViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    final user = _viewModel.user;
    _firstName = TextEditingController(text: user.firstName);
    _lastName = TextEditingController(text: user.lastName);
    _birthDate = user.birthDate;
    // Kuruluşta gelen bildirim "build içinde setState" ile düşürürdü.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _viewModel.load();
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

  /// Alanlardan **tek kaynak**.
  IdentityDeclaration get _declaration => ManualDeclaration(
    firstName: _firstName.text.trim(),
    lastName: _lastName.text.trim(),
    tcIdentityNumber: _tcIdentity.text.trim(),
    tcDocumentNumber: _tcDocument.text.trim(),
    birthDate: _birthDate,
  );

  Future<void> _pick(IdentityPhotoSlot slot) async {
    final source = await IdentityPhotoSourceSheet.show(context, slot: slot);
    if (source == null || !mounted) return;

    final refused = await _viewModel.pick(slot, source);
    if (refused != null && mounted) AppToast.error(context, refused);
  }

  Future<void> _submit() async {
    final notice = await _viewModel.submit(_declaration);
    if (notice == null || !mounted) return;

    if (notice.isInfo) {
      AppToast.info(context, notice.message);
    } else {
      AppToast.success(context, notice.message);
    }
    if (notice.closesVerified) context.pop(true);
  }

  Future<void> _refreshStatus() async {
    final error = await _viewModel.refreshStatus();
    if (error != null && mounted) AppToast.error(context, error);
  }

  /// Doğrulama tamamlanmadı: `false`.
  void _leave() => context.pop(false);

  /// `/users/me` tazelenip `true`; çağıran taze bayrağa bakar.
  Future<void> _leaveVerified() async {
    await _viewModel.refreshUser();
    if (mounted) context.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => _scaffold(),
    );
  }

  Widget _scaffold() {
    return Scaffold(
      appBar: MyAppbar(title: IdentityDocumentsPage.title),
      bottomNavigationBar: _bottomBar(),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    return switch (_viewModel.stage) {
      IdentityDocumentsStage.loading => const Center(
        child: CircularProgressIndicator(),
      ),
      IdentityDocumentsStage.loadFailed => _loadFailed(),
      IdentityDocumentsStage.form ||
      IdentityDocumentsStage.uploading => _form(),
      IdentityDocumentsStage.pending => IdentityReviewStatusView.pending(
        review: _viewModel.review,
        onRefresh: _viewModel.isRefreshing ? null : _refreshStatus,
        onLeave: _leave,
        isRefreshing: _viewModel.isRefreshing,
      ),
      IdentityDocumentsStage.approved => IdentityReviewStatusView.approved(
        onLeave: _leaveVerified,
      ),
    };
  }

  Widget? _bottomBar() {
    return switch (_viewModel.stage) {
      IdentityDocumentsStage.form => ButtonNavbar(
        onPressed: _viewModel.canSubmit(_declaration) ? _submit : null,
        title: 'İncelemeye Gönder',
      ),
      IdentityDocumentsStage.uploading => ButtonNavbar(
        onPressed: null,
        title: 'Gönderiliyor',
        isLoading: true,
      ),
      _ => null,
    };
  }

  // ------------------------------------------------------------------ Form

  Widget _form() {
    final rejected = _viewModel.review;
    final failure = _viewModel.failure;
    final photos = _viewModel.photos;
    final photoCount = photos.length;

    return FormPageBody(
      padding: AppPadding.primaryAll,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (rejected != null && rejected.isRejected) ...[
            IdentityRejectionNotice(review: rejected),
            const SizedBox(height: AppSizes.spaceMedium),
          ],
          _intro(),
          if (failure != null) ...[
            const SizedBox(height: AppSizes.spaceMedium),
            _failureNotice(failure),
          ],
          const SizedBox(height: AppSizes.spaceLarge),
          _sectionTitle('Kimlik bilgilerin'),
          const SizedBox(height: AppSizes.space),
          IdentityDeclarationFields(
            firstName: _firstName,
            lastName: _lastName,
            tcIdentity: _tcIdentity,
            tcDocument: _tcDocument,
            birthDate: _birthDate,
            onChanged: () => setState(() {}),
            onBirthDateChanged: (picked) => setState(() => _birthDate = picked),
          ),
          const SizedBox(height: AppSizes.spaceLarge),
          _sectionTitle(
            'Fotoğraflar ($photoCount/${IdentityPhotoSlot.values.length})',
          ),
          const SizedBox(height: AppSizes.space),
          for (final (index, slot) in IdentityPhotoSlot.values.indexed) ...[
            IdentityPhotoTile(
              key: ValueKey('identity-photo-${slot.name}'),
              order: index + 1,
              slot: slot,
              photo: photos[slot],
              onPick: () => _pick(slot),
              onRemove: () => _viewModel.remove(slot),
              enabled: _viewModel.stage == IdentityDocumentsStage.form,
            ),
            const SizedBox(height: AppSizes.space),
          ],
          if (_viewModel.stage == IdentityDocumentsStage.uploading) ...[
            const SizedBox(height: AppSizes.spaceSmall),
            _progress(),
          ],
          const SizedBox(height: AppSizes.navBarClearance),
        ],
      ),
    );
  }

  Widget _intro() {
    return Container(
      width: double.infinity,
      padding: AppPadding.primaryAll,
      decoration: BoxDecoration(
        color: context.tileColor,
        borderRadius: AppRadius.secondaryCircular,
      ),
      child: Text(
        'Kimliğini dört fotoğrafla doğruluyoruz: kartın ön ve arka yüzü, '
        'yüzün ve kimlikle birlikte yüzün. Personel inceledikten sonra '
        'kimliğin doğrulanır; bilgiler kimlik kartındakiyle birebir aynı '
        'olmalı. Fotoğraflar tek seferde gönderilir; PNG veya JPG, '
        'her biri en fazla 10 MB.',
        style: context.textTheme.bodyMedium?.copyWith(
          color: context.textSecondary,
          height: _lineHeight,
        ),
      ),
    );
  }

  static const double _lineHeight = 1.4;

  static const double _failureSurfaceAlpha = 0.1;

  Widget _sectionTitle(String title) => Text(
    title,
    style: context.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
  );

  /// Sabit kutu, toast değil: dört dosyalık yüklemenin sonucu kaybolmamalı.
  Widget _failureNotice(IdentityDocumentsFailure failure) {
    return Container(
      width: double.infinity,
      padding: AppPadding.card,
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: _failureSurfaceAlpha),
        borderRadius: AppRadius.innerCircular,
        border: Border.all(color: AppColors.danger),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppIcon(
            AppIcons.alert,
            size: AppSizes.iconMedium,
            color: AppColors.danger,
          ),
          const SizedBox(width: AppSizes.spaceSmall),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(failure.message, style: context.textTheme.bodyMedium),
                if (failure.showSupport) ...[
                  const SizedBox(height: AppSizes.spaceTiny),
                  Text(
                    'Destek: ${AppInfo.supportEmail}',
                    style: context.textTheme.bodySmall?.copyWith(
                      color: context.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _progress() {
    final value = _viewModel.progress;
    final percent = value == null ? null : (value * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: AppRadius.stadiumCircular,
          child: LinearProgressIndicator(value: value),
        ),
        const SizedBox(height: AppSizes.spaceSmall),
        Text(
          percent == null
              ? 'Fotoğraflar gönderiliyor…'
              : 'Fotoğraflar gönderiliyor… %$percent',
          textAlign: TextAlign.center,
          style: context.textTheme.bodySmall?.copyWith(
            color: context.textSecondary,
          ),
        ),
      ],
    );
  }

  // ----------------------------------------------------------- Yüklenemedi

  Widget _loadFailed() {
    return Padding(
      padding: AppPadding.primaryAll,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppIcon(
            AppIcons.alert,
            size: AppSizes.iconLarge,
            color: AppColors.warning,
          ),
          const SizedBox(height: AppSizes.spaceMedium),
          Text(
            'İnceleme durumu alınamadı',
            textAlign: TextAlign.center,
            style: context.textTheme.titleMedium,
          ),
          const SizedBox(height: AppSizes.spaceSmall),
          Text(
            _viewModel.loadError ?? 'Sunucuya ulaşılamadı.',
            textAlign: TextAlign.center,
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.textSecondary,
            ),
          ),
          const SizedBox(height: AppSizes.spaceLarge),
          MyButton(onPressed: _viewModel.load, title: 'Tekrar Dene'),
        ],
      ),
    );
  }
}
