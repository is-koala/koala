import 'package:material_ui/material_ui.dart';
import 'package:koala/product/features/account/presentation/viewmodels/account_deletion_viewmodel.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/widgets/account_deletion_view.dart';
import 'package:koala/product/widgets/my_appbar.dart';

/// Hesap silme talebi; iki taraf aynı ekranı kullanıyor.
class AccountDeletionPage extends StatelessWidget {
  const AccountDeletionPage({super.key, required this.viewModel});

  final AccountDeletionViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: const MyAppbar(title: 'Hesabı Sil'),
      body: AccountDeletionView(viewModel: viewModel),
    );
  }
}
