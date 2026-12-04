import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:koala/employee/features/home/models/job.dart';
import 'package:koala/employee/features/jobs/models/job_alert.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/job_alert_form_viewmodel.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/models/reference_location.dart';
import 'package:koala/product/widgets/form_page_body.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/my_button.dart';
import 'package:koala/product/widgets/my_textfield.dart';

class JobAlertFormPage extends StatefulWidget {
  const JobAlertFormPage({super.key, required this.viewModel});

  final JobAlertFormViewModel viewModel;

  @override
  State<JobAlertFormPage> createState() => _JobAlertFormPageState();
}

class _JobAlertFormPageState extends State<JobAlertFormPage> {
  JobAlertFormViewModel get _viewModel => widget.viewModel;

  late final TextEditingController nameController = TextEditingController(
    text: _viewModel.alert?.name,
  );
  late final TextEditingController salaryController = TextEditingController(
    text: JobAlertFormViewModel.formatSalary(_viewModel.alert?.minimumSalary),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _viewModel.load();
    });
  }

  @override
  void dispose() {
    nameController.dispose();
    salaryController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final saved = await _viewModel.submit(
      name: nameController.text,
      salaryText: salaryController.text,
    );
    if (saved && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MyAppbar(
        title: _viewModel.alert == null ? 'Yeni İş Alarmı' : 'Alarmı Düzenle',
      ),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) => _form(),
      ),
    );
  }

  Widget _form() {
    final vm = _viewModel;
    return SafeArea(
      child: FormPageBody(
        padding: AppPadding.primaryAll,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MyTextfield(
              labelText: 'Alarm adı',
              controller: nameController,
              inputFormatters: [
                LengthLimitingTextInputFormatter(JobAlertDraft.maxNameLength),
              ],
            ),
            const SizedBox(height: AppSizes.spaceMedium),
            _dropdown<JobCategory>(
              label: 'Kategori',
              value: vm.selectedCategory,
              items: vm.categories,
              labelOf: (category) => category.name,
              onChanged: vm.selectCategory,
              onClear: () => vm.selectCategory(null),
            ),
            const SizedBox(height: AppSizes.spaceMedium),
            _dropdown<ReferenceLocation>(
              label: 'İl',
              value: vm.selectedCity,
              items: vm.cities,
              labelOf: (city) => city.name,
              onChanged: vm.isLoadingLocations ? null : vm.selectCity,
              onClear: () => vm.selectCity(null),
            ),
            const SizedBox(height: AppSizes.spaceMedium),
            _dropdown<ReferenceLocation>(
              label: 'İlçe',
              value: vm.selectedDistrict,
              items: vm.districts,
              labelOf: (district) => district.name,
              onChanged: vm.selectedCity == null || vm.isLoadingDistricts
                  ? null
                  : vm.selectDistrict,
              onClear: () => vm.selectDistrict(null),
            ),
            const SizedBox(height: AppSizes.spaceMedium),
            MyTextfield(
              labelText: 'Asgari ücret',
              controller: salaryController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]')),
              ],
            ),
            const SizedBox(height: AppSizes.spaceMedium),
            _dropdown<JobType>(
              label: 'İlan türü',
              value: vm.selectedType,
              items: JobType.values,
              labelOf: (type) => type.displayName,
              onChanged: vm.selectType,
              onClear: () => vm.selectType(null),
            ),
            const SizedBox(height: AppSizes.spaceMedium),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Alarm etkin', style: context.textTheme.titleSmall),
                      Text(
                        'Pasif alarm listede kalır ancak yeni ilanları '
                        'izlemez.',
                        style: context.textTheme.bodySmall?.copyWith(
                          color: context.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(value: vm.isActive, onChanged: vm.setActive),
              ],
            ),
            if (vm.errorMessage case final error?) ...[
              const SizedBox(height: AppSizes.spaceMedium),
              Text(
                error,
                textAlign: TextAlign.center,
                style: context.textTheme.bodyMedium?.copyWith(
                  color: context.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: AppSizes.spaceLarge),
            MyButton(
              onPressed: _submit,
              title: vm.alert == null ? 'Alarmı Oluştur' : 'Kaydet',
              isLoading: vm.isSaving,
            ),
          ],
        ),
      ),
    );
  }

  Widget _dropdown<T>({
    required String label,
    required T? value,
    required List<T> items,
    required String Function(T) labelOf,
    required ValueChanged<T?>? onChanged,
    required VoidCallback onClear,
  }) {
    return DropdownButtonFormField<T>(
      key: ValueKey('$label-${value?.hashCode ?? 'empty'}'),
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: value == null || onChanged == null
            ? null
            : IconButton(
                tooltip: '$label seçimini temizle',
                onPressed: onClear,
                icon: const AppIcon(AppIcons.cancelCircle),
              ),
      ),
      isExpanded: true,
      items: items
          .map(
            (item) => DropdownMenuItem<T>(
              value: item,
              child: Text(labelOf(item), overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: onChanged,
    );
  }
}
