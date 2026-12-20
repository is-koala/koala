import 'dart:async';

import 'package:koala/product/constants/app_info.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/settings/models/identity_chip_result.dart';
import 'package:koala/employee/features/settings/presentation/widgets/identity_step_row.dart';
import 'package:koala/employee/features/settings/presentation/widgets/live_mrz_scanner.dart';
import 'package:koala/employee/features/settings/services/chip_reader.dart';
import 'package:koala/product/widgets/form_page_body.dart';
import 'package:koala/product/widgets/settings_hint.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/extensions/date_extensions.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/button_navbar.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/my_button.dart';
import 'package:koala/product/widgets/my_textfield.dart';
import 'package:koala/employee/features/settings/presentation/viewmodels/identity_chip_viewmodel.dart';

/// Çip ekranının kanıt yerine bir **yön** ile kapanması: `null` zaten
/// "vazgeçti" demek, "Fotoğrafla Devam Et" üçüncü sonuç.
enum IdentityChipHandoff { photos }

/// Kimlik çipini okuyan ekran. Sıra kasıtlı: **önce tek kullanımlık sayı**,
/// sonra MRZ, sonra çip; imzalanacak şey sayı.
///
/// Başarıda [IdentityChipResult], vazgeçilirse ya da NFC yoksa `null`; her hata
/// ekranında "Fotoğrafla Devam Et" ([IdentityChipHandoff.photos]). Çip bir
/// kanıt, kapı değil. iOS kendi NFC sayfasını açtığı için ilerleme orada da
/// yazılıyor.
class IdentityChipPage extends StatefulWidget {
  const IdentityChipPage({super.key, required this.viewModel});

  final IdentityChipViewModel viewModel;

  @override
  State<IdentityChipPage> createState() => _IdentityChipPageState();
}

class _IdentityChipPageState extends State<IdentityChipPage> {
  final TextEditingController _documentNumber = TextEditingController();

  IdentityChipViewModel get _viewModel => widget.viewModel;

  @override
  void dispose() {
    _documentNumber.dispose();
    super.dispose();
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
      appBar: MyAppbar(title: 'Kimlik Kartını Okut'),
      bottomNavigationBar: _bottomBar(),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_viewModel.isPreparing) {
      return const Center(child: CircularProgressIndicator());
    }

