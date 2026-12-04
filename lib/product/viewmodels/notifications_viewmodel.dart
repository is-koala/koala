import 'package:material_ui/material_ui.dart';
import 'package:koala/product/models/app_notification.dart';
import 'package:koala/product/repositories/notification_repository.dart';
import 'package:koala/product/utils/result.dart';

/// Bildirim listesi; iki kabuk da kullanıyor. Liste ve okunmamış sayısı oturum
/// boyunca [NotificationRepository]'de, sekme rozeti de oradan okuyor.
class NotificationsViewModel extends ChangeNotifier {
  NotificationsViewModel({required this._notifications}) {
    _notifications.addListener(notifyListeners);
  }

  final NotificationRepository _notifications;

  bool _isLoading = false;
  bool _isMarkingRead = false;
  String? _errorMessage;
  bool _disposed = false;

  List<AppNotification> get notifications => _notifications.notifications;

  bool get isLoading => _isLoading;

  bool get hasMore => _notifications.hasMore;

  bool get hasUnread => _notifications.hasUnread;

  bool get isMarkingRead => _isMarkingRead;

  String? get errorMessage => _errorMessage;

  /// [silent] göstergeyi açmaz (çekerek yenileme).
  Future<void> load({bool silent = false}) async {
    _set(() {
      _isLoading = !silent;
      _errorMessage = null;
    });
    final result = await _notifications.load();
    _set(() {
      _isLoading = false;
      _errorMessage = result.errorOrNull?.message;
    });
  }

  Future<void> loadMore() => _report(_notifications.loadMore());

  Future<void> markRead(String id) => _report(_notifications.markRead(id));

  /// Başarılıysa `true`.
  Future<bool> markAllRead() async {
    if (_isMarkingRead || !hasUnread) return false;
    _set(() {
      _isMarkingRead = true;
      _errorMessage = null;
    });
    final result = await _notifications.markAllRead();
    _set(() {
      _isMarkingRead = false;
      _errorMessage = result.errorOrNull?.message;
    });
    return result is Ok;
  }

  Future<void> _report(Future<Result<void>> action) async {
    final result = await action;
    if (result case Failure(:final error)) {
      _set(() => _errorMessage = error.message);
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
    _notifications.removeListener(notifyListeners);
    super.dispose();
  }
}
