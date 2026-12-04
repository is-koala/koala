import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:koala/product/features/transport/models/boarding.dart';
import 'package:koala/product/features/transport/models/boarding_failure.dart';
import 'package:koala/product/features/transport/presentation/widgets/boarding_result_panel.dart';
import 'package:koala/product/features/transport/services/transport_service.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/services/device_location_source.dart';

/// İşverenin çalışan QR'ı okutması (#217). Kamera açık kalır ki dolu servis
/// tek telefondan taransın; ad servisin biniş listesinden bulunur.
class BShuttleScanViewModel extends ChangeNotifier {
  BShuttleScanViewModel({
    required this.shuttleId,
    this.shuttleName,
    TransportService? transportService,
    DeviceLocationSource? locationSource,
  }) : _service = transportService ?? TransportService(),
       _location = locationSource ?? const GeolocatorLocationSource() {
    unawaited(_loadNames());
  }

  final String shuttleId;
  final String? shuttleName;
  final TransportService _service;
  final DeviceLocationSource _location;
  bool _disposed = false;

  bool _busy = false;
  bool get busy => _busy;

  BoardingResultPanel? _lastResult;
  BoardingResultPanel? get lastResult => _lastResult;

  /// Liste okunamazsa boş; satır adsız yazılır.
  Map<String, String> _names = const {};

  Future<void> _loadNames() async {
    try {
      final rows = await _service.fetchShuttleBoardings(shuttleId);
      if (_disposed) return;
      _names = {for (final row in rows) row.seatAssignmentId: row.displayName};
    } on ApiException {
      // Ad yalnız bilgi; liste yoksa okutma yine çalışır.
    }
  }

  Future<void> onToken(BoardingToken token, DateTime capturedAt) async {
    if (_busy) return;
    _set(() {
      _busy = true;
      _lastResult = null;
    });
    try {
      final result = await record(
        service: _service,
        location: _location,
        token: token,
        capturedAt: capturedAt,
        shuttleId: shuttleId,
        names: _names,
      );
      _set(() => _lastResult = result);
    } finally {
      _set(() => _busy = false);
    }
  }

  static const Duration locationTimeout = Duration(seconds: 3);

  /// Çalışan QR'ını kaydeder. Konum yalnız izin zaten varsa. Koltuk bu serviste
  /// değilse kayıt yine yapılır ama sonuç uyarı olur.
  static Future<BoardingResultPanel> record({
    required TransportService service,
    required DeviceLocationSource location,
    required BoardingToken token,
    required DateTime capturedAt,
    String? shuttleId,
    Map<String, String> names = const {},
  }) async {
    try {
      final position = await _currentPosition(location);
      final event = await service.markSeatBoarding(
        token.subjectId,
        clientEventId: newBoardingClientEventId(),
        token: token.value,
        capturedAt: capturedAt,
        latitude: position?.latitude,
        longitude: position?.longitude,
      );
      final seatId = event.seatAssignmentId ?? token.subjectId;
      final name = names[seatId];
      final eventShuttle = event.shuttleId?.toLowerCase();
      final otherShuttle =
          shuttleId != null &&
          ((names.isNotEmpty && name == null) ||
              (eventShuttle != null &&
                  eventShuttle != shuttleId.toLowerCase()));
      if (otherShuttle) {
        return BoardingResultPanel(
          tone: BoardingResultTone.warning,
          message: name == null
              ? 'Biniş kaydedildi, ama bu çalışan bu servisin listesinde yok.'
              : '$name bindi, ama koltuğu başka bir serviste.',
          detail:
              'Çalışanın doğru servise bindiğinden emin olun; gerekirse '
              'koltuğunu iş detayından değiştirin.',
        );
      }
      return BoardingResultPanel(
        tone: BoardingResultTone.success,
        message: name == null ? 'Biniş kaydedildi.' : '$name bindi.',
        detail: event.replayed
            ? 'Bu kalkış için biniş zaten kayıtlıydı.'
            : _flagLine(event.flags),
      );
    } on ApiException catch (error) {
      return BoardingResultPanel(
        tone: BoardingResultTone.failure,
        message: BoardingFailure.classify(error)
            .message(BoardingActor.employer, serverMessage: error.message),
      );
    }
  }

  static String? _flagLine(Set<BoardingFlag> flags) =>
      flags.isEmpty ? null : flags.map((flag) => flag.displayName).join(' · ');

  static Future<LatLng?> _currentPosition(DeviceLocationSource location) async {
    try {
      return await location
          .freshIfGranted(maxAge: boardingLocationMaxAge)
          .timeout(locationTimeout, onTimeout: () => null);
    } catch (_) {
      return null;
    }
  }

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
