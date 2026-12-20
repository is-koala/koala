import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/home/presentation/widgets/job_card.dart';
import 'package:koala/employee/features/jobs/models/application_readiness.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/apply_viewmodel.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icon_data.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/button_navbar.dart';
import 'package:koala/product/widgets/form_page_body.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/my_list_tile.dart';
import 'package:koala/product/widgets/my_textfield.dart';
import 'package:koala/product/widgets/settings_hint.dart';
import 'package:koala/product/widgets/warning_notice.dart';

/// Başvuru ekranı. Durum ve eylemler [ApplyViewModel]'de; ekran yalnız
/// çiziyor, ön yazı alanını ve tek seferlik diyalogları yönetiyor.
class ApplyPage extends StatefulWidget {
  const ApplyPage({super.key, required this.viewModel});

  final ApplyViewModel viewModel;

  @override
  State<ApplyPage> createState() => _ApplyPageState();
}

class _ApplyPageState extends State<ApplyPage> {
  final TextEditingController _coverLetterController = TextEditingController();

  ApplyViewModel get _viewModel => widget.viewModel;

  static const int _coverLetterMaxLength = 500;

  /// Ön yazı alanının yüksekliği; diğer formlardaki açıklama alanıyla aynı.
  static const double _coverLetterHeight = 120;

  /// Onay kutusunun dokunma alanı.
  static const double _checkboxSize = 24;

  /// Başarı diyaloğundaki tik dairesi.
  static const double _successCircleSize = 72;
  static const double _successIconSize = 48;

