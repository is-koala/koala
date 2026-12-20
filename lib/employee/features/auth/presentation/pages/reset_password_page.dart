import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/auth/presentation/viewmodels/reset_password_viewmodel.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/form_page_body.dart';
import 'package:koala/product/widgets/my_button.dart';
import 'package:koala/product/widgets/my_textfield.dart';

class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({
    super.key,
    required this.viewModel,
    this.onCompleted,
  });

  final ResetPasswordViewModel viewModel;

  /// Testte başarıdan sonraki geçişi gözlemek için; yoksa girişe gider.
  final VoidCallback? onCompleted;

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final result = await widget.viewModel.submit(
      password: _password.text,
      confirmation: _confirmation.text,
    );
    if (result == null || !mounted) return;

    switch (result) {
      case Ok():
        AppToast.success(
          context,
          'Şifren güncellendi. Şimdi giriş yapabilirsin.',
        );
        final onCompleted = widget.onCompleted;
        if (onCompleted != null) {
          onCompleted();
        } else {
          context.go('/auth/login');
        }
      case Failure(:final error):
        AppToast.error(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Şifremi Yenile')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.viewModel,
          builder: (context, _) => FormPageBody(
            padding: AppPadding.authContent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Yeni şifreni oluştur',
                  style: context.textTheme.displayMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSizes.sectionSpace),
                MyTextfield(
                  labelText: 'Yeni Şifre',
                  controller: _password,
                  isObscureText: true,
                  keyboardType: TextInputType.visiblePassword,
                ),
                const SizedBox(height: AppSizes.spaceMedium),
                MyTextfield(
                  labelText: 'Yeni Şifre Tekrar',
                  controller: _confirmation,
                  isObscureText: true,
                  keyboardType: TextInputType.visiblePassword,
                ),
                const SizedBox(height: AppSizes.sectionSpace),
                MyButton(
                  key: const ValueKey('reset-password-submit'),
                  onPressed: _submit,
                  title: 'ŞİFREYİ GÜNCELLE',
                  isLoading: widget.viewModel.isSaving,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
