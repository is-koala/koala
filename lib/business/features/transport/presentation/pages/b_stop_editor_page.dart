import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/business/core/date_time_picking.dart';
import 'package:koala/business/features/home/presentation/widgets/b_info_notice.dart';
import 'package:koala/business/features/home/presentation/widgets/b_selection_field.dart';
import 'package:koala/business/features/transport/models/transport_plan_draft.dart';
import 'package:koala/business/features/transport/presentation/viewmodels/b_stop_editor_viewmodel.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/extensions/date_extensions.dart';
import 'package:koala/product/models/confirmed_address.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/button_navbar.dart';
import 'package:koala/product/widgets/confirmed_address_field.dart';
import 'package:koala/product/widgets/form_page_body.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/my_textfield.dart';

class BStopEditorArgs {
  const BStopEditorArgs({required this.stop, this.jobStart});

  /// Kopya üzerinde çalışıyor, kaydedince onu döndürüyor.
  final StopDraft stop;

  /// Saat seçicinin varsayılanı.
  final DateTime? jobStart;
}

/// Tek durağın düzenleyicisi (#197). Var olan durakta adres yeniden seçilmezse
/// gönderilmez, sunucu eskisini korur.
class BStopEditorPage extends StatefulWidget {
  const BStopEditorPage({super.key, required this.viewModel});

  final BStopEditorViewModel viewModel;

  @override
  State<BStopEditorPage> createState() => _BStopEditorPageState();
}

class _BStopEditorPageState extends State<BStopEditorPage> {
  late final _labelController = TextEditingController(
    text: widget.viewModel.stop.label,
  );

  BStopEditorViewModel get _viewModel => widget.viewModel;

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await DateTimePicking.pick(
      context,
      initial: _viewModel.initialTime,
    );
    if (picked == null || !mounted) return;
    _viewModel.setTime(picked);
  }

  Future<void> _pickAddress() async {
    final picked = await context.push<ConfirmedAddress>(
      '/pick-address',
      extra: _viewModel.stop.addressForMap,
    );
    if (picked == null || !mounted) return;
    _viewModel.setAddress(picked);
  }

  void _save() {
    final error = _viewModel.save(_labelController.text);
    if (error != null) {
      AppToast.error(context, error);
      return;
    }
    context.pop(_viewModel.stop);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => _scaffold(),
    );
  }

  Widget _scaffold() {
    final stop = _viewModel.stop;
    final seats = stop.seatsTaken;

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: MyAppbar(title: stop.isNew ? 'Durak Ekle' : 'Durağı Düzenle'),
      bottomNavigationBar: ButtonNavbar(
        onPressed: _save,
        title: 'Durağı Kaydet',
      ),
      body: FormPageBody(
        child: Padding(
          padding: AppPadding.primaryAll,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (seats > 0) ...[
                BInfoNotice(
                  message:
                      'Bu durağı $seats çalışan seçti. Adresi ya da saati '
                      'değiştirirseniz bilgilendirilirler.',
                ),
                const SizedBox(height: AppSizes.spaceMedium),
              ],
              MyTextfield(
                labelText: 'Durak adı (ör. Kadıköy İskele)',
                controller: _labelController,
              ),
              const SizedBox(height: AppSizes.spaceMedium),
              BSelectionField(
                key: const ValueKey('b-stop-time'),
                label: 'Kalkış saati *',
                value: stop.scheduledAt?.asShortDateTime,
                placeholder: 'Tarih ve saat seçin',
                onTap: _pickTime,
              ),
              const SizedBox(height: AppSizes.spaceMedium),
              // Pinsiz eski kayıt yalnız metniyle kalır.
              ConfirmedAddressField(
                key: const ValueKey('b-stop-address'),
                value: stop.addressForMap,
                label: 'Durak adresi *',
                placeholder: stop.addressSummary ?? 'Haritadan seçin',
                onTap: _pickAddress,
              ),
              const SizedBox(height: AppSizes.navBarClearance),
            ],
          ),
        ),
      ),
    );
  }
}
