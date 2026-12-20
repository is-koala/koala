import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/home/models/job.dart';
import 'package:koala/employee/features/jobs/services/saved_jobs_service.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// Kaydedilen ilanlar; kaydet iyimser, reddedilirse geri alınır.
/// Yükleniyor/hata durumu ekranındır.
class SavedJobsRepository extends ChangeNotifier {
  SavedJobsRepository({SavedJobsService? service})
    : _service = service ?? SavedJobsService();

  final SavedJobsService _service;

  final List<Job> _savedJobs = [];
  bool _hasLoaded = false;

  /// Süren istek; ikinci çağıran yeni istek atmaz, bunu bekler.
  Future<Result<List<Job>>>? _loading;

  /// Çıkıştan sonra dönen istekler yeni oturuma yazmasın.
  int _generation = 0;

  List<Job> get savedJobs => List.unmodifiable(_savedJobs);

  /// Liste sunucudan en az bir kez alındı.
  bool get hasLoaded => _hasLoaded;

  bool isSaved(String jobId) {
    return _savedJobs.any((job) => job.id == jobId);
  }

  /// Elde liste varsa onu verir; [force] ya da hiç alınmadıysa çeker.
  Future<Result<List<Job>>> load({bool force = false}) {
    if (_hasLoaded && !force) return Future.value(Result.ok(savedJobs));
    final pending = _loading;
    if (pending != null) return pending;

    late final Future<Result<List<Job>>> loading;
    loading = _fetch().whenComplete(() {
      if (identical(_loading, loading)) _loading = null;
    });
    return _loading = loading;
  }

  Future<Result<List<Job>>> _fetch() async {
    final generation = _generation;
    final result = await Result.guard(_service.fetchSavedJobs);
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    if (result case Ok(value: final jobs)) {
      _savedJobs
        ..clear()
        ..addAll(jobs);
      _hasLoaded = true;
      notifyListeners();
    }
    return result;
  }

  /// Liste hemen değişir; sunucu reddederse eski hâline döner.
  Future<Result<void>> toggleSave(Job job) async {
    final generation = _generation;
    final wasSaved = isSaved(job.id);

    if (wasSaved) {
      _savedJobs.removeWhere((saved) => saved.id == job.id);
    } else {
      _savedJobs.insert(0, job);
    }
    notifyListeners();

    final result = await Result.guard(
      () => wasSaved ? _service.remove(job.id) : _service.save(job.id),
    );
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    if (result is Failure) {
      if (wasSaved) {
        _savedJobs.insert(0, job);
      } else {
        _savedJobs.removeWhere((saved) => saved.id == job.id);
      }
      notifyListeners();
    }
    return result;
  }

  /// Listede yoksa yapacak iş yok; başarı sayılır.
  Future<Result<void>> removeJob(String jobId) async {
    final index = _savedJobs.indexWhere((job) => job.id == jobId);
    if (index == -1) return const Result.ok(null);

    return toggleSave(_savedJobs[index]);
  }

  void clear() {
    _generation++;
    _savedJobs.clear();
    _hasLoaded = false;
    _loading = null;
    notifyListeners();
  }
}
