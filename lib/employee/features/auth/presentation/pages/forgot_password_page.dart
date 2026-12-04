import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/auth/presentation/viewmodels/forgot_password_viewmodel.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/form_page_body.dart';
import 'package:koala/product/widgets/my_button.dart';
import 'package:koala/product/widgets/my_textfield.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key, required this.viewModel, this.onSent});

  final ForgotPasswordViewModel viewModel;

  /// Testte gönderimden sonraki geçişi gözlemek için; yoksa ekran kapanır.
  final VoidCallback? onSent;

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final result = await widget.viewModel.send(_email.text);
    if (result == null || !mounted) return;

    switch (result) {
      case Ok():
        AppToast.success(
          context,
          'Hesap varsa şifre yenileme bağlantısı e-postana gönderildi.',
        );
        final onSent = widget.onSent;
        if (onSent != null) {
          onSent();
        } else {
          context.pop();
        }
      case Failure(:final error):
        AppToast.error(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Şifremi Unuttum')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.viewModel,
          builder: (context, _) => FormPageBody(
            padding: AppPadding.authContent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'E-postana yenileme bağlantısı gönderelim',
                  style: context.textTheme.displayMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSizes.sectionSpace),
                MyTextfield(
                  key: const ValueKey('forgot-password-email'),
                  labelText: 'E-posta',
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: AppSizes.sectionSpace),
                MyButton(
                  key: const ValueKey('forgot-password-submit'),
                  onPressed: _send,
                  title: 'BAĞLANTI GÖNDER',
                  isLoading: widget.viewModel.isSending,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
