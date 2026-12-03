import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:koala/employee/features/auth/presentation/company_identity_gate.dart';
import 'package:koala/employee/features/auth/presentation/registration_routes.dart';
import 'package:koala/employee/features/company_detail/models/company.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/models/confirmed_address.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/confirmed_address_field.dart';
import 'package:koala/product/widgets/form_page_body.dart';
import 'package:koala/product/widgets/my_button.dart';
import 'package:koala/product/widgets/my_textfield.dart';
import 'package:koala/employee/features/auth/presentation/viewmodels/company_informations_viewmodel.dart';
import 'package:koala/product/utils/result.dart';

class CompanyInformationsPage extends StatefulWidget {
  const CompanyInformationsPage({
    super.key,
    required this.viewModel,
    this.onSaved,
  });

  final CompanyInformationsViewModel viewModel;

  /// Testte kayıttan sonraki geçişi gözlemek için.
  final VoidCallback? onSaved;

  @override
  State<CompanyInformationsPage> createState() =>
      _CompanyInformationsPageState();
}

class _CompanyInformationsPageState extends State<CompanyInformationsPage> {
  final TextEditingController _companyName = TextEditingController();
  final TextEditingController _taxNumber = TextEditingController();
  final TextEditingController _companyPhone = TextEditingController();
  final TextEditingController _companyEmail = TextEditingController();
  final TextEditingController _website = TextEditingController();
  final TextEditingController _description = TextEditingController();

  CompanyInformationsViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    // Avatar rengi ve baş harfleri firma adından; ad değiştikçe yeniden
    // çizilir.
    _companyName.addListener(_onCompanyNameChanged);
  }

  @override
  void dispose() {
    _companyName.removeListener(_onCompanyNameChanged);
    _companyName.dispose();
    _taxNumber.dispose();
    _companyPhone.dispose();
    _companyEmail.dispose();
    _website.dispose();
    _description.dispose();
    super.dispose();
  }

  void _onCompanyNameChanged() => setState(() {});

  bool get _canGoBack => context.canPop();

  void _goBack() {
    if (_canGoBack) {
      context.pop();
      return;
    }

    context.go(RegistrationRoutes.employerType);
  }

  String get _companyInitials {
    final text = _companyName.text.trim();
    if (text.isEmpty) return 'Logo';
    return text.length >= 2
        ? text.substring(0, 2).toUpperCase()
        : text[0].toUpperCase();
  }

  Future<void> _pickLogo() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 88,
      maxWidth: 1600,
    );
    if (image == null || !mounted) return;
    _viewModel.setLogo(image.path);
  }

  Future<void> _pickAddress() async {
    final picked = await context.push<ConfirmedAddress>(
      '/pick-address',
      extra: _viewModel.address,
    );
    if (picked == null || !mounted) return;
    _viewModel.setAddress(picked);
  }

  Future<void> _save() async {
    final result = await _viewModel.save((
      name: _companyName.text,
      taxNumber: _taxNumber.text,
      phoneNumber: _companyPhone.text,
      email: _companyEmail.text,
      website: _website.text,
      description: _description.text,
    ));
    if (result == null || !mounted) return;

    switch (result) {
      case Ok():
        AppToast.success(context, 'Şirket bilgileri başarıyla kaydedildi');
        final onSaved = widget.onSaved;
        if (onSaved != null) {
          onSaved();
        } else if (context.canPop()) {
          // Ayarlardan açıldıysa geri dönmek yeter; açan ekran sağlayıcıyı
          // izliyor.
          context.pop(true);
        } else {
          // Kayıt akışında yığında başka sayfa yok.
          context.go('/business/home');
        }
      // Sunucu son söz: ret gelirse onarım akışı açılır, form arkada
      // taslağıyla bekler.
      case Failure(:final error)
          when CompanyIdentityGate.isIdentityRequired(error):
        await CompanyIdentityGate.startVerification(context);
      case Failure(:final error):
        AppToast.error(context, error.message);
    }
  }

  /// Logo kutusuyla aynı boyda.
  static const double _descriptionHeight = 100;

  static const double _logoBoxWidth = 80;
  static const double _avatarRadius = 40;
  static const double _editBadgeSize = 30;
  static const double _editBadgeBorder = 2;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => _scaffold(),
    );
  }

  Widget _scaffold() {
    return PopScope<Object?>(
      canPop: _canGoBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: AppIcon(AppIcons.arrowLeft, color: context.textPrimary),
            onPressed: _goBack,
          ),
        ),
        body: SafeArea(
          child: FormPageBody(
            child: Padding(
              padding: AppPadding.authContent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _formSection(),
                  MyButton(
                    key: const ValueKey('company-save'),
                    onPressed: _save,
                    title: "KAYDET",
                    isLoading: _viewModel.isSaving,
                  ),
                  const SizedBox(height: AppSizes.spaceLarge),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _formSection() {
    return Padding(
      padding: AppPadding.horizontalSmall,
      child: Column(
        children: [
          Text(
            "Şirket Bilgilerini Giriniz",
            style: context.textTheme.displayMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSizes.spaceXLarge),
          MyTextfield(
            labelText: "Firma Adı*",
            controller: _companyName,
            keyboardType: TextInputType.text,
          ),
          const SizedBox(height: AppSizes.spaceMedium),
          ConfirmedAddressField(
            value: _viewModel.address,
            label: 'Şirket adresi *',
            onTap: _pickAddress,
          ),
          const SizedBox(height: AppSizes.spaceMedium),
          MyTextfield(
            labelText: "Vergi Numarası*",
            controller: _taxNumber,
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: AppSizes.spaceMedium),
          _companyTypePicker(),
          const SizedBox(height: AppSizes.spaceMedium),
          MyTextfield(
            labelText: "Şirket Numarası*",
            controller: _companyPhone,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: AppSizes.spaceMedium),
          MyTextfield(
            labelText: "Şirket E-posta*",
            controller: _companyEmail,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: AppSizes.spaceMedium),
          MyTextfield(
            labelText: "Website",
            controller: _website,
            keyboardType: TextInputType.url,
          ),
          const SizedBox(height: AppSizes.spaceMedium),
          _descriptionRow(),
          const SizedBox(height: AppSizes.spaceXLarge),
        ],
      ),
    );
  }

  Widget _companyTypePicker() {
    return DropdownButtonFormField<CompanyType>(
      initialValue: _viewModel.companyType,
      decoration: const InputDecoration(
        labelText: 'Şirket Türü*',
        border: OutlineInputBorder(),
      ),
      items: CompanyType.values
          .map(
            (type) =>
                DropdownMenuItem(value: type, child: Text(type.displayName)),
          )
          .toList(),
      onChanged: (type) {
        if (type != null) _viewModel.setCompanyType(type);
      },
    );
  }

  Widget _descriptionRow() {
    return Row(
      children: [
        Expanded(
          child: MyTextfield(
            labelText: "Açıklama",
            controller: _description,
            height: _descriptionHeight,
            expands: true,
          ),
        ),
        const SizedBox(width: AppSizes.spaceMedium),
        _logoPicker(),
      ],
    );
  }

  Widget _logoPicker() {
    final avatar = AppColors.avatarColorFor(_companyName.text.trim());

    return GestureDetector(
      onTap: _pickLogo,
      child: SizedBox(
        width: _logoBoxWidth,
        height: _descriptionHeight,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CircleAvatar(
              radius: _avatarRadius,
              backgroundColor: avatar.background,
              backgroundImage: _viewModel.logoPath == null
                  ? null
                  : FileImage(File(_viewModel.logoPath!)),
              child: _viewModel.logoPath == null
                  ? Text(
                      _companyInitials,
                      style: context.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: avatar.foreground,
                      ),
                    )
                  : null,
            ),
            Positioned(
              bottom: AppSizes.spaceTiny,
              right: AppSizes.spaceTiny,
              child: Container(
                width: _editBadgeSize,
                height: _editBadgeSize,
                decoration: BoxDecoration(
                  color: context.accentColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: context.backgroundColor,
                    width: _editBadgeBorder,
                  ),
                ),
                child: AppIcon(
                  AppIcons.edit,
                  size: AppSizes.iconSmall,
                  color: context.onAccentColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