  @override
  void initState() {
    super.initState();
    _viewModel.submit.addListener(_onSubmitResult);
    // Kabuk kullanıcıyı önceden yüklediği için eksikler ilk karede belli;
    // tazeleme geçiş bitince, yoksa animasyonu takıltıyor.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.afterRouteTransition(_viewModel.refreshUser);
    });
  }

  @override
  void dispose() {
    _viewModel.submit.removeListener(_onSubmitResult);
    _coverLetterController.dispose();
    super.dispose();
  }

  void _submit() {
    final coverLetter = _coverLetterController.text.trim();
    _viewModel.submit.execute(coverLetter.isEmpty ? null : coverLetter);
  }

  /// Gönderimin sonucu bir kez tüketilir. Başarı diyaloğu yalnız sunucu kaydı
  /// oluşturunca; hatada form kalır, ön yazı kaybolmasın.
  void _onSubmitResult() {
    final result = _viewModel.submit.result;
    if (result == null) return;
    _viewModel.submit.clearResult();

    switch (result) {
      case Ok():
        _showSuccessDialog(context);
      case Failure(:final error):
        // Ekran şartları önden gösteriyor ama başka cihazdan silinmiş
        // olabilir; hata kodu son söz.
        final requirement = ApplicationRequirement.fromErrorCode(
          error.errorCode,
        );
        if (requirement != null) {
          _showRequirementDialog(requirement);
        } else {
          AppToast.error(context, error.message);
        }
    }
  }

  Future<void> _showRequirementDialog(
    ApplicationRequirement requirement,
  ) async {
    final goToScreen = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.secondaryCircular,
        ),
        title: Text(
          requirement.title,
          style: dialogContext.textTheme.titleMedium,
        ),
        content: Text(
          requirement.description,
          style: dialogContext.textTheme.bodyMedium?.copyWith(
            color: dialogContext.textSecondary,
            height: _dialogLineHeight,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Sonra'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(requirement.actionLabel),
          ),
        ],
      ),
    );

    if (goToScreen != true || !mounted) return;

    // Hedef ekranlar `/users/me`'yi tazeliyor; dönüşte uyarı kendiliğinden
    // kalkar.
    await context.push(requirement.route);
  }

  static const double _dialogLineHeight = 1.4;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: MyAppbar(title: "İşe Başvur"),
      body: FormPageBody(
        child: Padding(
          padding: AppPadding.primaryHorizontal,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppSizes.spaceSmall),
              // Ritim: bölümler arası 24, başlıktan içeriğe 12.
              ListenableBuilder(
                listenable: _viewModel,
                builder: (context, _) {
                  if (!_viewModel.readinessKnown) return _readinessUnknown();
                  if (!_viewModel.readiness.isReady) {
                    return _readinessGroup(_viewModel.readiness);
                  }
                  return const SizedBox.shrink();
                },
              ),
              _sectionTitle('İlan'),
              const SizedBox(height: AppSizes.space),
              JobCard(job: _viewModel.job, openDetailOnTap: false),
              const SizedBox(height: AppSizes.space),
              _coverLetterSection(),
              const SizedBox(height: AppSizes.spaceLarge),
              _requirementsGroup(),
              ListenableBuilder(
                listenable: _viewModel,
                builder: (context, _) => _termsRow(),
              ),
              const SizedBox(height: AppSizes.spaceLarge),
            ],
          ),
        ),
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: Listenable.merge([_viewModel, _viewModel.submit]),
        builder: (context, _) {
          final running = _viewModel.submit.running;
          return ButtonNavbar(
            onPressed: _viewModel.canSubmit && !running ? _submit : null,
            isLoading: running,
            title: _viewModel.submitLabel,
          );
        },
      ),
    );
  }

  /// Eksik şartlar; sunucu ilk eksikte durur ama hepsi gösterilir ki kaç adım
  /// olduğu baştan görülsün.
  Widget _readinessGroup(ApplicationReadiness readiness) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Başvurmadan önce tamamla'),
        const SizedBox(height: AppSizes.space),
        WarningNotice(
          message: 'Bunları tamamlamadan başvuru gönderemezsin.',
          children: [
            for (final requirement in readiness.missing)
              MyListTile(
                icon: _requirementIcon(requirement),
                title: requirement.title,
                onTap: () => context.push(requirement.route),
              ),
          ],
        ),
      ],
    );
  }

  /// Kullanıcı yükleniyorsa gösterge, yüklenemediyse sebep ve tekrar dene.
  Widget _readinessUnknown() {
    final error = _viewModel.userLoadError;
    final Widget content = error != null
        ? Row(
            children: [
              Expanded(
                child: Text(
                  'Başvuru şartlarını kontrol edemedik. $error',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: context.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: AppSizes.spaceSmall),
              TextButton(
                onPressed: _viewModel.retryUser,
                child: const Text('Tekrar dene'),
              ),
            ],
          )
        : const Center(
            child: SizedBox(
              width: AppSizes.icon,
              height: AppSizes.icon,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );

    return Padding(
      key: const ValueKey('apply-readiness-unknown'),
      padding: const EdgeInsets.only(bottom: AppSizes.spaceLarge),
      child: content,
    );
  }

  static AppIconData _requirementIcon(ApplicationRequirement requirement) =>
      switch (requirement) {
        ApplicationRequirement.identity => AppIcons.personalCard,
        ApplicationRequirement.address => AppIcons.location,
        ApplicationRequirement.bankAccount => AppIcons.bank,
      };

  Widget _sectionTitle(String title) =>
      Text(title, style: context.textTheme.titleMedium);

  // --------------------------------------------------------------- Ön yazı

  /// Diğer formlardaki çok satırlı alanın aynısı; gri dolgu devre dışı gibi
  /// durur.
  Widget _coverLetterSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Ön yazı'),
        const SizedBox(height: AppSizes.space),
        MyTextfield(
          labelText: 'Ön yazı (isteğe bağlı)',
          controller: _coverLetterController,
          expands: true,
          height: _coverLetterHeight,
          borderRadius: AppRadius.innerCircular,
          inputFormatters: [
            LengthLimitingTextInputFormatter(_coverLetterMaxLength),
          ],
        ),
        const SettingsHint(
          'İşverene neden uygun olduğunu kısaca anlat. En fazla '
          '$_coverLetterMaxLength karakter.',
        ),
      ],
    );
  }

  // ---------------------------------------------------------- Gereksinimler

  /// İlanın aradığı şartlar; aranmayan şart satır olarak gösterilmez, hiçbiri
  /// aranmıyorsa bölüm hiç çizilmez.
  Widget _requirementsGroup() {
    final job = _viewModel.job;
    final rows = [
      if (job.experienceRequired)
        const MyListTile(icon: AppIcons.work, title: 'Deneyim gerekli'),
      if (job.insuranceRequired)
        const MyListTile(icon: AppIcons.shield, title: 'Sigortalı çalışma'),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Gereksinimler'),
        const SizedBox(height: AppSizes.space),
        MyListGroup(children: rows),
      ],
    );
  }

  // ------------------------------------------------------------- Onay satırı

  Widget _termsRow() {
    final alreadyApplied = _viewModel.alreadyApplied;
    final agreed = _viewModel.agreedToTerms;
    void toggle() => _viewModel.setAgreedToTerms(!agreed);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: _checkboxSize,
          height: _checkboxSize,
          child: Checkbox(
            value: agreed,
            onChanged: alreadyApplied
                ? null
                : (value) => _viewModel.setAgreedToTerms(value ?? false),
            activeColor: context.accentColor,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(
                Radius.circular(AppSizes.spaceTiny),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSizes.spaceSmall),
        Expanded(
          child: GestureDetector(
            onTap: alreadyApplied ? null : toggle,
            child: Text(
              'Başvuru koşullarını ve kullanım şartlarını okudum, kabul ediyorum.',
              style: context.textTheme.bodySmall?.copyWith(
                color: context.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ----------------------------------------------------------- Başarı diyaloğu

  void _showSuccessDialog(BuildContext context) {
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
                'Başvurunuz Alındı!',
                style: context.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSizes.spaceSmall),
              Text(
                '${_viewModel.job.title} için başvurunuz başarıyla gönderildi. '
                'İşveren değerlendirdikten sonra size bildirim göndereceğiz.',
                textAlign: TextAlign.center,
                style: context.textTheme.bodyMedium?.copyWith(
                  color: context.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: AppSizes.spaceLarge),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(dialogContext);
                        context.go('/jobs');
                      },
                      style: _dialogButtonStyle(outlined: true),
                      child: const Text('İşlerime Git'),
                    ),
                  ),
                  const SizedBox(width: AppSizes.space),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(dialogContext);
                        context.go('/explore');
                      },
                      style: _dialogButtonStyle(outlined: false),
                      child: const Text('Keşfetmeye Dön'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  ButtonStyle _dialogButtonStyle({required bool outlined}) {
    final shape = const RoundedRectangleBorder(
      borderRadius: AppRadius.innerCircular,
    );
    final padding = const EdgeInsets.symmetric(vertical: AppSizes.spaceMedium);
    final textStyle = context.textTheme.labelLarge;

    return outlined
        ? OutlinedButton.styleFrom(
            foregroundColor: context.accentColor,
            side: BorderSide(color: context.accentColor),
            shape: shape,
            padding: padding,
            textStyle: textStyle,
          )
        : ElevatedButton.styleFrom(
            backgroundColor: context.accentColor,
            foregroundColor: context.onAccentColor,
            elevation: 0,
            shape: shape,
            padding: padding,
            textStyle: textStyle,
          );
  }
}
