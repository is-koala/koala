import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/business/core/date_time_picking.dart';
import 'package:koala/business/features/home/models/job_template.dart';
import 'package:koala/business/features/home/presentation/widgets/b_info_notice.dart';
import 'package:koala/product/widgets/form_page_body.dart';
import 'package:koala/product/widgets/option_sheet.dart';
import 'package:koala/business/features/home/presentation/widgets/b_selection_field.dart';
import 'package:koala/business/features/home/presentation/widgets/b_pricing_breakdown_card.dart';
import 'package:koala/business/features/transport/models/transport_plan_draft.dart';
import 'package:koala/business/features/transport/presentation/pages/b_transport_plan_page.dart';
import 'package:koala/business/features/transport/presentation/widgets/b_transport_add_button.dart';
import 'package:koala/business/features/transport/presentation/widgets/b_transport_plan_summary.dart';
import 'package:koala/employee/features/home/models/job.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/extensions/date_extensions.dart';
import 'package:koala/product/models/confirmed_address.dart';
import 'package:koala/product/router/business_routes.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/confirm_dialog.dart';
import 'package:koala/product/widgets/confirmed_address_field.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/button_navbar.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/my_textfield.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_create_viewmodel.dart';

class BCreatePage extends StatefulWidget {
  const BCreatePage({super.key, required this.viewModel});

  final BCreateViewModel viewModel;

  static const String transportFailedText =
      'Ulaşım planı kaydedilemedi — ilan detayından ekleyin.';

  static const String addressPublicNotice =
      'Tam konum (harita pini, sokak ve bina) ilanda herkese görünür. Kat, '
      'daire ve adres tarifini yalnızca siz ve işe atadığınız çalışan '
      'görürsünüz.';

  static const String addressHiddenNotice =
      'Adres gizli: ilan haritada ve aramada yalnızca yaklaşık konumla '
      'görünür. Tam adresi yalnızca siz ve işe atadığınız çalışan '
      'görürsünüz.';

  @override
  State<BCreatePage> createState() => _BCreatePageState();
}

class _BCreatePageState extends State<BCreatePage> {
  static const double _descriptionHeight = 120;

  static const double _successCircleSize = 72;
  static const double _successIconSize = 48;

  BCreateViewModel get _viewModel => widget.viewModel;

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _priceFocusNode = FocusNode();
  final _sectorController = TextEditingController();
  final _positionController = TextEditingController();
  final _dutiesController = TextEditingController();
  final _dressCodeController = TextEditingController();
  final _minAgeController = TextEditingController();
  final _maxAgeController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _priceFocusNode.addListener(_onPriceFocusChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _viewModel.start();
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _priceFocusNode
      ..removeListener(_onPriceFocusChanged)
      ..dispose();
    _sectorController.dispose();
    _positionController.dispose();
    _dutiesController.dispose();
    _dressCodeController.dispose();
    _minAgeController.dispose();
    _maxAgeController.dispose();
    super.dispose();
  }

  Future<void> _pickCategory() async {
    final picked = await OptionSheet.show<JobCategory>(
      context,
      title: 'Kategori',
      options: _viewModel.selectableCategories,
      selected: _viewModel.selectedCategory,
      labelOf: (category) => category.displayName,
      iconOf: (category) => category.icon,
      colorOf: (category) => category.color,
    );
    if (picked != null && mounted) _viewModel.selectCategory(picked);
  }

  // --------------------------------------------------------------- Şablon

  Future<void> _pickTemplate() async {
    final choices = await _viewModel.loadTemplates();
    if (choices == null || !mounted) return;

    final notice = choices.notice;
    if (notice != null) {
      if (choices.isError) {
        AppToast.error(context, notice);
      } else {
        AppToast.info(context, notice);
      }
      return;
    }

    final picked = await OptionSheet.show<JobTemplate>(
      context,
      title: 'Şablondan doldur',
      options: choices.templates,
      labelOf: (template) => template.templateName,
    );
    if (picked == null || !mounted) return;

    _applyTemplate(picked);
  }

