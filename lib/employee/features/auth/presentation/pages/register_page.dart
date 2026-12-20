import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/auth/presentation/widgets/auth_legal_footer.dart';
import 'package:koala/employee/features/auth/presentation/viewmodels/register_viewmodel.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/form_page_body.dart';
import 'package:koala/product/widgets/my_button.dart';
import 'package:koala/product/widgets/my_textfield.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, required this.viewModel});

  final RegisterViewModel viewModel;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final TextEditingController _firstName = TextEditingController();
  final TextEditingController _lastName = TextEditingController();
  final TextEditingController _email = TextEditingController();

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    final result = await widget.viewModel.register(
      firstName: _firstName.text,
      lastName: _lastName.text,
      email: _email.text,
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
            child: Padding(
              padding: AppPadding.authContent,
              child: Column(
                children: [_formSection(context), _actionsSection(context)],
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
            widget.viewModel.isBusiness
                ? "İş Hesabınızı Açalım!"
                : "Haydi Kayıt Olalım!",
            style: context.textTheme.displayMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSizes.sectionSpace),
          Row(
            children: [
              Expanded(
                child: MyTextfield(
                  labelText: "Ad",
                  controller: _firstName,
                  keyboardType: TextInputType.name,
                ),
              ),
              const SizedBox(width: AppSizes.space),
              Expanded(
                child: MyTextfield(
                  labelText: "Soyad",
                  controller: _lastName,
                  keyboardType: TextInputType.name,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.space),
          MyTextfield(
            labelText: 'E-posta',
            controller: _email,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: AppSizes.spaceLarge),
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
          child: ListenableBuilder(
            listenable: widget.viewModel,
            builder: (context, _) => MyButton(
              onPressed: _register,
              title: 'KAYIT OL',
              isLoading: widget.viewModel.isSubmitting,
            ),
          ),
        ),
        // Google ile giriş/kayıt şimdilik yok; GoogleAuthButton ve AuthDivider
        // geri gelince buraya eklenir.
      ],
    );
  }
}
