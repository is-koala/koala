import 'package:material_ui/material_ui.dart';
import 'package:koala/business/features/home/models/job_template.dart';
import 'package:koala/business/features/home/services/job_template_service.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// İlan şablonları; sayfasız, bir kez çekilir. Silme iyimser: reddedilirse
/// satır geri konur. Yükleniyor/hata durumu ekranındır.
class BJobTemplatesRepository extends ChangeNotifier {
  BJobTemplatesRepository({JobTemplateService? service})
    : _service = service ?? JobTemplateService();

  final JobTemplateService _service;

  final List<JobTemplate> _templates = [];
  bool _hasLoaded = false;
  Future<Result<List<JobTemplate>>>? _loading;

  /// Çıkıştan sonra dönen istekler yeni listeye yazmasın.
  int _generation = 0;

  List<JobTemplate> get templates => List.unmodifiable(_templates);

  bool get hasLoaded => _hasLoaded;

  /// Elde liste varsa onu verir; [force] ya da hiç alınmadıysa çeker.
  Future<Result<List<JobTemplate>>> load({bool force = false}) {
    if (_hasLoaded && !force) return Future.value(Result.ok(templates));
    final pending = _loading;
    if (pending != null) return pending;

    late final Future<Result<List<JobTemplate>>> loading;
    loading = _fetch().whenComplete(() {
      if (identical(_loading, loading)) _loading = null;
    });
    return _loading = loading;
  }

  Future<Result<List<JobTemplate>>> _fetch() async {
    final generation = _generation;
    final result = await Result.guard(_service.fetchTemplates);
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    switch (result) {
      case Ok(value: final fetched):
        _templates
          ..clear()
          ..addAll(fetched);
        _hasLoaded = true;
        notifyListeners();
        return Result.ok(templates);
      case Failure(:final error):
        return _failure(error);
    }
  }

  /// Başarıda şablon başa girer (sunucu da en yeniyi başta döndürüyor).
  Future<Result<JobTemplate>> createFromJob({
    required String jobId,
    required String templateName,
  }) async {
    final generation = _generation;
    final result = await Result.guard(
      () => _service.createFromJob(jobId: jobId, templateName: templateName),
    );
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    switch (result) {
      case Ok(value: final created):
        _templates.insert(0, created);
        notifyListeners();
        return result;
      case Failure(:final error):
        return _failure(error);
    }
  }

  Future<Result<void>> delete(String templateId) async {
    final index = _templates.indexWhere(
      (template) => template.id == templateId,
    );
    if (index < 0) return const Result.ok(null);

    final removed = _templates.removeAt(index);
    final generation = _generation;
    notifyListeners();

    final result = await Result.guard(
      () => _service.deleteTemplate(templateId),
    );
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    if (result case Failure(:final error)) {
      _templates.insert(index, removed);
      notifyListeners();
      return _failure(error);
    }
    return const Result.ok(null);
  }

  /// Ekrana gidecek Türkçe metinle hata; asıl hata [ApiException.cause]'da.
  static Result<T> _failure<T>(ApiException error) => Result.failure(
    ApiException(
      message: _messageFor(error),
      type: error.type,
      statusCode: error.statusCode,
      errorCode: error.errorCode,
      cause: error,
    ),
  );

  /// Kod `errorCode`'dan: iki durum da `404` ve düz "bulunamadı" ne olduğunu
  /// anlatmıyor.
  static String _messageFor(ApiException error) {
    switch (error.errorCode) {
      case 'JOB_TEMPLATE_JOB_NOT_FOUND':
        return 'Bu ilandan şablon çıkaramazsınız. Yalnızca kendi '
            'ilanlarınızdan şablon oluşturulabilir.';
      case 'JOB_TEMPLATE_NOT_FOUND':
        return 'Şablon bulunamadı. Listeyi yenileyip tekrar deneyin.';
    }
    return error.message;
  }

  void clear() {
    _generation++;
    _templates.clear();
    _hasLoaded = false;
    _loading = null;
    notifyListeners();
  }
}
