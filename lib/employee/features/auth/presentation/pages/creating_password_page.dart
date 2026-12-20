import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/auth/presentation/widgets/consent_checkbox.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/constants/password_rule.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/form_page_body.dart';
import 'package:koala/product/widgets/my_button.dart';
import 'package:koala/product/widgets/password_field.dart';
import 'package:koala/employee/features/auth/presentation/viewmodels/creating_password_viewmodel.dart';
import 'package:koala/product/utils/result.dart';

class CreatingPasswordPage extends StatefulWidget {
  const CreatingPasswordPage({super.key, required this.viewModel});

  final CreatingPasswordViewModel viewModel;

  @override
  State<CreatingPasswordPage> createState() => _CreatingPasswordPageState();
}

class _CreatingPasswordPageState extends State<CreatingPasswordPage> {
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirmPassword = TextEditingController();

  bool _isPasswordHidden = true;
  bool _isConfirmPasswordHidden = true;

  CreatingPasswordViewModel get _viewModel => widget.viewModel;

  bool get _passwordsMatch =>
      _password.text == _confirmPassword.text && _password.text.isNotEmpty;

  bool get _isPasswordStrong => PasswordRule.isSatisfiedBy(_password.text);

  @override
  void dispose() {
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final result = await _viewModel.submit(
      password: _password.text,
      confirmation: _confirmPassword.text,
    );
    if (result == null || !mounted) return;

    switch (result) {
      case Ok(:final value):
        context.go(value);
      case Failure(:final error):
        AppToast.error(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: AppIcon(AppIcons.arrowLeft, color: context.textPrimary),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _viewModel,
          builder: (context, _) => _body(),
        ),
      ),
    );
  }

  /// Hazırlık sürüyor, hazırlık başarısız ve form.
  Widget _body() {
    if (_viewModel.isPreparing) {
      return Center(
        child: CircularProgressIndicator(color: context.accentColor),
      );
    }

    final error = _viewModel.preparationError;
    if (error != null) {
      return _errorSection(error);
    }

    return FormPageBody(
      child: Center(
        child: Padding(
          padding: AppPadding.primaryAll,
          child: Column(
            children: [
              _formSection(),
              _consentsSection(),
              MyButton(
                onPressed: _viewModel.canSubmit ? _submit : null,
                title: _viewModel.isBusiness ? "DEVAM ET" : "BİTİR",
                isLoading: _viewModel.isSubmitting,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _errorSection(String message) {
    return Padding(
      padding: AppPadding.primaryAll,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppIcon(
            AppIcons.cancelCircle,
            color: AppColors.danger,
            size: AppSizes.iconLarge,
          ),
          const SizedBox(height: AppSizes.spaceMedium),
          Text(
            message,
            style: context.textTheme.bodyLarge?.copyWith(
              color: context.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSizes.sectionSpace),
          MyButton(onPressed: _viewModel.bootstrap, title: 'TEKRAR DENE'),
          const SizedBox(height: AppSizes.spaceSmall),
          TextButton(
            onPressed: () => context.go('/auth/register-type'),
            child: Text(
              'Kayıt ekranına dön',
              style: context.textTheme.labelLarge?.copyWith(
                color: context.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Zorunlular işaretlenmeden buton açılmaz.
  Widget _consentsSection() {
    if (_viewModel.agreements.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: AppPadding.horizontalSmall,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final agreement in _viewModel.agreements)
            ConsentCheckbox(
              label: agreement.type.consentLabel,
              linkText: agreement.type.displayName,
              contentUrl: agreement.contentUrl,
              isMandatory: agreement.mandatory,
              value: _viewModel.isConsentGranted(agreement.id),
              onChanged: (value) =>
                  _viewModel.toggleConsent(agreement.id, value),
            ),
          const SizedBox(height: AppSizes.space),
        ],
      ),
    );
  }

  Widget _formSection() {
    return Padding(
      padding: AppPadding.horizontalSmall,
      child: Column(
        children: [
          Text(
            "Şifrenizi Oluşturalım",
            style: context.textTheme.displayMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSizes.sectionSpace),
          PasswordField(
            labelText: "Şifre",
            controller: _password,
            isHidden: _isPasswordHidden,
            onToggle: () =>
                setState(() => _isPasswordHidden = !_isPasswordHidden),
            onChanged: (value) => setState(() {}),
          ),
          const SizedBox(height: AppSizes.space),
          PasswordField(
            labelText: "Şifre Tekrar",
            controller: _confirmPassword,
            isHidden: _isConfirmPasswordHidden,
            onToggle: () => setState(
              () => _isConfirmPasswordHidden = !_isConfirmPasswordHidden,
            ),
            onChanged: (value) => setState(() {}),
          ),
          const SizedBox(height: AppSizes.spaceMedium),
          if (_password.text.isNotEmpty) _passwordHints(),
          const SizedBox(height: AppSizes.space),
        ],
      ),
    );
  }

  Widget _passwordHints() {
    return Container(
      padding: AppPadding.card,
      decoration: BoxDecoration(
        color: context.tileColor,
        borderRadius: AppRadius.primaryCircular,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _hintRow(
            isOk: _isPasswordStrong,
            okText: 'Güçlü şifre',
            failText: 'Şifre güçlendirilmeli',
            failColor: AppColors.warning,
          ),
          if (!_isPasswordStrong) ...[
            const SizedBox(height: AppSizes.spaceSmall),
            Text(
              '• En az 8 karakter\n• Büyük harf, küçük harf ve rakam içermeli',
              style: context.textTheme.labelMedium,
            ),
          ],
          if (_confirmPassword.text.isNotEmpty) ...[
            const SizedBox(height: AppSizes.spaceSmall),
            _hintRow(
              isOk: _passwordsMatch,
              okText: 'Şifreler eşleşiyor',
              failText: 'Şifreler eşleşmiyor',
              failColor: AppColors.danger,
            ),
          ],
        ],
      ),
    );
  }

  Widget _hintRow({
    required bool isOk,
    required String okText,
    required String failText,
    required Color failColor,
  }) {
    final color = isOk ? AppColors.success : failColor;
    return Row(
      children: [
        AppIcon(
          isOk ? AppIcons.checkCircle : AppIcons.cancelCircle,
          color: color,
          size: AppSizes.iconMedium,
        ),
        const SizedBox(width: AppSizes.spaceSmall),
        Text(
          isOk ? okText : failText,
          style: context.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w500,
            color: color,
          ),
        ),
      ],
    );
  }
}
