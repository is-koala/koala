import 'package:material_ui/material_ui.dart';
import 'package:koala/product/widgets/warning_notice.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/product/constants/password_rule.dart';
import 'package:koala/product/features/account/presentation/viewmodels/change_password_viewmodel.dart';
import 'package:koala/product/widgets/form_page_body.dart';
import 'package:koala/product/widgets/settings_hint.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/button_navbar.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/password_field.dart';

/// Parola değiştirme; iki tarafın ayarları da açıyor.
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({
    super.key,
    required this.viewModel,
    this.onCompleted,
  });

  final ChangePasswordViewModel viewModel;

  /// Verilmezse ekran kendini kapatır.
  final VoidCallback? onCompleted;

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final TextEditingController currentPassword = TextEditingController();
  final TextEditingController newPassword = TextEditingController();
  final TextEditingController confirmation = TextEditingController();

  bool isCurrentHidden = true;
  bool isNewHidden = true;
  bool isConfirmationHidden = true;

  ChangePasswordViewModel get _viewModel => widget.viewModel;

  @override
  void dispose() {
    currentPassword.dispose();
    newPassword.dispose();
    confirmation.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final result = await _viewModel.submit(
      current: currentPassword.text,
      next: newPassword.text,
      repeated: confirmation.text,
    );
    if (result == null || !mounted) return;

    switch (result) {
      case Failure(:final error):
        AppToast.error(context, error.message);
      case Ok():
        AppToast.success(
          context,
          'Şifreniz güncellendi. Diğer cihazlardaki oturumlarınız kapatıldı.',
        );
        final onCompleted = widget.onCompleted;
        if (onCompleted != null) {
          onCompleted();
        } else {
          context.pop();
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MyAppbar(title: 'Şifreyi Değiştir'),
      bottomNavigationBar: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) => ButtonNavbar(
          onPressed: _viewModel.isSaving ? null : submit,
          title: 'Kaydet',
          isLoading: _viewModel.isSaving,
        ),
      ),
      body: FormPageBody(
        child: Padding(
          padding: AppPadding.primaryAll,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sessionWarning(),
              const SizedBox(height: AppSizes.spaceLarge),
              PasswordField(
                labelText: 'Mevcut Şifre',
                controller: currentPassword,
                isHidden: isCurrentHidden,
                onToggle: () =>
                    setState(() => isCurrentHidden = !isCurrentHidden),
              ),
              const SizedBox(height: AppSizes.spaceMedium),
              PasswordField(
                labelText: 'Yeni Şifre',
                controller: newPassword,
                isHidden: isNewHidden,
                onToggle: () => setState(() => isNewHidden = !isNewHidden),
              ),
              SettingsHint(PasswordRule.requirement),
              const SizedBox(height: AppSizes.spaceMedium),
              PasswordField(
                labelText: 'Yeni Şifre Tekrar',
                controller: confirmation,
                isHidden: isConfirmationHidden,
                onToggle: () => setState(
                  () => isConfirmationHidden = !isConfirmationHidden,
                ),
              ),
              const SizedBox(height: AppSizes.sectionSpace),
            ],
          ),
        ),
      ),
    );
  }

  /// Sunucu parola değişince diğer bütün oturumları kapatıyor; kullanıcı bunu
  /// önceden bilmeli.
  Widget _sessionWarning() {
    return const WarningNotice(
      icon: AppIcons.shield,
      message:
          'Şifrenizi değiştirdiğinizde bu cihaz dışındaki bütün '
          'oturumlarınız kapanacak. Bu cihazda açık kalırsınız.',
    );
  }
}
