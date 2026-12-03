import 'package:material_ui/material_ui.dart';
import 'package:koala/product/viewmodels/map_first_address_viewmodel.dart';
import 'package:koala/product/widgets/view_model_host.dart';
import 'package:koala/business/features/home/presentation/providers/b_company_provider.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/models/confirmed_address.dart';
import 'package:koala/product/services/address_search_service.dart';
import 'package:koala/product/services/device_location_source.dart';
import 'package:koala/product/services/reference_location_service.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/empty_state.dart';
import 'package:koala/product/widgets/map_first_address_page.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:provider/provider.dart';

/// Şirket adresi: harita ekranının `PATCH /companies/{id}`'e bağlı hâli (#184).
/// *Adresim* ile aynı kalıp: red gelirse ekran açık kalır, başarıda
/// `BCompanyProvider` tazelenir. Yalnız `ADMIN`.
class BCompanyAddressPage extends StatelessWidget {
  const BCompanyAddressPage({
    super.key,
    this.addressSearchGateway,
    this.referenceService,
    this.locationSource,
  });

  final AddressSearchGateway? addressSearchGateway;
  final ReferenceLocationService? referenceService;
  final DeviceLocationSource? locationSource;

  static const String title = 'Şirket Adresi';

  @override
  Widget build(BuildContext context) {
    final company = context.read<BCompanyProvider>().company;

    if (company == null) {
      return Scaffold(
        backgroundColor: context.backgroundColor,
        appBar: MyAppbar(title: title),
        body: const EmptyState(
          icon: AppIcons.building,
          title: 'Kayıtlı firmanız yok',
          description: 'Şirket adresi için önce firma kaydı gerekiyor.',
        ),
      );
    }

    return ViewModelHost(
      create: (context) => MapFirstAddressViewModel(
        initialAddress: ConfirmedAddress.fromCanonical(company.address),
        searchGateway: addressSearchGateway,
        referenceService: referenceService,
        locationSource: locationSource,
        onSave: (address) => _save(context, address),
      ),
      builder: (context, viewModel) =>
          MapFirstAddressPage(title: title, viewModel: viewModel),
    );
  }

  Future<void> _save(BuildContext context, ConfirmedAddress address) async {
    await context.read<BCompanyProvider>().updateAddress(address);
    if (!context.mounted) return;
    AppToast.success(context, 'Şirket adresiniz kaydedildi');
  }
}