    return switch (_viewModel.stage) {
      IdentityChipStage.intro => _intro(),
      IdentityChipStage.manual => _manualForm(),
      IdentityChipStage.scanning => _scanning(),
      IdentityChipStage.reading => _reading(),
      IdentityChipStage.failure => _failure(),
    };
  }

  Widget? _bottomBar() {
    if (_viewModel.isPreparing) return null;

    return switch (_viewModel.stage) {
      IdentityChipStage.intro => ButtonNavbar(
        onPressed: _viewModel.scanAndRead,
        title: 'Kartın Arka Yüzünü Tara',
      ),
      IdentityChipStage.manual => ButtonNavbar(
        onPressed: _viewModel.canReadManually(_documentNumber.text)
            ? _readManually
            : null,
        title: 'Kartı Okut',
      ),
      IdentityChipStage.scanning => null,
      IdentityChipStage.reading => null,
      IdentityChipStage.failure => null,
    };
  }

  /// Okuma kanıtla biterse ekran onunla kapanır.
  Future<void> _finish(Future<IdentityChipResult?> reading) async {
    final result = await reading;
    if (result != null && mounted) context.pop(result);
  }

  void _readManually() =>
      _finish(_viewModel.readManually(_documentNumber.text));

  /// Kimlik ekranı beyan formuyla devam eder; NFC'nin başarısızlığı akış dışına
  /// atmamalı.
  void _abandon() => context.pop();

  void _continueWithPhotos() => context.pop(IdentityChipHandoff.photos);

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _viewModel.birthDate ?? DateTime(now.year - 25),
      firstDate: DateTime(IdentityChipViewModel.earliestYear),
      lastDate: now,
    );
    if (picked != null) _viewModel.setBirthDate(picked);
  }

  Future<void> _pickExpiryDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _viewModel.expiryDate ?? now,
      // Süresi dolmuş kart da okunabiliyor.
      firstDate: DateTime(IdentityChipViewModel.earliestYear),
      lastDate: DateTime(now.year + IdentityChipViewModel.expiryHorizonYears),
    );
    if (picked != null) _viewModel.setExpiryDate(picked);
  }

  // ------------------------------------------------------------------ Giriş

  Widget _intro() {
    return SingleChildScrollView(
      padding: AppPadding.primaryAll,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _infoCard(
            'Kimlik kartının çipini okuyarak doğrulama yapıyoruz. Böylece '
            'bilgileri elle yazman gerekmiyor ve doğrulama çok daha güvenilir '
            'oluyor.',
          ),
          if (Theme.of(context).platform == TargetPlatform.android) ...[
            const SizedBox(height: AppSizes.spaceMedium),
            _infoCard(
              'Metin tanıma modeli ilk taramada internet üzerinden '
              'hazırlanabilir. Hazırlanamazsa bilgileri elle girebilirsin.',
            ),
          ],
          const SizedBox(height: AppSizes.spaceLarge),
          const IdentityStepRow(
            order: 1,
            title: 'Kartın arka yüzünü tara',
            description:
                'Kartı düz bir zemine koy; alt kısmındaki üç satırlık alan '
                'kadraja girsin.',
          ),
          const SizedBox(height: AppSizes.spaceMedium),
          const IdentityStepRow(
            order: 2,
            title: 'Kartı telefonun arkasına yasla',
            description:
                'Çip okunurken kartı ve telefonu hareket ettirme; birkaç '
                'saniye sürüyor.',
          ),
          const SizedBox(height: AppSizes.spaceLarge),
          _manualEntryLink(),
          const SizedBox(height: AppSizes.navBarClearance),
        ],
      ),
    );
  }

  Widget _manualEntryLink() {
    return Center(
      child: TextButton(
        onPressed: _viewModel.openManualEntry,
        child: Text(
          'Kart taranmıyor mu? Bilgileri elle gir',
          style: context.textTheme.bodyMedium?.copyWith(
            color: context.accentColor,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _scanning() {
    return LiveMrzScanner(
      camera: _viewModel.liveCamera,
      onCaptured: (key) => _finish(_viewModel.readLiveKey(key)),
      onFailure: _viewModel.onLiveMrzFailure,
      onManualEntry: _viewModel.openManualEntry,
    );
  }

  // ------------------------------------------------------------ Elle giriş

  Widget _manualForm() {
    return FormPageBody(
      padding: AppPadding.primaryAll,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _infoCard(
            'Bu üç bilgi kartın arka yüzündeki makine okunabilir alanda '
            'yazıyor. Çipi açan anahtar bunlardan üretiliyor, o yüzden '
            'karttakiyle birebir aynı olmalı.',
          ),
          const SizedBox(height: AppSizes.spaceLarge),
          MyTextfield(
            labelText: 'Belge (seri) numarası',
            controller: _documentNumber,
            onChanged: (_) => setState(() {}),
          ),
          SettingsHint('Kimlik kartının ön yüzündeki seri numarası.'),
          const SizedBox(height: AppSizes.spaceMedium),
          _dateField(
            label: 'Doğum tarihi',
            value: _viewModel.birthDate,
            onTap: _pickBirthDate,
          ),
          const SizedBox(height: AppSizes.spaceMedium),
          _dateField(
            label: 'Son geçerlilik tarihi',
            value: _viewModel.expiryDate,
            onTap: _pickExpiryDate,
          ),
          SettingsHint(
            'Kartın üzerinde "Son Geçerlilik Tarihi" olarak yazıyor.',
          ),
          const SizedBox(height: AppSizes.navBarClearance),
        ],
      ),
    );
  }

  Widget _dateField({
    required String label,
    required DateTime? value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.innerCircular,
      child: Container(
        width: double.infinity,
        padding: AppPadding.primaryAll,
        decoration: BoxDecoration(
          borderRadius: AppRadius.innerCircular,
          border: Border.all(color: context.dividerColor),
        ),
        child: Row(
          children: [
            Text(
              label,
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.textSecondary,
              ),
            ),
            const Spacer(),
            Text(
              value == null ? 'Seç' : value.asShortDate,
              style: context.textTheme.bodyMedium?.copyWith(
                color: value == null ? context.textTertiary : null,
                fontWeight: value == null ? null : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- Okuma

  Widget _reading() {
    return Padding(
      padding: AppPadding.primaryAll,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: AppSizes.spaceLarge),
          Text(
            _viewModel.readStep?.label ?? ChipReadStep.waitingForCard.label,
            textAlign: TextAlign.center,
            style: context.textTheme.titleSmall,
          ),
          const SizedBox(height: AppSizes.spaceSmall),
          Text(
            'Kartı ve telefonu okuma bitene kadar hareket ettirme.',
            textAlign: TextAlign.center,
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------- Hata

  Widget _failure() {
    final reason = _viewModel.failure!;

    return SingleChildScrollView(
      padding: AppPadding.primaryAll,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSizes.spaceLarge),
          AppIcon(
            AppIcons.alert,
            size: AppSizes.iconLarge,
            color: AppColors.warning,
          ),
          const SizedBox(height: AppSizes.spaceMedium),
          Text(
            reason.title,
            textAlign: TextAlign.center,
            style: context.textTheme.titleMedium,
          ),
          const SizedBox(height: AppSizes.spaceSmall),
          Text(
            reason.message,
            textAlign: TextAlign.center,
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.textSecondary,
              height: _lineHeight,
            ),
          ),
          const SizedBox(height: AppSizes.spaceLarge),
          // Çip okunamasa da fotoğraflı inceleme her hatada ilk seçenek.
          MyButton(
            onPressed: _continueWithPhotos,
            title: 'Fotoğrafla Devam Et',
          ),
          const SizedBox(height: AppSizes.space),
          if (reason.canRetry) ...[
            MyButton(
              onPressed: _viewModel.retry,
              title: 'Tekrar Dene',
              isReversed: true,
            ),
            const SizedBox(height: AppSizes.space),
          ],
          MyButton(
            onPressed: _abandon,
            title: 'Bilgileri Elle Doğrula',
            isReversed: true,
          ),
          const SizedBox(height: AppSizes.spaceMedium),
          Text(
            'Sorun sürerse ${AppInfo.supportEmail} adresinden bize yazabilirsin.',
            textAlign: TextAlign.center,
            style: context.textTheme.bodySmall?.copyWith(
              color: context.textTertiary,
            ),
          ),
          const SizedBox(height: AppSizes.navBarClearance),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- Ortak

  static const double _lineHeight = 1.4;

  Widget _infoCard(String text) {
    return Container(
      width: double.infinity,
      padding: AppPadding.primaryAll,
      decoration: BoxDecoration(
        color: context.tileColor,
        borderRadius: AppRadius.secondaryCircular,
      ),
      child: Text(
        text,
        style: context.textTheme.bodyMedium?.copyWith(
          color: context.textSecondary,
          height: _lineHeight,
        ),
      ),
    );
  }
}
