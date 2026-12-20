import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/core/widgets/job_detail_bottom_sheet.dart';
import 'package:koala/employee/features/home/presentation/viewmodels/shared_job_viewmodel.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/router/router_manager.dart';
import 'package:koala/product/widgets/empty_state.dart';

/// Paylaşılan ilan bağlantısının ilk ekranı: ilanı yükler, keşfete geçip detay
/// sheet'ini açar. İlan yoksa ya da kapandıysa söyler.
class SharedJobPage extends StatefulWidget {
  const SharedJobPage({super.key, required this.viewModel});

  final SharedJobViewModel viewModel;

  @override
  State<SharedJobPage> createState() => _SharedJobPageState();
}

class _SharedJobPageState extends State<SharedJobPage> {
  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    final job = await widget.viewModel.load();
    if (job == null || !mounted) return;

    // Sheet keşfetin üstünde açılır ki kapanınca kullanıcı uygulamada kalsın;
    // bu sayfa `go` ile kalktığı için kök navigator'ın bağlamı.
    final rootNavigator = RouterManager.router.routerDelegate.navigatorKey;
    context.go('/explore');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final rootContext = rootNavigator.currentContext;
      if (rootContext != null && rootContext.mounted) {
        JobDetailBottomSheet.show(rootContext, job);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final error = widget.viewModel.errorMessage;
        return Scaffold(
          backgroundColor: context.backgroundColor,
          body: error == null
              ? Center(
                  child: CircularProgressIndicator(color: context.accentColor),
                )
              : EmptyState(
                  icon: AppIcons.work,
                  title: 'İlan açılamadı',
                  description: error,
                  action: TextButton(
                    onPressed: () => context.go('/explore'),
                    child: const Text('Keşfete Dön'),
                  ),
                ),
        );
      },
    );
  }
}
