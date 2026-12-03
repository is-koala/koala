import 'package:flutter/foundation.dart';
import 'package:koala/business/features/home/models/talent_pool_entry.dart';
import 'package:koala/business/features/home/presentation/providers/b_talent_pool_provider.dart';

/// Yetenek havuzu. Liste oturum boyunca [BTalentPoolProvider]'da; başvuru ve
/// profil ekranları da aynı listeye ekliyor.
class BTalentPoolViewModel extends ChangeNotifier {
  BTalentPoolViewModel({required this._pool}) {
    _pool.addListener(notifyListeners);
  }

  final BTalentPoolProvider _pool;

  List<TalentPoolEntry> get entries => _pool.entries;

  bool get isLoading => _pool.isLoading;

  bool get isLoadingMore => _pool.isLoadingMore;

  String? get errorMessage => _pool.errorMessage;

  Future<void> load({bool force = false}) => _pool.load(force: force);

  Future<void> loadMore() => _pool.loadMore();

  /// Başarıda `null`, değilse gösterilecek hata.
  Future<String?> updateNote(TalentPoolEntry entry, String note) async {
    final updated = await _pool.addWorker(entry.worker, note: note);
    return updated ? null : _pool.errorMessage ?? 'Not güncellenemedi.';
  }

  /// Başarıda `null`, değilse gösterilecek hata.
  Future<String?> remove(TalentPoolEntry entry) async {
    final removed = await _pool.removeWorker(entry.worker.id);
    return removed ? null : _pool.errorMessage ?? 'Havuzdan çıkarılamadı.';
  }

  @override
  void dispose() {
    _pool.removeListener(notifyListeners);
    super.dispose();
  }
}
