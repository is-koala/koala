import 'package:material_ui/material_ui.dart';
import 'package:koala/business/features/home/presentation/providers/b_company_provider.dart';
import 'package:koala/business/features/home/services/b_company_service.dart';
import 'package:koala/employee/features/auth/presentation/pages/company_informations_page.dart';
import 'package:koala/employee/features/auth/presentation/viewmodels/company_informations_viewmodel.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/product/models/confirmed_address.dart';
import 'package:koala/product/widgets/view_model_host.dart';
import 'package:provider/provider.dart';

/// Şirket formunu kendi modeliyle kurar; `UserProvider` ve `BCompanyProvider`
/// üstte verilmiş olmalı. [initialAddress] harita ekranını atlamak için.
Widget companyInformationsHost({
  required BCompanyService service,
  ConfirmedAddress? initialAddress,
  VoidCallback? onSaved,
}) {
  return ViewModelHost(
    create: (context) => CompanyInformationsViewModel(
      users: context.read<UserProvider>(),
      companies: context.read<BCompanyProvider>(),
      service: service,
      initialAddress: initialAddress,
    ),
    builder: (context, viewModel) =>
        CompanyInformationsPage(viewModel: viewModel, onSaved: onSaved),
  );
}
