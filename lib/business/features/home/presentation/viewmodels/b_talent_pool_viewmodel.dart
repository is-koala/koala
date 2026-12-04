import 'package:material_ui/material_ui.dart';
import 'package:koala/business/features/home/models/talent_pool_entry.dart';
import 'package:koala/business/features/home/repositories/b_talent_pool_repository.dart';

/// Yetenek havuzu. Liste oturum boyunca [BTalentPoolRepository]'de; başvuru ve
/// profil ekranları da aynı listeye ekliyor.
class BTalentPoolViewModel extends ChangeNotifier {
  BTalentPoolViewModel({required this._pool}) {
    _pool.addListener(notifyListeners);
  }

  final BTalentPoolRepository _pool;

  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _errorMessage;
  bool _disposed = false;

  List<TalentPoolEntry> get entries => _pool.entries;

  bool get isLoading => _isLoading;

  bool get isLoadingMore => _isLoadingMore;

  String? get errorMessage => _errorMessage;

  Future<void> load({bool force = false}) async {
    if (_isLoading) return;
    _set(() {
      _isLoading = true;
      _errorMessage = null;
    });
    final result = await _pool.load(force: force);
    _set(() {
      _isLoading = false;
      _errorMessage = result.errorOrNull?.message;
    });
  }

  /// Hata eldeki listeyi silmez.
  Future<void> loadMore() async {
    if (_isLoadingMore || _isLoading || !_pool.hasMore) return;
    _set(() => _isLoadingMore = true);
    final result = await _pool.loadMore();
    _set(() {
      _isLoadingMore = false;
      _errorMessage = result.errorOrNull?.message ?? _errorMessage;
    });
  }

  /// Başarıda `null`, değilse gösterilecek hata.
  Future<String?> updateNote(TalentPoolEntry entry, String note) async {
    final result = await _pool.addWorker(entry.worker, note: note);
    return result.errorOrNull?.message;
  }

  /// Başarıda `null`, değilse gösterilecek hata.
  Future<String?> remove(TalentPoolEntry entry) async {
    final result = await _pool.removeWorker(entry.worker.id);
    return result.errorOrNull?.message;
  }

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _pool.removeListener(notifyListeners);
    super.dispose();
  }
}