  /// Şablonu forma yazar. **Adres ve tarih değişmez.**
  void _applyTemplate(JobTemplate template) {
    _titleController.text = template.title ?? '';
    _descriptionController.text = template.description ?? '';
    _sectorController.text = template.sector ?? '';
    _positionController.text = template.position ?? '';
    _dutiesController.text = template.duties ?? '';
    _dressCodeController.text = template.dressCode ?? '';
    _priceController.text = BCreateViewModel.salaryText(template.salary);
    _minAgeController.text = template.minAge?.toString() ?? '';
    _maxAgeController.text = template.maxAge?.toString() ?? '';

    final warning = _viewModel.applyTemplate(template);
    _viewModel.schedulePricingQuote(_priceController.text);
    if (warning != null) AppToast.info(context, warning);
  }

  void _onPriceChanged(String _) => _viewModel.onPriceEdited();

  void _onPriceFocusChanged() {
    if (!_priceFocusNode.hasFocus) {
      _viewModel.schedulePricingQuote(_priceController.text);
    }
  }

  Future<void> _pickAddress() async {
    final picked = await context.push<ConfirmedAddress>(
      '/pick-address',
      extra: _viewModel.address,
    );
    if (picked == null || !mounted) return;
    _viewModel.setAddress(picked);
  }

  /// Düzenleyiciyi taslak modunda açar.
  Future<void> _editTransport() async {
    final saved = await context.push<TransportPlanDraft>(
      BusinessRoutes.transportPlan,
      extra: BTransportPlanArgs(
        initial: _viewModel.transport,
        jobStart: _viewModel.startDateTime,
      ),
    );
    if (saved == null || !mounted) return;
    _viewModel.setTransport(saved);
  }

  void _removeTransport() => _viewModel.setTransport(null);

  Future<void> _pickStartDateTime() async {
    final picked = await DateTimePicking.pick(
      context,
      initial: _viewModel.startDateTime,
    );
    if (picked == null || !mounted) return;
    _viewModel.setStart(picked);
  }

  Future<void> _pickEndDateTime() async {
    final picked = await DateTimePicking.pick(
      context,
      initial: _viewModel.endDateTime ?? _viewModel.startDateTime,
    );
    if (picked == null || !mounted) return;
    _viewModel.setEnd(picked);
  }

  // -------------------------------------------------------------- Yayınlama

  Future<void> _goToIdentityVerification() async {
    await context.push('/identity-verification');
    if (mounted) await _viewModel.refreshUser();
  }

  Future<void> _createJob() async {
    if (_viewModel.isSubmitting) return;

    // Sunucuda bu kontrol yok: hata ancak aday kabul edilince İyzico'dan
    // anlaşılmaz bir mesajla gelir. Kapı burada.
    if (_viewModel.needsIdentityVerification) {
      await _showIdentityRequired();
      return;
    }

    final outcome = await _viewModel.createJob((
      title: _titleController.text,
      description: _descriptionController.text,
      price: _priceController.text,
      sector: _sectorController.text,
      position: _positionController.text,
      duties: _dutiesController.text,
      dressCode: _dressCodeController.text,
      minAge: _minAgeController.text,
      maxAge: _maxAgeController.text,
    ));
    if (outcome == null || !mounted) return;

    final jobId = outcome.jobId;
    if (jobId != null) {
      _showSuccessDialog(jobId: jobId, transportError: outcome.transportError);
    } else {
      AppToast.error(context, outcome.error ?? 'İlan oluşturulamadı');
    }
  }

