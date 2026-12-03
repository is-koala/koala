import 'package:material_ui/material_ui.dart';
import 'package:koala/product/models/session_detail.dart';
import 'package:koala/product/models/user_session.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/services/session_service.dart';
import 'package:koala/product/utils/result.dart';

/// Giriş yapılmış cihazlar.
class SessionsViewModel extends ChangeNotifier {
  SessionsViewModel({SessionService? service})
    : _service = service ?? SessionService();

  final SessionService _service;

  List<UserSession> _sessions = const [];
  bool _isLoading = true;
  bool _isWorking = false;
  String? _errorMessage;
  bool _detailAvailable = true;
  String? _openingId;
  bool _disposed = false;

  List<UserSession> get sessions => _sessions;

  Iterable<UserSession> get others =>
      _sessions.where((session) => !session.isCurrent);

  bool get isLoading => _isLoading;

  bool get isWorking => _isWorking;

  String? get errorMessage => _errorMessage;

  /// Sunucu oturum ayrıntısını veriyor mu. Eski sunucu `404` döndürüyor; ilk
  /// `404`'ten sonra satırlar dokunulmaz olur, yoksa her dokunuş bozuk düğme
  /// gibi görünürdü.
  bool get detailAvailable => _detailAvailable;

  /// Ayrıntısı açılan satır; aynı satıra ikinci dokunuş beklemiyor.
  String? get openingId => _openingId;

  bool get canOpenDetail => _detailAvailable && _openingId == null;

  Future<void> load({bool silent = false}) async {
    if (!silent) _set(() => _isLoading = true);

    try {
      final sessions = await _service.fetchSessions();
      _set(() {
        _sessions = sessions;
        _errorMessage = null;
      });
    } on ApiException catch (error) {
      _set(() => _errorMessage = error.message);
    } finally {
      _set(() => _isLoading = false);
    }
  }

  Future<Result<void>?> revoke(UserSession session) =>
      _run(() => _service.revoke(session.id));

  Future<Result<void>?> revokeOthers() => _run(_service.revokeOthers);

  /// Kapatma çağrılarının ortak gövdesi. Liste yeniden çekiliyor: kapatılan
  /// oturum başkasını da düşürmüş olabilir. Başka kapatma sürerken `null`.
  Future<Result<void>?> _run(Future<void> Function() call) async {
    if (_isWorking) return null;
    _set(() => _isWorking = true);
    try {
      final result = await Result.guard(call);
      if (result is Ok) await load(silent: true);
      return result;
    } finally {
      _set(() => _isWorking = false);
    }
  }

  /// Ayrıntıyı çeker ve [show] ile açar; [show] `true` dönerse oturum
  /// kapatılmıştır, liste tazelenir. Eski sunucunun `404`'ü sessizce
  /// yutuluyor; liste yenilenip oturum hâlâ duruyorsa uç yok sayılıyor.
  /// Gösterilecek hata ya da `null`.
  Future<String?> openDetail(
    UserSession session,
    Future<bool?> Function(SessionDetail detail) show,
  ) async {
    if (!canOpenDetail) return null;
    _set(() => _openingId = session.id);

    try {
      final detail = await _service.fetchDetail(session.id);
      if (_disposed) return null;
      final revoked = await show(detail);
      if (revoked == true) await load(silent: true);
      return null;
    } on ApiException catch (error) {
      if (error.type != ApiErrorType.notFound) return error.message;
      await load(silent: true);
      final stillListed = _sessions.any((row) => row.id == session.id);
      if (stillListed) _set(() => _detailAvailable = false);
      return null;
    } finally {
      _set(() => _openingId = null);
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
