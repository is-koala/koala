import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/business/features/home/presentation/widgets/b_info_notice.dart';
import 'package:koala/business/features/home/presentation/widgets/b_selection_field.dart';
import 'package:koala/business/features/transport/models/transport_plan_draft.dart';
import 'package:koala/business/features/transport/presentation/pages/b_shuttle_editor_page.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/features/transport/models/transport_plan.dart';
import 'package:koala/business/features/transport/presentation/viewmodels/b_transport_plan_viewmodel.dart';
import 'package:koala/product/features/transport/services/transport_service.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/product/router/business_routes.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/button_navbar.dart';
import 'package:koala/product/widgets/confirm_dialog.dart';
import 'package:koala/product/widgets/form_page_body.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/my_textfield.dart';
import 'package:koala/product/widgets/option_sheet.dart';

/// - **İlan modu** ([jobId] dolu): plan sunucudan okunur (`404` → boş taslak),
///   *Kaydet* `PUT` atar ve [TransportPlan] ile kapanır.
/// - **Taslak modu** (ilan oluşturma): sunucuya gidilmez, [TransportPlanDraft]
///   ile kapanır; ilan açılınca form yazar.
class BTransportPlanArgs {
  const BTransportPlanArgs({
    this.jobId,
    this.initial,
    this.original,
    this.jobStart,
  });

  final String? jobId;

  /// Boşsa boş taslak ya da (ilan modunda) sunucudan okunur.
  final TransportPlanDraft? initial;

  /// Silme uyarısının koltuk sayısı buradan.
  final TransportPlan? original;

  final DateTime? jobStart;

  BTransportPlanViewModel createViewModel({TransportService? service}) =>
      BTransportPlanViewModel(
        jobId: jobId,
        initial: initial,
        original: original,
        service: service,
      );
}

/// Ulaşım planı düzenleyicisi (#197).
class BTransportPlanPage extends StatefulWidget {
  const BTransportPlanPage({
    super.key,
    required this.args,
    required this.viewModel,
  });

  final BTransportPlanArgs args;

  final BTransportPlanViewModel viewModel;

  @override
  State<BTransportPlanPage> createState() => _BTransportPlanPageState();
}

class _BTransportPlanPageState extends State<BTransportPlanPage> {
  BTransportPlanViewModel get _viewModel => widget.viewModel;

  late final _allowanceController = TextEditingController();
  late final _allowanceNoteController = TextEditingController();
  late final _notesController = TextEditingController();
  int? _filledRevision;

  @override
  void initState() {
    super.initState();
    _fillFields();
    _viewModel.addListener(_fillFields);
  }

