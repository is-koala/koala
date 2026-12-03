import 'package:material_ui/material_ui.dart';
import 'package:koala/product/models/session_detail.dart';
import 'package:koala/product/services/session_service.dart';
import 'package:koala/product/utils/result.dart';

/// Tek oturumun ayrıntısı; cihazı adlandırma ve oturumu kapatma.
class SessionDetailViewModel extends ChangeNotifier {
  SessionDetailViewModel({
    required SessionDetail initial,
    SessionService? service,
  }) : _detail = initial,
       _service = service ?? SessionService();

  final SessionService _service;

  /// Sunucunun `@Size(max = 60)` sınırı.
  static const int nameMaxLength = 60;

  SessionDetail _detail;
  bool _isWorking = false;
  bool _disposed = false;

  SessionDetail get detail => _detail;

  bool get isWorking => _isWorking;

  /// Ayrıntıyı yeniden çeker; hatada eldeki kalır. `404` oturumun kapandığı
  /// demek.
  Future<Result<void>> reload() async {
    final result = await Result.guard(
      () => _service.fetchDetail(_detail.session.id),
    );
    if (result case Ok(:final value)) _set(() => _detail = value);
    return switch (result) {
      Ok() => const Result.ok(null),
      Failure(:final error) => Result.failure(error),
    };
  }

  /// Başka işlem sürerken ya da cihaz kimliği yokken `null`.
  Future<Result<void>?> rename(String name) async {
    final deviceId = _detail.session.deviceId;
    if (_isWorking || deviceId == null) return null;
    _set(() => _isWorking = true);
    try {
      final result = await Result.guard(
        () => _service.renameDevice(deviceId, name),
      );
      if (result is Ok) await reload();
      return result;
    } finally {
      _set(() => _isWorking = false);
    }
  }

  /// Başarıda ekran kapanacağı için kilit açılmaz. Başka işlem sürerken `null`.
  Future<Result<void>?> revoke() async {
    if (_isWorking) return null;
    _set(() => _isWorking = true);
    final result = await Result.guard(
      () => _service.revoke(_detail.session.id),
    );
    if (result is Failure) _set(() => _isWorking = false);
    return result;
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
