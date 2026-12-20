import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/jobs/models/job_alert.dart';
import 'package:koala/employee/features/jobs/services/job_alert_service.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// İş alarmları; liste ve form aynı kaydı okur. Yükleniyor/hata durumu
/// ekranındır, her çağrı [Result] döndürür.
class JobAlertsRepository extends ChangeNotifier {
  JobAlertsRepository({JobAlertService? service})
    : _service = service ?? JobAlertService();

  final JobAlertService _service;
  static const int maximumAlertCount = 10;

  /// Mesaj anahtarından türüyor: `{job.alert.too.many}` → `JOB_ALERT_TOO_MANY`.
  static const String _quotaExceededCode = 'JOB_ALERT_TOO_MANY';
  static const String _alertNotFoundCode = 'JOB_ALERT_NOT_FOUND';
  static const String _categoryNotFoundCode = 'JOB_ALERT_CATEGORY_NOT_FOUND';

  static const _quotaMessage =
      'En fazla $maximumAlertCount iş alarmı oluşturabilirsiniz.';

  final List<JobAlert> _alerts = [];
  bool _hasLoaded = false;
  int _generation = 0;
  Future<Result<List<JobAlert>>>? _loading;

  List<JobAlert> get alerts => List.unmodifiable(_alerts);
  bool get hasLoaded => _hasLoaded;
  bool get canCreate => _alerts.length < maximumAlertCount;

  /// Elde liste varsa onu verir; [force] ya da hiç alınmadıysa çeker.
  Future<Result<List<JobAlert>>> load({bool force = false}) {
    if (_hasLoaded && !force) return Future.value(Result.ok(alerts));
    final pending = _loading;
    if (pending != null) return pending;

    late final Future<Result<List<JobAlert>>> loading;
    loading = _fetch().whenComplete(() {
      if (identical(_loading, loading)) _loading = null;
    });
    return _loading = loading;
  }

  Future<Result<List<JobAlert>>> _fetch() async {
    final generation = _generation;
    final result = await Result.guard(_service.fetchAlerts);
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    if (result case Ok(value: final alerts)) {
      _alerts
        ..clear()
        ..addAll(alerts);
      _hasLoaded = true;
      notifyListeners();
    }
    return result;
  }

  Future<Result<JobAlert>> create(JobAlertDraft draft) async {
    if (!canCreate) return _failure(_quotaMessage);

    return _save(
      draft: draft,
      request: () => _service.createAlert(draft),
      apply: (alert) => _alerts.insert(0, alert),
    );
  }

  Future<Result<JobAlert>> update(String alertId, JobAlertDraft draft) {
    return _save(
      draft: draft,
      request: () => _service.updateAlert(alertId, draft),
      apply: (updated) {
        final index = _alerts.indexWhere((alert) => alert.id == alertId);
        if (index >= 0) _alerts[index] = updated;
      },
    );
  }

  Future<Result<JobAlert>> _save({
    required JobAlertDraft draft,
    required Future<JobAlert> Function() request,
    required ValueChanged<JobAlert> apply,
  }) async {
    try {
      draft.validate();
    } on JobAlertValidationException catch (error) {
      return _failure(error.message);
    }

    final generation = _generation;
    final result = await Result.guard(request);
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    switch (result) {
      case Ok(value: final saved):
        apply(saved);
        notifyListeners();
        return result;
      case Failure(:final error):
        return _failure(_messageFor(error), cause: error);
    }
  }

  /// Liste hemen değişir; sunucu reddederse eski hâline döner.
  Future<Result<void>> delete(String alertId) async {
    final index = _alerts.indexWhere((alert) => alert.id == alertId);
    if (index < 0) return const Result.ok(null);

    final removed = _alerts.removeAt(index);
    final generation = _generation;
    notifyListeners();
    final result = await Result.guard(() => _service.deleteAlert(alertId));
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    if (result case Failure(:final error)) {
      _alerts.insert(index, removed);
      notifyListeners();
      return _failure(_messageFor(error), cause: error);
    }
    return result;
  }

  /// Ekrana gidecek Türkçe metinle hata; asıl hata [ApiException.cause]'da.
  static Result<T> _failure<T>(String message, {ApiException? cause}) {
    return Result.failure(
      ApiException(
        message: message,
        type: cause?.type ?? ApiErrorType.validation,
        statusCode: cause?.statusCode,
        errorCode: cause?.errorCode,
        fieldErrors: cause?.fieldErrors ?? const [],
        cause: cause,
      ),
    );
  }

  /// Hata metnini seçer. Yönlendirme `errorCode` ile: kota aşımı da ölçüt
  /// eksikliği de aynı `400 VALIDATION_FAILED`; tipe bakan dal ikisini
  /// ayıramaz.
  static String _messageFor(ApiException error) {
    switch (error.errorCode) {
      case _quotaExceededCode:
        return _quotaMessage;
      case _alertNotFoundCode:
        return 'İş alarmı bulunamadı. Listeyi yenileyip tekrar deneyin.';
      case _categoryNotFoundCode:
        return 'Seçtiğiniz kategori artık yok. Ölçütleri güncelleyip tekrar deneyin.';
    }

    // Alan hatalarının hepsi `VALIDATION_FAILED`; ayıran `details`, sunucu
    // Türkçe metni orada gönderiyor.
    if (error.fieldErrors.isNotEmpty) return error.fieldErrors.first.message;

    // Tanınmayan hata: sunucunun Türkçe metni uydurmaktan iyi.
    return error.message;
  }

  void clear() {
    _generation++;
    _alerts.clear();
    _hasLoaded = false;
    _loading = null;
    notifyListeners();
  }
}