  Future<void> _showIdentityRequired() async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Kimlik doğrulaması gerekli',
      message:
          'Bireysel ilan açabilmek ve çalışana ödeme yapabilmek için '
          'kimliğinizi doğrulamanız gerekiyor. Doğrulama birkaç dakika '
          'sürüyor ve bir kez yapılıyor.',
      actionLabel: 'Doğrula',
      // Yönlendirme, yıkıcı değil.
      isDestructive: false,
    );

    if (confirmed != true || !mounted) return;

    await _goToIdentityVerification();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => _buildPage(context),
    );
  }

  Widget _buildPage(BuildContext context) {
    final companyName = _viewModel.companyName;

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: MyAppbar(title: "Yeni İlan Oluştur"),
      bottomNavigationBar: ButtonNavbar(
        onPressed: _viewModel.isSubmitting ? null : _createJob,
        title: "İlanı Yayınla",
        isLoading: _viewModel.isSubmitting,
      ),
      body: FormPageBody(
        child: Padding(
          padding: AppPadding.primaryAll,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _employerNotice(companyName),
              ?_identityNotice(),
              _templateSection(),

              _sectionLabel("Temel Bilgiler"),
              const SizedBox(height: AppSizes.spaceMedium),
              MyTextfield(
                labelText: "İlan Başlığı *",
                controller: _titleController,
              ),
              const SizedBox(height: AppSizes.spaceMedium),
              MyTextfield(
                labelText: "Pozisyon *",
                controller: _positionController,
              ),
              const SizedBox(height: AppSizes.spaceMedium),
              MyTextfield(labelText: "Sektör", controller: _sectorController),
              const SizedBox(height: AppSizes.spaceMedium),
              _descriptionTextField(),

              const SizedBox(height: AppSizes.spaceLarge),

              _sectionLabel("Kategori ve Tip"),
              const SizedBox(height: AppSizes.spaceMedium),
              _categorySelector(),
              const SizedBox(height: AppSizes.spaceMedium),
              _typeSelector(),

              const SizedBox(height: AppSizes.spaceLarge),

              _sectionLabel("Ücret ve Tarih"),
              const SizedBox(height: AppSizes.spaceMedium),
              MyTextfield(
                labelText: "Ücret (₺) *",
                controller: _priceController,
                focusNode: _priceFocusNode,
                onChanged: _onPriceChanged,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              ..._pricingBreakdown(),
              const SizedBox(height: AppSizes.spaceMedium),
              _salaryTypeSelector(),
              const SizedBox(height: AppSizes.spaceMedium),
              BSelectionField(
                label: "Başlangıç *",
                value: _viewModel.startDateTime?.asShortDateTime,
                placeholder: "Tarih ve saat seçin",
                onTap: _pickStartDateTime,
              ),
              const SizedBox(height: AppSizes.spaceMedium),
              BSelectionField(
                label: "Bitiş *",
                value: _viewModel.endDateTime?.asShortDateTime,
                placeholder: "Tarih ve saat seçin",
                onTap: _pickEndDateTime,
              ),

              const SizedBox(height: AppSizes.spaceLarge),

              _sectionLabel("Konum"),
              const SizedBox(height: AppSizes.spaceMedium),
              _locationSection(isCompanyJob: _viewModel.isCompanyJob),

              const SizedBox(height: AppSizes.spaceLarge),

              _sectionLabel("Ulaşım"),
              const SizedBox(height: AppSizes.spaceMedium),
              _transportSection(),

              const SizedBox(height: AppSizes.spaceLarge),

              _sectionLabel("Detaylı Bilgiler"),
              const SizedBox(height: AppSizes.spaceMedium),
              MyTextfield(labelText: "Görevler", controller: _dutiesController),
              const SizedBox(height: AppSizes.spaceMedium),
              MyTextfield(
                labelText: "Kıyafet Kuralı",
                controller: _dressCodeController,
              ),

              const SizedBox(height: AppSizes.spaceLarge),

              _sectionLabel("Gereksinimler"),
              const SizedBox(height: AppSizes.space),
              Row(
                children: [
                  Expanded(
                    child: MyTextfield(
                      labelText: "Min Yaş *",
                      controller: _minAgeController,
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: AppSizes.spaceMedium),
                  Expanded(
                    child: MyTextfield(
                      labelText: "Max Yaş *",
                      controller: _maxAgeController,
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSizes.space),
              _switchTile(
                title: "Deneyim Gerekli",
                value: _viewModel.experienceRequired,
                onChanged: _viewModel.setExperienceRequired,
              ),
              // Sigorta yalnız şirket ilanında: bireysel uç onu `false`
              // yazıyor.
              if (_viewModel.isCompanyJob) ...[
                _switchTile(
                  title: "Sigorta Gerekli",
                  value: _viewModel.insuranceRequired,
                  // Kategori sigortayı zorunlu kılıyorsa anahtar kapanamaz;
                  // sunucu kabul etmiyor.
                  onChanged: _viewModel.insuranceLocked
                      ? null
                      : _viewModel.setInsurancePreference,
                ),
                if (_viewModel.insuranceLocked) _insuranceLockedNotice(),
              ] else
                _insuranceNotice(),

              const SizedBox(height: AppSizes.navBarClearance),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- Başlık

  Widget _employerNotice(String? companyName) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.spaceLarge),
      child: Container(
        width: double.infinity,
        padding: AppPadding.chip,
        decoration: BoxDecoration(
          color: context.accentColor.withValues(alpha: _noticeAlpha),
          borderRadius: AppRadius.innerCircular,
        ),
        child: Row(
          children: [
            AppIcon(
              companyName != null ? AppIcons.building : AppIcons.user,
              size: AppSizes.iconSmall,
              color: context.accentColor,
            ),
            const SizedBox(width: AppSizes.spaceSmall),
            Expanded(
              child: Text(
                companyName != null
                    ? '$companyName adına yayınlanacak'
                    : 'Bireysel ilan olarak yayınlanacak',
                style: context.textTheme.bodySmall?.copyWith(
                  color: context.accentColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const double _noticeAlpha = 0.1;

  /// Kimlik uyarısının altında: uyarı ilanın hiç açılamayacağını, şablon yalnız
  /// emeği azalttığını söylüyor.
  Widget _templateSection() {
    final appliedName = _viewModel.appliedTemplateName;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.spaceLarge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _viewModel.isLoadingTemplates ? null : _pickTemplate,
              icon: const AppIcon(AppIcons.fileText, size: AppSizes.iconSmall),
              label: Text(
                appliedName == null
                    ? 'Şablondan Doldur'
                    : 'Şablon: $appliedName',
              ),
            ),
          ),
          if (appliedName != null) ...[
            const SizedBox(height: AppSizes.spaceSmall),
            const BInfoNotice(
              message:
                  'Şablon uygulandı. Adres ve tarih şablona dahil değil; '
                  'bu ikisini bu ilan için kendiniz girin.',
            ),
          ],
        ],
      ),
    );
  }

  /// Doğrulanmamış bireysel işverene uyarı; formu doldurup sonda kapıya
  /// çarpmasın.
  Widget? _identityNotice() {
    if (!_viewModel.needsIdentityVerification) return null;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.spaceLarge),
      child: Container(
        width: double.infinity,
        padding: AppPadding.chip,
        decoration: BoxDecoration(
          color: AppColors.warning.withValues(alpha: _noticeAlpha),
          borderRadius: AppRadius.innerCircular,
        ),
        child: Row(
          children: [
            const AppIcon(
              AppIcons.shield,
              size: AppSizes.iconSmall,
              color: AppColors.warning,
            ),
            const SizedBox(width: AppSizes.spaceSmall),
            Expanded(
              child: Text(
                'İlan yayınlamak için kimlik doğrulaması gerekiyor.',
                style: context.textTheme.bodySmall?.copyWith(
                  color: AppColors.warning,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            TextButton(
              onPressed: _goToIdentityVerification,
              child: const Text('Doğrula'),
            ),
          ],
        ),
      ),
    );
  }

  /// Bireysel işverene sigorta yerine açıklama: SGK bildirimi bir günlük iş
  /// açan bireyden beklenmiyor ve sigortalı kategoriler kapalı. Nedeni yazmak
  /// listenin neden kısa olduğunu da açıklıyor.
  Widget _insuranceNotice() {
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
            AppIcons.info,
            size: AppSizes.iconSmall,
            color: context.textTertiary,
          ),
          const SizedBox(width: AppSizes.spaceSmall),
          Expanded(
            child: Text(
              'Sigortalı çalışma yalnızca şirket ilanlarında sunulabilir.',
              style: context.textTheme.bodySmall?.copyWith(
                color: context.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------- Konum

  /// İlan adresi haritada seçiliyor; burada özet. Şirket ilanında "Adresi
  /// gizle" anahtarı var, kesinliği sunucu belirliyor; bireysel ilan her zaman
  /// yaklaşık.
  Widget _locationSection({required bool isCompanyJob}) {
    final field = ConfirmedAddressField(
      value: _viewModel.address,
      label: 'İlan adresi *',
      onTap: _pickAddress,
    );
    if (!isCompanyJob) return field;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        field,
        const SizedBox(height: AppSizes.space),
        _switchTile(
          title: 'Adresi gizle',
          value: _viewModel.hideAddress,
          onChanged: _viewModel.setHideAddress,
        ),
        BInfoNotice(
          message: _viewModel.hideAddress
              ? BCreatePage.addressHiddenNotice
              : BCreatePage.addressPublicNotice,
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- Ulaşım

  /// Ulaşım planı isteğe bağlı (#197): taslak yokken giriş düğmesi, varken
  /// özet.
  Widget _transportSection() {
    final transport = _viewModel.transport;
    if (transport == null || transport.isBlank) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BTransportAddButton(
            key: const ValueKey('b-create-transport-add'),
            onPressed: _editTransport,
          ),
          const SizedBox(height: AppSizes.spaceSmall),
          const BInfoNotice(
            message:
                'İsteğe bağlı: servis, yol parası ya da çalışanın kendi '
                'imkânı. Sonradan ilan detayından da ekleyebilirsiniz.',
          ),
        ],
      );
    }

    return BTransportPlanSummary(
      plan: transport,
      onEdit: _editTransport,
      onRemove: _removeTransport,
    );
  }

  // ------------------------------------------------------------ Başarı kutusu

  /// [transportError] doluysa kutu planın yazılamadığını söyler ve ilan
  /// detayına götürür; toast kutunun altında kalırdı.
  void _showSuccessDialog({required String jobId, String? transportError}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.secondaryCircular,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.spaceLarge),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: _successCircleSize,
                height: _successCircleSize,
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_outline,
                  color: AppColors.success,
                  size: _successIconSize,
                ),
              ),
              const SizedBox(height: AppSizes.spaceMedium),
              Text(
                'İlan Oluşturuldu!',
                style: context.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSizes.spaceSmall),
              Text(
                'İlanınız başarıyla oluşturuldu ve aktif ilanlarınızda görüntülenecek.',
                textAlign: TextAlign.center,
                style: context.textTheme.bodyMedium?.copyWith(
                  color: context.textSecondary,
                  height: 1.4,
                ),
              ),
              if (transportError != null) ...[
                const SizedBox(height: AppSizes.spaceMedium),
                Container(
                  key: const ValueKey('b-create-transport-failed'),
                  width: double.infinity,
                  padding: AppPadding.card,
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(
                      alpha: AppColors.surfaceTintAlpha,
                    ),
                    borderRadius: AppRadius.innerCircular,
                  ),
                  child: Text(
                    '${BCreatePage.transportFailedText}\n$transportError',
                    textAlign: TextAlign.center,
                    style: context.textTheme.bodySmall,
                  ),
                ),
                const SizedBox(height: AppSizes.spaceSmall),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    key: const ValueKey('b-create-open-job-detail'),
                    onPressed: () {
                      Navigator.pop(dialogContext);
                      context.go('/business/posts');
                      context.push('/business/job-detail', extra: jobId);
                    },
                    style: context.accentOutlinedButtonStyle,
                    child: const Text('İlan Detayına Git'),
                  ),
                ),
              ],
              const SizedBox(height: AppSizes.spaceLarge),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                    context.go('/business/posts');
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.accentColor,
                    foregroundColor: context.onAccentColor,
                    elevation: 0,
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadius.innerCircular,
                    ),
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSizes.spaceMedium,
                    ),
                    textStyle: context.textTheme.labelLarge,
                  ),
                  child: const Text('İlanlarıma Git'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------- Parçalar

  Widget _categoryNotice(String message, {required bool canRetry}) {
    return Container(
      width: double.infinity,
      padding: AppPadding.chip,
      decoration: BoxDecoration(
        color: context.tileColor,
        borderRadius: AppRadius.innerCircular,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: context.textTheme.bodySmall?.copyWith(
              color: context.textSecondary,
            ),
          ),
          if (canRetry) ...[
            const SizedBox(height: AppSizes.spaceTiny),
            GestureDetector(
              onTap: _viewModel.reloadCategories,
              child: Text(
                'Tekrar dene',
                style: context.textTheme.bodySmall?.copyWith(
                  color: context.accentColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionLabel(String title) =>
      Text(title, style: context.textTheme.titleMedium);

  /// Kategori alanı; liste büyüyebildiği için açılır alan. Kategori hiç
  /// gelmediyse alanın yerine açıklama çizilir, boş sheet açılmaz.
  Widget _categorySelector() {
    final message = _viewModel.categoriesError;
    if (message != null) return _categoryNotice(message, canRetry: true);

    if (_viewModel.categoriesEmpty) {
      return _categoryNotice(
        'Kategoriler henüz tanımlı değil. Sunucuda tanımlandığında burada '
        'görünecek.',
        canRetry: true,
      );
    }

    final category = _viewModel.selectedCategory;

    return BSelectionField(
      label: "Kategori *",
      value: category?.displayName,
      placeholder: "Seçin",
      icon: category?.icon,
      iconColor: category?.color,
      enabled: _viewModel.hasCategories,
      isLoading: _viewModel.categoriesLoading && !_viewModel.hasCategories,
      onTap: _pickCategory,
    );
  }

  Widget _typeSelector() {
    return _segmentedSelector<JobType>(
      options: JobType.values,
      selected: _viewModel.selectedType,
      labelOf: (type) => type.displayName,
      onSelected: _viewModel.selectType,
    );
  }

  Widget _salaryTypeSelector() {
    return _segmentedSelector<SalaryType>(
      options: SalaryType.values,
      selected: _viewModel.selectedSalaryType,
      labelOf: (type) => '${type.displayName} ücret',
      onSelected: _viewModel.selectSalaryType,
    );
  }

  List<Widget> _pricingBreakdown() {
    if (_viewModel.isLoadingPricing) {
      return const [
        SizedBox(height: AppSizes.spaceSmall),
        LinearProgressIndicator(),
      ];
    }

    final breakdown = _viewModel.pricingBreakdown;
    if (breakdown != null) {
      return [
        const SizedBox(height: AppSizes.spaceSmall),
        BPricingBreakdownCard(breakdown: breakdown),
      ];
    }

    if (_viewModel.pricingUnavailable) {
      return const [
        SizedBox(height: AppSizes.spaceSmall),
        BInfoNotice(
          message:
              'Fiyat dökümü şu an alınamadı. İlanı yine de yayınlayabilirsin.',
        ),
      ];
    }

    return const [];
  }

  Widget _segmentedSelector<T>({
    required List<T> options,
    required T selected,
    required String Function(T) labelOf,
    required ValueChanged<T> onSelected,
  }) {
    return Row(
      children: [
        for (var i = 0; i < options.length; i++)
          Expanded(
            child: GestureDetector(
              onTap: () => onSelected(options[i]),
              child: Container(
                margin: EdgeInsets.only(
                  right: i == options.length - 1 ? 0 : AppSizes.spaceSmall,
                ),
                padding: const EdgeInsets.symmetric(vertical: AppSizes.space),
                decoration: BoxDecoration(
                  color: options[i] == selected
                      ? context.accentColor.withValues(alpha: _noticeAlpha)
                      : context.tileColor,
                  borderRadius: AppRadius.innerCircular,
                  border: Border.all(
                    color: options[i] == selected
                        ? context.accentColor
                        : context.dividerColor,
                    width: options[i] == selected ? 2 : 1,
                  ),
                ),
                child: Center(
                  child: Text(
                    labelOf(options[i]),
                    style: context.textTheme.bodyMedium?.copyWith(
                      fontWeight: options[i] == selected
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: options[i] == selected
                          ? context.accentColor
                          : context.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _descriptionTextField() {
    return MyTextfield(
      labelText: "Açıklama *",
      controller: _descriptionController,
      height: _descriptionHeight,
      expands: true,
      // Tam yuvarlak köşe bu yükseklikte metni sıkıştırıyor.
      borderRadius: AppRadius.innerCircular,
    );
  }

  /// Kilitli anahtarın nedeni; tek başına kapalı anahtar bozuk görünür.
  Widget _insuranceLockedNotice() {
    return const Padding(
      padding: EdgeInsets.only(top: AppSizes.spaceSmall),
      child: BInfoNotice(
        message:
            'Bu kategoride sigortalı çalışma zorunlu, ilan bu şekilde '
            'yayınlanır.',
      ),
    );
  }

  Widget _switchTile({
    required String title,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.spaceTiny),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: context.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: context.accentColor,
          ),
        ],
      ),
    );
  }
}
