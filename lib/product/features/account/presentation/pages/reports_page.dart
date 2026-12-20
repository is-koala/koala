import 'package:material_ui/material_ui.dart';
import 'package:koala/product/features/account/presentation/viewmodels/reports_viewmodel.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/features/account/presentation/widgets/account_list_clearance.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/report_view.dart';

/// Açılan şikayetler; gövde [ReportView], alt pay [AccountListClearance].
class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key, required this.viewModel});

  final ReportsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: const MyAppbar(title: 'Şikayetlerim'),
      body: ReportView(
        viewModel: viewModel,
        bottomPadding: AccountListClearance.bottomPadding(),
      ),
    );
  }
}
