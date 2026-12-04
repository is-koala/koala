import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/features/transport/models/boarding.dart';
import 'package:koala/product/features/transport/presentation/widgets/boarding_result_panel.dart';
import 'package:koala/product/features/transport/presentation/widgets/boarding_scanner.dart';
import 'package:koala/product/features/transport/services/transport_service.dart';
import 'package:koala/product/services/device_location_source.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/features/transport/models/boarding_failure.dart';
import 'package:koala/business/features/transport/presentation/viewmodels/b_shuttle_scan_viewmodel.dart';

/// İşveren çalışanın QR'ını okutur (#217). Kamera açık kalır ki dolu servis tek
/// telefondan taransın; ad servisin biniş listesinden bulunur.
class BShuttleScanPage extends StatefulWidget {
  const BShuttleScanPage({
    super.key,
    required this.viewModel,
    this.cameraBuilder,
    this.permissionProbe,
    this.appScheme,
  });

  final BShuttleScanViewModel viewModel;
  final BoardingCameraBuilder? cameraBuilder;
  final CameraPermissionProbe? permissionProbe;
  final String? appScheme;

  static const String instruction =
      'Çalışanın uygulamasındaki biniş QR\'ını çerçevenin içine getirin.';

  static const String unavailableHint =
      'Bunun yerine biniş listesinden çalışanları elle işaretleyebilir ya da '
      'servis QR\'ını çalışanlara okutabilirsiniz.';

  /// `/boarding-link` işveren oturumunda buradan gönderilir.
  static Future<BoardingResultPanel> submitFromLink(
    BuildContext context,
    BoardingToken token,
    DateTime capturedAt,
  ) => BShuttleScanViewModel.record(
    service: TransportService(),
    location: const GeolocatorLocationSource(),
    token: token,
    capturedAt: capturedAt,
  );

  @override
  State<BShuttleScanPage> createState() => _BShuttleScanPageState();
}

class _BShuttleScanPageState extends State<BShuttleScanPage> {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) => _scaffold(),
    );
  }

  Widget _scaffold() {
    final viewModel = widget.viewModel;

    return Scaffold(
      appBar: const MyAppbar(title: 'Çalışan QR\'ı okut'),
      body: SafeArea(
        child: Padding(
          padding: AppPadding.primaryAll,
          child: BoardingScannerView(
            actor: BoardingActor.employer,
            acceptedKind: BoardingTokenKind.worker,
            instruction: BShuttleScanPage.instruction,
            unavailableHint: BShuttleScanPage.unavailableHint,
            busy: viewModel.busy,
            status: viewModel.lastResult,
            onToken: viewModel.onToken,
            cameraBuilder: widget.cameraBuilder,
            permissionProbe: widget.permissionProbe,
            appScheme: widget.appScheme,
          ),
        ),
      ),
    );
  }
}
