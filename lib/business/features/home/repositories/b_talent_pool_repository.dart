import 'package:material_ui/material_ui.dart';
import 'package:koala/business/features/home/models/talent_pool_entry.dart';
import 'package:koala/business/features/home/services/talent_pool_service.dart';
import 'package:koala/employee/features/home/models/job_detail.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// Havuz üyeliği. Liste sayfalı: "listede yok" "havuzda yok" demek değil.
/// Bilinmiyorken `PUT` atılmaz, gövdesiz `PUT` notu siler.
enum TalentPoolMembership { yes, no, unknown }

/// Yetenek havuzu. Ekleme ve çıkarma iyimser; reddedilirse geri alınır.
/// Yükleniyor/hata durumu ekranındır.
class BTalentPoolRepository extends ChangeNotifier {
  BTalentPoolRepository({TalentPoolService? service})
    : _service = service ?? TalentPoolService();

  final TalentPoolService _service;

  final List<TalentPoolEntry> _entries = [];
  bool _hasLoaded = false;
  bool _isLast = false;
  int _page = 0;
  Future<Result<void>>? _loading;
  Future<Result<void>>? _loadingMore;
  int _generation = 0;

  List<TalentPoolEntry> get entries => List.unmodifiable(_entries);

  bool get hasLoaded => _hasLoaded;

  bool get hasMore => !_isLast;

  /// Son sayfa gelmeden görünmeyen biri için [unknown].
  TalentPoolMembership isInPool(String workerId) {
    if (_entries.any((entry) => entry.worker.id == workerId)) {
      return TalentPoolMembership.yes;
    }
    if (_hasLoaded && _isLast) return TalentPoolMembership.no;
    return TalentPoolMembership.unknown;
  }

  /// Elde liste varsa dokunmaz; [force] ya da hiç alınmadıysa ilk sayfayı
  /// çeker. Süren yükleme varsa onu bekler.
  Future<Result<void>> load({bool force = false}) {
    if (_hasLoaded && !force) return Future.value(const Result.ok(null));
    final pending = _loading;
    if (pending != null) return pending;

    late final Future<Result<void>> loading;
    loading = _fetchPage(first: true).whenComplete(() {
      if (identical(_loading, loading)) _loading = null;
    });
    return _loading = loading;
  }

  Future<Result<void>> loadMore() {
    if (_loading != null || _isLast) return Future.value(const Result.ok(null));
    final pending = _loadingMore;
    if (pending != null) return pending;

    late final Future<Result<void>> loading;
    loading = _fetchPage(first: false).whenComplete(() {
      if (identical(_loadingMore, loading)) _loadingMore = null;
    });
    return _loadingMore = loading;
  }

  Future<Result<void>> _fetchPage({required bool first}) async {
    final generation = _generation;
    final result = await Result.guard(
      () => _service.fetchTalentPool(page: first ? 0 : _page + 1),
    );
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    switch (result) {
      case Ok(value: final page):
        if (first) _entries.clear();
        _entries.addAll(page.entries);
        _page = page.page;
        _isLast = page.last;
        _hasLoaded = true;
        notifyListeners();
        return const Result.ok(null);
      case Failure(:final error):
        return _failure(error);
    }
  }

  /// Üyelik bilinene kadar sayfaları çeker; bir sayfa düşerse hatayı verir.
  Future<Result<TalentPoolMembership>> ensureMembership(String workerId) async {
    final loaded = await load();
    if (loaded case Failure(:final error)) return Result.failure(error);

    while (isInPool(workerId) == TalentPoolMembership.unknown && !_isLast) {
      final before = _entries.length;
      final more = await loadMore();
      if (more case Failure(:final error)) return Result.failure(error);
      if (_entries.length == before && !_isLast) break;
    }
    return Result.ok(isInPool(workerId));
  }

  /// Zaten havuzdaysa notu günceller; not yoksa gövdesiz `PUT` atılmaz.
  Future<Result<void>> addWorker(JobCreator worker, {String? note}) async {
    if (isInPool(worker.id) == TalentPoolMembership.yes && note == null) {
      return const Result.ok(null);
    }

    final generation = _generation;
    final existing = _indexOf(worker.id);
    TalentPoolEntry? replaced;
    if (existing >= 0) {
      replaced = _entries[existing];
      _entries[existing] = TalentPoolEntry(
        id: replaced.id,
        worker: replaced.worker,
        companyId: replaced.companyId,
        note: note,
        createdAt: replaced.createdAt,
      );
    } else {
      _entries.insert(
        0,
        TalentPoolEntry(id: worker.id, worker: worker, note: note),
      );
    }
    notifyListeners();

    final result = await Result.guard(
      () => _service.addWorker(worker.id, note: note),
    );
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    switch (result) {
      case Ok(value: final saved):
        final index = _indexOf(worker.id);
        if (index >= 0) _entries[index] = saved;
        notifyListeners();
        return const Result.ok(null);
      case Failure(:final error):
        if (replaced != null) {
          final index = _indexOf(worker.id);
          if (index >= 0) _entries[index] = replaced;
        } else {
          _entries.removeWhere((entry) => entry.worker.id == worker.id);
        }
        notifyListeners();
        return _failure(error);
    }
  }

  /// Üyelik bilinmiyorsa hiçbir şey göndermez.
  Future<Result<void>> toggleWorker(JobCreator worker, {String? note}) async {
    final membership = await ensureMembership(worker.id);
    switch (membership) {
      case Failure(:final error):
        return Result.failure(error);
      case Ok(value: TalentPoolMembership.yes):
        return removeWorker(worker.id);
      case Ok(value: TalentPoolMembership.no):
        return addWorker(worker, note: note);
      case Ok(value: TalentPoolMembership.unknown):
        return const Result.failure(_unknownMembership);
    }
  }

  static const ApiException _unknownMembership = ApiException(
    message: 'Havuz durumu alınamadı.',
    type: ApiErrorType.unknown,
  );

  Future<Result<void>> removeWorker(String workerId) async {
    final index = _indexOf(workerId);
    if (index < 0) return const Result.ok(null);

    final removed = _entries.removeAt(index);
    final generation = _generation;
    notifyListeners();

    final result = await Result.guard(() => _service.removeWorker(workerId));
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    if (result case Failure(:final error)) {
      _entries.insert(index, removed);
      notifyListeners();
      return _failure(error);
    }
    return const Result.ok(null);
  }

  /// Ekrana gidecek Türkçe metinle hata; asıl hata [ApiException.cause]'da.
  static Result<T> _failure<T>(ApiException error) {
    final message = switch (error.errorCode) {
      'TALENT_CANNOT_ADD_SELF' => 'Kendinizi yetenek havuzuna ekleyemezsiniz.',
      _ => null,
    };
    if (message == null) return Result.failure(error);
    return Result.failure(
      ApiException(
        message: message,
        type: error.type,
        statusCode: error.statusCode,
        errorCode: error.errorCode,
        cause: error,
      ),
    );
  }

  int _indexOf(String workerId) {
    return _entries.indexWhere((entry) => entry.worker.id == workerId);
  }

  void clear() {
    _generation++;
    _entries.clear();
    _hasLoaded = false;
    _isLast = false;
    _page = 0;
    _loading = null;
    _loadingMore = null;
    notifyListeners();
  }
}