  @override
  void dispose() {
    _viewModel.removeListener(_fillFields);
    _allowanceController.dispose();
    _allowanceNoteController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  /// Sunucudan okunan plan taslağın yerine geçince alanlar yeniden dolar;
  /// her bildirimde doldurmak kullanıcının yazdığını silerdi.
  void _fillFields() {
    if (_filledRevision == _viewModel.draftRevision) return;
    _filledRevision = _viewModel.draftRevision;
    final draft = _viewModel.draft;
    _allowanceController.text = BTransportPlanViewModel.allowanceText(
      draft.allowanceAmount,
    );
    _allowanceNoteController.text = draft.allowanceNote;
    _notesController.text = draft.notes;
  }

  Future<void> _pickMethod(ShuttleDirection direction) async {
    final picked = await OptionSheet.show<TransportMethod>(
      context,
      title: '${direction.displayName} yöntemi',
      options: TransportMethod.values,
      selected: _viewModel.draft.methodFor(direction),
      labelOf: (method) => method.displayName,
    );
    if (picked == null || !mounted) return;
    _viewModel.setMethod(direction, picked);
  }

  Future<void> _addShuttle(ShuttleDirection direction) =>
      _openShuttleEditor(ShuttleDraft(direction: direction), null);

  Future<void> _editShuttle(int index) =>
      _openShuttleEditor(_viewModel.draft.shuttles[index], index);

  Future<void> _openShuttleEditor(ShuttleDraft shuttle, int? index) async {
    final saved = await context.push<ShuttleDraft>(
      BusinessRoutes.transportShuttle,
      extra: BShuttleEditorArgs(
        shuttle: shuttle,
        jobStart: widget.args.jobStart,
      ),
    );
    if (saved == null || !mounted) return;
    _viewModel.putShuttle(index, saved);
  }

  /// Koltuğu olan servisi silmek onay ister.
  Future<void> _removeShuttle(int index) async {
    final seats = _viewModel.draft.shuttles[index].droppedSeatsIfRemoved;
    if (seats > 0) {
      final confirmed = await ConfirmDialog.show(
        context,
        title: 'Servisi sil',
        message:
            '$seats çalışanın koltuğu düşecek; plan kaydedilince yeniden '
            'koltuk seçmeleri istenecek.',
        actionLabel: 'Sil',
      );
      if (confirmed != true || !mounted) return;
    }
    _viewModel.removeShuttle(index);
  }

  Future<void> _save() async {
    if (_viewModel.isSaving) return;
    final error = _viewModel.apply((
      allowanceAmount: _allowanceController.text,
      allowanceNote: _allowanceNoteController.text,
      notes: _notesController.text,
    ));
    if (error != null) {
      AppToast.error(context, error);
      return;
    }

    if (_viewModel.jobId == null) {
      context.pop(_viewModel.draft);
      return;
    }

    final dropped = _viewModel.droppedSeats;
    if (dropped > 0) {
      final confirmed = await ConfirmDialog.show(
        context,
        title: 'Koltuklar düşecek',
        message:
            '$dropped çalışanın koltuğu düşecek ve yeniden seçmeleri '
            'istenecek. Planı kaydetmek istiyor musunuz?',
        actionLabel: 'Kaydet',
      );
      if (confirmed != true || !mounted) return;
    }

    final result = await _viewModel.save();
    if (result == null || !mounted) return;
    switch (result) {
      case Ok(:final value):
        AppToast.success(context, 'Ulaşım planı kaydedildi.');
        context.pop(value);
      case Failure(:final error):
        AppToast.error(context, BTransportPlanViewModel.messageFor(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => _buildPage(context),
    );
  }

  Widget _buildPage(BuildContext context) {
    final isLoading = _viewModel.isLoading;
    final isSaving = _viewModel.isSaving;
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: const MyAppbar(title: 'Ulaşım Planı'),
      bottomNavigationBar: ButtonNavbar(
        onPressed: isLoading || isSaving ? null : _save,
        title: 'Kaydet',
        isLoading: isSaving,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : FormPageBody(
              child: Padding(
                padding: AppPadding.primaryAll,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_viewModel.loadError != null) ...[
                      _loadErrorStrip(),
                      const SizedBox(height: AppSizes.spaceMedium),
                    ],
                    _sectionLabel('Yöntem'),
                    const SizedBox(height: AppSizes.spaceMedium),
                    _methodField(ShuttleDirection.outbound),
                    const SizedBox(height: AppSizes.spaceMedium),
                    _methodField(ShuttleDirection.returnTrip),
                    if (_viewModel.draft.hasCashAllowance) ...[
                      const SizedBox(height: AppSizes.spaceMedium),
                      MyTextfield(
                        key: const ValueKey('b-transport-allowance'),
                        labelText: 'Yol parası tutarı (₺) *',
                        controller: _allowanceController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                      const SizedBox(height: AppSizes.spaceMedium),
                      MyTextfield(
                        labelText: 'Yol parası notu (ör. gün sonunda elden)',
                        controller: _allowanceNoteController,
                      ),
                      const SizedBox(height: AppSizes.spaceSmall),
                      const BInfoNotice(
                        message:
                            'Yol parası bilgi amaçlıdır; ödeme yolunun '
                            'dışındadır, çalışana elden verirsiniz.',
                      ),
                    ],
                    const SizedBox(height: AppSizes.spaceLarge),
                    _sectionLabel('Ulaşım notu'),
                    const SizedBox(height: AppSizes.spaceMedium),
                    MyTextfield(
                      labelText: 'Atanmış çalışanların göreceği not',
                      controller: _notesController,
                    ),
                    for (final direction in ShuttleDirection.values)
                      if (_viewModel.draft.usesShuttle(direction)) ...[
                        const SizedBox(height: AppSizes.spaceLarge),
                        _sectionLabel('${direction.displayName} servisleri'),
                        const SizedBox(height: AppSizes.spaceMedium),
                        ..._shuttleList(direction),
                      ],
                    const SizedBox(height: AppSizes.navBarClearance),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _sectionLabel(String title) =>
      Text(title, style: context.textTheme.titleMedium);

  /// Plan okunamadı ve form boş açıldı: kaydetmek mevcut planın üstüne yazar.
  Widget _loadErrorStrip() {
    return Container(
      padding: AppPadding.card,
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: AppColors.surfaceTintAlpha),
        borderRadius: AppRadius.innerCircular,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Mevcut plan okunamadı: ${_viewModel.loadError}. Kaydederseniz plan '
              'buradaki hâliyle yazılır.',
              style: context.textTheme.bodySmall?.copyWith(
                color: context.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: AppSizes.spaceSmall),
          TextButton(
            onPressed: _viewModel.loadPlan,
            child: const Text('Tekrar dene'),
          ),
        ],
      ),
    );
  }

  Widget _methodField(ShuttleDirection direction) {
    return BSelectionField(
      key: ValueKey('b-transport-method-${direction.code}'),
      label: '${direction.displayName} yöntemi *',
      value: _viewModel.draft.methodFor(direction).displayName,
      onTap: () => _pickMethod(direction),
    );
  }

  List<Widget> _shuttleList(ShuttleDirection direction) {
    final shuttles = _viewModel.draft.shuttlesFor(direction);

    return [
      if (shuttles.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSizes.spaceSmall),
          child: Text(
            'Henüz servis eklemediniz.',
            style: context.textTheme.bodySmall?.copyWith(
              color: context.textSecondary,
            ),
          ),
        ),
      for (final shuttle in shuttles) _shuttleCard(shuttle),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          key: ValueKey('b-transport-add-shuttle-${direction.code}'),
          onPressed: () => _addShuttle(direction),
          icon: AppIcon(
            AppIcons.plus,
            size: AppSizes.iconSmall,
            color: context.accentColor,
          ),
          label: Text('${direction.displayName} servisi ekle'),
          style: context.accentOutlinedButtonStyle,
        ),
      ),
    ];
  }

  Widget _shuttleCard(ShuttleDraft shuttle) {
    final index = _viewModel.draft.shuttles.indexOf(shuttle);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.spaceSmall),
      child: Material(
        color: context.tileColor,
        borderRadius: AppRadius.innerCircular,
        child: InkWell(
          key: ValueKey('b-transport-shuttle-$index'),
          borderRadius: AppRadius.innerCircular,
          onTap: () => _editShuttle(index),
          child: Padding(
            padding: AppPadding.infoTile,
            child: Row(
              children: [
                AppIcon(
                  AppIcons.bus,
                  size: AppSizes.iconMedium,
                  color: context.accentColor,
                ),
                const SizedBox(width: AppSizes.space),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        shuttle.name.trim().isEmpty
                            ? 'Servis'
                            : shuttle.name.trim(),
                        style: context.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        shuttle.summaryLine,
                        style: context.textTheme.labelMedium?.copyWith(
                          color: context.textSecondary,
                        ),
                      ),
                      if (shuttle.seatsTaken > 0)
                        Text(
                          '${shuttle.seatsTaken} koltuk seçildi',
                          style: context.textTheme.labelMedium?.copyWith(
                            color: context.accentColor,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  key: ValueKey('b-transport-remove-shuttle-$index'),
                  tooltip: 'Servisi sil',
                  onPressed: () => _removeShuttle(index),
                  icon: AppIcon(
                    AppIcons.delete,
                    size: AppSizes.iconMedium,
                    color: context.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
