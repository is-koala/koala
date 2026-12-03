import 'package:material_ui/material_ui.dart';
import 'package:koala/business/features/home/presentation/pages/b_create_page.dart';
import 'package:koala/business/features/home/presentation/providers/b_job_templates_provider.dart';
import 'package:koala/business/features/home/presentation/providers/b_jobs_provider.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_create_viewmodel.dart';
import 'package:koala/business/features/home/services/b_payment_service.dart';
import 'package:koala/business/features/transport/models/transport_plan_draft.dart';
import 'package:koala/employee/features/home/presentation/providers/job_category_provider.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/product/features/transport/services/transport_service.dart';
import 'package:koala/product/models/confirmed_address.dart';
import 'package:koala/product/widgets/view_model_host.dart';
import 'package:provider/provider.dart';

/// İlan formunu kendi modeliyle kurar; `UserProvider` ve `JobCategoryProvider`
/// üstte verilmiş olmalı. Yayınlamayan ya da şablon açmayan testler
/// `BJobsProvider` / `BJobTemplatesProvider` vermeyebilir; o zaman boş birer
/// örnek kullanılır. [initialAddress] harita ekranını, [initialTransport]
/// düzenleyiciyi atlar.
Widget bCreateHost({
  BPaymentService? paymentService,
  TransportService? transportService,
  ConfirmedAddress? initialAddress,
  TransportPlanDraft? initialTransport,
}) {
  return ViewModelHost(
    create: (context) => BCreateViewModel(
      users: context.read<UserProvider>(),
      categories: context.read<JobCategoryProvider>(),
      jobs:
          Provider.of<BJobsProvider?>(context, listen: false) ??
          BJobsProvider(),
      templates:
          Provider.of<BJobTemplatesProvider?>(context, listen: false) ??
          BJobTemplatesProvider(),
      paymentService: paymentService,
      transportService: transportService,
      initialAddress: initialAddress,
      initialTransport: initialTransport,
    ),
    builder: (context, viewModel) => BCreatePage(viewModel: viewModel),
  );
}
