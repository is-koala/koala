import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/home/models/job.dart';
import 'package:koala/employee/features/home/services/job_category_service.dart';
import 'package:koala/product/utils/result.dart';

/// Kategoriler bir kez çekilip elde tutulur; ilan formu ve keşfet aynı örneği
/// okur. Yükleniyor/hata durumu ekranındır.
class JobCategoryRepository extends ChangeNotifier {
  JobCategoryRepository({JobCategoryService? service})
    : _service = service ?? JobCategoryService();

  final JobCategoryService _service;

  List<JobCategory> _categories = const [];
  bool _hasLoaded = false;

  /// Süren istek; ikinci çağıran yeni istek atmaz, bunu bekler.
  Future<Result<List<JobCategory>>>? _loading;

  List<JobCategory> get categories => List.unmodifiable(_categories);

  /// Liste sunucudan en az bir kez alındı; boşsa kategori tanımlı değil.
  bool get hasLoaded => _hasLoaded;

  /// Elde liste varsa onu verir; [force] ya da hiç alınmadıysa çeker.
  Future<Result<List<JobCategory>>> load({bool force = false}) {
    if (_hasLoaded && !force) return Future.value(Result.ok(categories));
    final pending = _loading;
    if (pending != null) return pending;

    late final Future<Result<List<JobCategory>>> loading;
    loading = _fetch().whenComplete(() {
      if (identical(_loading, loading)) _loading = null;
    });
    return _loading = loading;
  }

  Future<Result<List<JobCategory>>> _fetch() async {
    final result = await Result.guard(_service.fetchCategories);
    if (result case Ok(value: final categories)) {
      _categories = categories;
      _hasLoaded = true;
      notifyListeners();
    }
    return result;
  }

  JobCategory? byCode(String code) {
    for (final category in _categories) {
      if (category.code == code) return category;
    }
    return null;
  }
}
