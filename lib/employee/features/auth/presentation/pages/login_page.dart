import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/auth/presentation/widgets/auth_legal_footer.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/form_page_body.dart';
import 'package:koala/product/widgets/my_button.dart';
import 'package:koala/product/widgets/my_textfield.dart';
import 'package:koala/product/widgets/password_field.dart';
import 'package:koala/employee/features/auth/presentation/viewmodels/login_viewmodel.dart';
import 'package:koala/product/utils/result.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.viewModel});

  final LoginViewModel viewModel;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();

  bool _isPasswordHidden = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final result = await widget.viewModel.login(
      email: _email.text,
      password: _password.text,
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
      backgroundColor: context.backgroundColor,
      // Yasal alt satır CTA değil; klavyenin arkasında kalabilir.
      appBar: AppBar(
        leading: IconButton(
          icon: AppIcon(AppIcons.arrowLeft, color: context.textPrimary),
          onPressed: () => context.pop(),
        ),
      ),
      bottomNavigationBar: const AuthLegalFooter(),
      body: SafeArea(
        child: FormPageBody(
          child: Center(
            child: Container(
              padding: AppPadding.authContent,
              child: Column(
                children: [
                  _formSection(context),
                  ListenableBuilder(
                    listenable: widget.viewModel,
                    builder: (context, _) => _actionsSection(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _formSection(BuildContext context) {
    return Container(
      padding: AppPadding.horizontalSmall,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Tekrardan Hoş Geldin!",
            style: context.textTheme.displayMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSizes.sectionSpace),
          MyTextfield(
            key: const ValueKey('login-email'),
            labelText: 'E-posta',
            controller: _email,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: AppSizes.space),
          PasswordField(
            key: const ValueKey('login-password'),
            labelText: 'Şifre',
            controller: _password,
            isHidden: _isPasswordHidden,
            onToggle: () =>
                setState(() => _isPasswordHidden = !_isPasswordHidden),
          ),
          const SizedBox(height: AppSizes.spaceSmall),
          Padding(
            padding: AppPadding.primaryLeft,
            child: GestureDetector(
              onTap: () => context.push('/auth/forgot-password'),
              child: Text(
                'Şifrenizi mi unuttunuz?',
                style: context.textTheme.bodyMedium?.copyWith(
                  color: context.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSizes.spaceMedium),
        ],
      ),
    );
  }

  Widget _actionsSection(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: AppSizes.buttonHeight,
          child: MyButton(
            key: const ValueKey('login-submit'),
            onPressed: _login,
            title: 'GİRİŞ YAP',
            isLoading: widget.viewModel.isSubmitting,
          ),
        ),
        // Google ile giriş/kayıt şimdilik yok; GoogleAuthButton ve AuthDivider
        // geri gelince buraya eklenir.
      ],
    );
  }
}
