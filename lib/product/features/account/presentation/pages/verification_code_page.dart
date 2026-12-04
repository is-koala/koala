import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/auth/models/pending_verification.dart';
import 'package:koala/product/features/account/presentation/viewmodels/verification_code_viewmodel.dart';
import 'package:koala/product/widgets/form_page_body.dart';
import 'package:koala/product/widgets/settings_hint.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/button_navbar.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/my_textfield.dart';

/// E-posta / telefon değişikliğinin 6 haneli kod ekranı; onaylanana kadar eski
/// değer geçerli.
class VerificationCodePage extends StatefulWidget {
  const VerificationCodePage({
    super.key,
    required this.viewModel,
    this.onFinished,
  });

  final VerificationCodeViewModel viewModel;

  /// Tamamlandıysa `true`, kayıt geçersizse `false`. Verilmezse ekran
  /// `context.pop(sonuç)` ile kapanır.
  final ValueChanged<bool>? onFinished;

  @override
  State<VerificationCodePage> createState() => _VerificationCodePageState();
}

class _VerificationCodePageState extends State<VerificationCodePage> {
  final TextEditingController code = TextEditingController();

  VerificationCodeViewModel get _viewModel => widget.viewModel;

  PendingVerification get verification => _viewModel.verification;

  bool get isConfirming => _viewModel.isConfirming;

  bool get hasTimeLeft => _viewModel.hasTimeLeft;

  String get remainingLabel => _viewModel.remainingLabel;

  int get resendCooldownSeconds => _viewModel.resendCooldownSeconds;

  bool get canResend => _viewModel.canResend;

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> confirm() async {
    final result = await _viewModel.confirm(code.text);
    if (!mounted) return;

    switch (result) {
      case Ok():
        AppToast.success(
          context,
          verification.isEmail
              ? 'E-posta adresiniz doğrulandı.'
              : 'Telefon numaranız doğrulandı.',
        );
        _finish(true);
      case Failure(:final error):
        // Başkasının ya da olmayan kayıt: kod girmenin anlamı kalmadı,
        // kullanıcı baştan başlamalı. Tipe bakılıyor, durum koduna değil (#86).
        if (error.type == ApiErrorType.forbidden ||
            error.type == ApiErrorType.notFound) {
          AppToast.error(
            context,
            'Bu doğrulama artık geçerli değil. Değişikliği baştan yapın.',
          );
          _finish(false);
          return;
        }
        AppToast.error(context, error.message);
        // Hatalı ya da süresi dolmuş kod: kullanıcı yeniden dener. Eksik hane
        // istemcide yakalandıysa yazdığı kalır.
        final checkedLocally =
            error.type == ApiErrorType.validation && error.statusCode == null;
        if (!checkedLocally) code.clear();
    }
  }

  Future<void> resend() async {
    final outcome = await _viewModel.resend();
    if (outcome == null || !mounted) return;

    switch (outcome) {
      case (ResendOutcome.failed, final message):
        AppToast.error(context, message ?? 'Kod gönderilemedi.');
      case (ResendOutcome.alreadyVerified, _):
        // "Yeni kod gönderildi" demek kullanıcıyı boşuna bekletirdi. `true`
        // ile çıkılıyor ki çağıranın doğrulama zinciri kesilmesin.
        AppToast.success(
          context,
          verification.isEmail
              ? 'E-posta adresiniz zaten doğrulanmış.'
              : 'Telefon numaranız zaten doğrulanmış.',
        );
        _finish(true);
      case (ResendOutcome.sent, _):
        code.clear();
        AppToast.success(context, 'Yeni kod gönderildi.');
    }
  }

  void _finish(bool verified) {
    final onFinished = widget.onFinished;
    if (onFinished != null) {
      onFinished(verified);
    } else {
      context.pop(verified);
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
    return Scaffold(
      appBar: MyAppbar(title: 'Doğrulama Kodu'),
      bottomNavigationBar: ButtonNavbar(
        onPressed: isConfirming ? null : confirm,
        title: 'Onayla',
        isLoading: isConfirming,
      ),
      body: FormPageBody(
        padding: AppPadding.primaryAll,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(verification.instruction, style: context.textTheme.titleSmall),
            const SizedBox(height: AppSizes.spaceLarge),
            MyTextfield(
              labelText: 'Doğrulama Kodu',
              controller: code,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(
                  VerificationCodeViewModel.codeLength,
                ),
              ],
            ),
            const SizedBox(height: AppSizes.space),
            _remainingLine(),
            const SizedBox(height: AppSizes.spaceLarge),
            _resendRow(),
          ],
        ),
      ),
    );
  }

  /// Kalan süre sunucunun son kullanma anından (eski sunucuda tahmin).
  /// Geçerliliğe sunucu karar verdiği için giriş kapatılmaz.
  Widget _remainingLine() {
    return SettingsHint(
      hasTimeLeft
          ? 'Kodun geçerlilik süresi: $remainingLabel'
          : 'Kodun süresi dolmuş olabilir. Geçmediyse yeni bir kod isteyin.',
      padding: AppPadding.primaryLeft,
    );
  }

  /// Tekrar gönderme aslında `PATCH`'in tekrarı; soğuma dolana kadar kapalı.
  Widget _resendRow() {
    return Container(
      width: double.infinity,
      padding: AppPadding.card,
      decoration: BoxDecoration(
        color: context.tileColor,
        borderRadius: AppRadius.innerCircular,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Kod ulaşmadı mı?',
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.textSecondary,
            ),
          ),
          const SizedBox(height: AppSizes.spaceTiny),
          TextButton(
            onPressed: canResend ? resend : null,
            child: Text(
              'Kodu tekrar gönder',
              style: context.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: canResend ? context.accentColor : context.textTertiary,
              ),
            ),
          ),
          if (resendCooldownSeconds > 0)
            SettingsHint(
              '$resendCooldownSeconds saniye sonra tekrar isteyebilirsiniz.',
              padding: AppPadding.primaryLeft,
            ),
        ],
      ),
    );
  }
}
