import 'package:material_ui/material_ui.dart';
import 'package:koala/product/constants/app_assets.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/employee/features/auth/presentation/viewmodels/splash_viewmodel.dart';

/// Açılış ekranı; başlatma [SplashViewModel.initialize]'da.
class SplashPage extends StatefulWidget {
  const SplashPage({super.key, required this.viewModel});

  final SplashViewModel viewModel;

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  static const double _logoSize = 120;

  @override
  void initState() {
    super.initState();
    // Açılış görseli okuma beklerken görünsün.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => widget.viewModel.initialize(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: _logoSize,
              child: Image.asset(AppAssets.koalaLogoAlt),
            ),
            const SizedBox(height: AppSizes.spaceLarge),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
