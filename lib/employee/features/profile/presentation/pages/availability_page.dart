import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/profile/presentation/viewmodels/availability_viewmodel.dart';
import 'package:koala/employee/features/profile/presentation/widgets/availability_day_editor.dart';
import 'package:koala/employee/features/profile/presentation/widgets/availability_exception_sheet.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/extensions/date_extensions.dart';
import 'package:koala/product/models/availability_day.dart';
import 'package:koala/product/models/availability_exception.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/confirm_dialog.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/my_button.dart';

class AvailabilityPage extends StatefulWidget {
  const AvailabilityPage({super.key, required this.viewModel});

  final AvailabilityViewModel viewModel;

  @override
  State<AvailabilityPage> createState() => _AvailabilityPageState();
}

class _AvailabilityPageState extends State<AvailabilityPage> {
  static const TimeOfDay _defaultStartTime = TimeOfDay(hour: 9, minute: 0);
  static const TimeOfDay _defaultEndTime = TimeOfDay(hour: 17, minute: 0);

  AvailabilityViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureLoaded());
  }

  Future<void> _ensureLoaded() async {
    final error = await _viewModel.ensureLoaded();
    if (error != null && mounted) AppToast.error(context, error);
  }

  Future<void> _reload() => _viewModel.reload();

  Future<void> _addSlot(AvailabilityDay day) async {
    final userId = _viewModel.editableUserId;
    if (userId == null) return;

    final start = await showTimePicker(
      context: context,
      initialTime: _defaultStartTime,
      helpText: 'Başlangıç saatini seç',
      cancelText: 'Vazgeç',
      confirmText: 'Seç',
    );
    if (start == null || !mounted) return;

    final end = await showTimePicker(
      context: context,
      initialTime: _defaultEndTime,
      helpText: 'Bitiş saatini seç',
      cancelText: 'Vazgeç',
      confirmText: 'Seç',
    );
    if (end == null || !mounted) return;

    final error = _viewModel.addSlot(userId, day, start: start, end: end);
    if (error != null) AppToast.error(context, error);
  }

  void _removeSlot(AvailabilityDay day, int index) =>
      _viewModel.removeSlot(day, index);

  Future<void> _saveWeekly() async {
    final saved = await _viewModel.saveWeekly();
    if (saved == null || !mounted) return;
    _report(
      saved,
      success: 'Haftalık müsaitliğin kaydedildi.',
      failure: 'Müsaitlik kaydedilemedi.',
    );
  }

  Future<void> _editException([AvailabilityException? initial]) async {
    final userId = _viewModel.editableUserId;
    if (userId == null) return;

    final input = await AvailabilityExceptionSheet.show(
      context,
      initial: initial,
    );
    if (input == null || !mounted) return;

    final saved = await _viewModel.saveException(userId, input);
    if (saved == null || !mounted) return;
    _report(
      saved,
      success: 'Tarih istisnası kaydedildi.',
      failure: 'Tarih istisnası kaydedilemedi.',
    );
  }

  Future<void> _deleteException(AvailabilityException exception) async {
    final userId = _viewModel.editableUserId;
    if (userId == null || exception.id == null) return;

    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Tarih istisnasını sil',
      message: '${exception.date.asShortDate} tarihli kayıt silinecek.',
      actionLabel: 'Sil',
    );
    if (confirmed != true || !mounted) return;

    final deleted = await _viewModel.deleteException(userId, exception);
    if (deleted == null || !mounted) return;
    _report(
      deleted,
      success: 'Tarih istisnası silindi.',
      failure: 'Tarih istisnası silinemedi.',
    );
  }

  void _report(bool ok, {required String success, required String failure}) {
    if (ok) {
      AppToast.success(context, success);
    } else {
      AppToast.error(context, _viewModel.errorMessage ?? failure);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MyAppbar(title: 'Müsaitliğim', isLarge: true),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) => _viewModel.isInitialized
            ? _content(_viewModel)
            : _initializationState(),
      ),
    );
  }

  Widget _initializationState() {
    final message = _viewModel.initializationError;
    if (message != null) return _errorState(message);

    return const Center(child: CircularProgressIndicator());
  }

  Widget _errorState(String message) {
    return Center(
      child: Padding(
        padding: AppPadding.primaryAll,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              AppIcons.alert,
              size: AppSizes.iconHuge,
              color: context.dividerColor,
            ),
            const SizedBox(height: AppSizes.spaceMedium),
            Text(
              message,
              textAlign: TextAlign.center,
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.textSecondary,
              ),
            ),
            const SizedBox(height: AppSizes.spaceMedium),
            OutlinedButton(
              onPressed: _reload,
              child: const Text('Tekrar Dene'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(AvailabilityViewModel provider) {
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: AppPadding.primaryAll,
        children: [
          Text(
            'Haftalık Şablon',
            style: context.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSizes.spaceTiny),
          Text(
            'Düzenli olarak çalışabileceğin saatleri ekle.',
            style: context.textTheme.bodySmall?.copyWith(
              color: context.textSecondary,
            ),
          ),
          const SizedBox(height: AppSizes.spaceMedium),
          ...AvailabilityDay.values.map(
            (day) => Padding(
              padding: const EdgeInsets.only(bottom: AppSizes.spaceSmall),
              child: AvailabilityDayEditor(
                day: day,
                slots: provider.slotsForDay(day),
                onAdd: () => _addSlot(day),
                onRemove: (index) => _removeSlot(day, index),
              ),
            ),
          ),
          const SizedBox(height: AppSizes.spaceSmall),
          MyButton(
            onPressed: _saveWeekly,
            title: 'Haftalık Şablonu Kaydet',
            isLoading: provider.isSaving,
          ),
          const SizedBox(height: AppSizes.sectionSpace),
          _exceptionHeader(),
          const SizedBox(height: AppSizes.spaceSmall),
          if (provider.exceptions.isEmpty)
            Text(
              'Henüz tarih istisnası eklemedin.',
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.textTertiary,
              ),
            )
          else
            ...provider.exceptions.map(_exceptionCard),
          const SizedBox(height: AppSizes.sectionSpace),
        ],
      ),
    );
  }

  Widget _exceptionHeader() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tarih İstisnaları',
                style: context.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSizes.spaceTiny),
              Text(
                'Belirli bir gün için haftalık planını geçersiz kıl.',
                style: context.textTheme.bodySmall?.copyWith(
                  color: context.textSecondary,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Tarih istisnası ekle',
          onPressed: () => _editException(),
          icon: AppIcon(AppIcons.plus, color: context.accentColor),
        ),
      ],
    );
  }

  Widget _exceptionCard(AvailabilityException exception) {
    final statusColor = exception.available
        ? AppColors.successStrong
        : AppColors.danger;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.spaceSmall),
      child: Material(
        color: context.tileColor,
        borderRadius: AppRadius.innerCircular,
        child: InkWell(
          borderRadius: AppRadius.innerCircular,
          onTap: () => _editException(exception),
          child: Padding(
            padding: AppPadding.card,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIcon(
                  AppIcons.calendar,
                  size: AppSizes.iconMedium,
                  color: statusColor,
                ),
                const SizedBox(width: AppSizes.space),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exception.date.asShortDate,
                        style: context.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSizes.spaceTiny),
                      Text(
                        exception.available ? 'Çalışabilirim' : 'Çalışamam',
                        style: context.textTheme.bodySmall?.copyWith(
                          color: statusColor,
                        ),
                      ),
                      if (exception.note?.isNotEmpty == true) ...[
                        const SizedBox(height: AppSizes.spaceTiny),
                        Text(
                          exception.note!,
                          style: context.textTheme.bodySmall?.copyWith(
                            color: context.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'İstisnayı sil',
                  onPressed: () => _deleteException(exception),
                  icon: const AppIcon(
                    AppIcons.delete,
                    size: AppSizes.iconSmall,
                    color: AppColors.danger,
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
