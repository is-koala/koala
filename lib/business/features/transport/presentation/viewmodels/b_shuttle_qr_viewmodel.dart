import 'package:material_ui/material_ui.dart';
import 'package:koala/product/features/transport/presentation/viewmodels/boarding_qr_viewmodel.dart';
import 'package:koala/product/features/transport/services/transport_service.dart';
import 'package:koala/product/utils/result.dart';

/// Servisin biniş QR'ı: dönen ya da basılı mod ve anahtar yenileme. QR'ın
/// kendisi ve zamanlaması [qr]'da.
class BShuttleQrViewModel extends ChangeNotifier {
  BShuttleQrViewModel({
    required this.shuttleId,
    this.shuttleName,
    TransportService? transportService,
  }) : _service = transportService ?? TransportService() {
    qr = BoardingQrViewModel(load: _loader(isStatic: false));
    qr.addListener(notifyListeners);
  }

  final String shuttleId;
  final String? shuttleName;
  final TransportService _service;

  late final BoardingQrViewModel qr;

  bool _isStatic = false;
  bool _rotating = false;
  bool _disposed = false;

  bool get isStatic => _isStatic;

  bool get rotating => _rotating;

  String get title {
    final name = shuttleName?.trim();
    return name == null || name.isEmpty ? 'Servis QR\'ı' : name;
  }

  BoardingQrLoader _loader({required bool isStatic}) =>
      () => _service.fetchShuttleQr(shuttleId, isStatic: isStatic);

  Future<void> selectMode({required bool isStatic}) async {
    if (_isStatic == isStatic) return;
    _isStatic = isStatic;
    notifyListeners();
    await qr.switchTo(_loader(isStatic: isStatic));
  }

  /// Anahtarı yeniler; basılı QR seçiliyse yeni anahtarla ayrıca istenir.
  Future<Result<void>> rotate() async {
    _set(() => _rotating = true);
    final result = await Result.guard(
      () => _service.rotateShuttleQr(shuttleId),
    );
    if (result case Ok(:final value) when !_disposed) {
      if (_isStatic) {
        await qr.refresh();
      } else {
        qr.replace(value);
      }
    }
    _set(() => _rotating = false);
    return switch (result) {
      Ok() => const Result.ok(null),
      Failure(:final error) => Result.failure(error),
    };
  }

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    qr.removeListener(notifyListeners);
    qr.dispose();
    super.dispose();
  }
}
