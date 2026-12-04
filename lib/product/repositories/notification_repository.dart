import 'package:material_ui/material_ui.dart';
import 'package:koala/product/models/app_notification.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/network/session_manager.dart';
import 'package:koala/product/services/notification_service.dart';
import 'package:koala/product/utils/result.dart';

/// Bildirim akışı; iki uygulama okuyor. Okunmamış sayısı sayfadan türemiyor,
/// sunucu ayrıca gönderiyor. Yükleniyor/hata durumu ekranındır.
class NotificationRepository extends ChangeNotifier {
  NotificationRepository({
    NotificationService? service,
    SessionManager? sessionManager,
  }) : _service = service ?? NotificationService(),
       _sessionManager = sessionManager ?? SessionManager() {
    _sessionManager.addListener(_handleSessionChange);
  }

  static const int _pageSize = 20;

  final NotificationService _service;
  final SessionManager _sessionManager;

  final List<AppNotification> _notifications = [];

  int _unreadCount = 0;
  int _page = 0;
  bool _isLast = true;
  bool _hasLoaded = false;
  Future<Result<void>>? _loading;
  Future<Result<void>>? _loadingMore;
  int _generation = 0;

  List<AppNotification> get notifications => List.unmodifiable(_notifications);

  int get unreadCount => _unreadCount;

  bool get hasUnread => _unreadCount > 0;

  bool get hasMore => !_isLast;

  /// Bir kez çekilmişse tekrar çekmez; zil her çizimde istek atmasın.
  Future<void> ensureLoaded() async {
    if (_hasLoaded) return;
    await load();
  }

  /// Daha önce çekildiyse yeniler; ön plana dönüşte çağrılıyor (rozet için
  /// canlı kanal yok). Hiç çekilmediyse başlatmaz, oturum yokken istek
  /// atılmasın.
  Future<void> refreshQuietly() async {
    if (!_hasLoaded) return;
    await load();
  }

  /// İlk sayfayı çeker; süren yükleme varsa onu bekler.
  Future<Result<void>> load() {
    final pending = _loading;
    if (pending != null) return pending;

    late final Future<Result<void>> loading;
    loading = _fetchFirstPage().whenComplete(() {
      if (identical(_loading, loading)) _loading = null;
    });
    return _loading = loading;
  }

  Future<Result<void>> _fetchFirstPage() async {
    final generation = _generation;
    final result = await Result.guard(
      () => _service.fetchFeed(page: 0, size: _pageSize),
    );
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    switch (result) {
      case Ok(value: final feed):
        _notifications
          ..clear()
          ..addAll(feed.notifications);
        _unreadCount = feed.unreadCount;
        _page = feed.page;
        _isLast = feed.last;
        _hasLoaded = true;
        notifyListeners();
        return const Result.ok(null);
      case Failure(:final error):
        return Result.failure(error);
    }
  }

  /// Sonraki sayfa; ilk sayfa yüklenirken ya da son sayfadaysa istek atmaz.
  /// Hata eldeki listeyi silmez, okumaya devam edilebilsin.
  Future<Result<void>> loadMore() {
    if (_loading != null || _isLast) return Future.value(const Result.ok(null));
    final pending = _loadingMore;
    if (pending != null) return pending;

    late final Future<Result<void>> loading;
    loading = _fetchNextPage().whenComplete(() {
      if (identical(_loadingMore, loading)) _loadingMore = null;
    });
    return _loadingMore = loading;
  }

  Future<Result<void>> _fetchNextPage() async {
    final generation = _generation;
    final result = await Result.guard(
      () => _service.fetchFeed(page: _page + 1, size: _pageSize),
    );
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    switch (result) {
      case Ok(value: final feed):
        _notifications.addAll(feed.notifications);
        _unreadCount = feed.unreadCount;
        _page = feed.page;
        _isLast = feed.last;
        notifyListeners();
        return const Result.ok(null);
      case Failure(:final error):
        return Result.failure(error);
    }
  }

  /// Okundu işaretler ve listeyi yerelde günceller. Çağrı düşerse rozet olduğu
  /// gibi kalır; okunmamışı okundu göstermek yanlış yöne hata olur.
  Future<Result<void>> markRead(String notificationId) async {
    final index = _notifications.indexWhere(
      (notification) => notification.id == notificationId,
    );
    if (index == -1 || _notifications[index].isRead) {
      return const Result.ok(null);
    }
    final generation = _generation;

    final result = await Result.guard(() => _service.markRead(notificationId));
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    if (result is Failure) return result;

    // Bu arada liste yenilenmiş olabilir; hedef güncel listede yeniden
    // bulunmalı.
    final currentIndex = _notifications.indexWhere(
      (notification) => notification.id == notificationId,
    );
    if (currentIndex == -1 || _notifications[currentIndex].isRead) {
      return result;
    }

    _notifications[currentIndex] = _notifications[currentIndex].copyWithRead(
      DateTime.now(),
    );
    if (_unreadCount > 0) _unreadCount--;
    notifyListeners();
    return result;
  }

  /// Hepsini okundu işaretler, sonra ilk sayfayı yeniden çeker.
  /// Okunmamış yoksa istek atmaz.
  Future<Result<void>> markAllRead() async {
    if (!hasUnread) return const Result.ok(null);
    final generation = _generation;
    final result = await Result.guard(_service.markAllRead);
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    if (result case Failure(:final error)) return Result.failure(error);
    return load();
  }

  void clear() {
    _generation++;
    _notifications.clear();
    _unreadCount = 0;
    _page = 0;
    _isLast = true;
    _hasLoaded = false;
    _loading = null;
    _loadingMore = null;
    notifyListeners();
  }

  void _handleSessionChange() {
    // `SessionManager` zorunlu çıkışın da tek sınırı; çıkış durumuna bakmak
    // bütün `end` yollarını kapsıyor.
    if (!_sessionManager.isLoggedIn) clear();
  }

  @override
  void dispose() {
    _sessionManager.removeListener(_handleSessionChange);
    super.dispose();
  }
}
