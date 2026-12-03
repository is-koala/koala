import 'package:material_ui/material_ui.dart';
import 'package:koala/product/models/app_notification.dart';
import 'package:koala/product/providers/notification_provider.dart';

/// Bildirim listesi; iki kabuk da kullanıyor. Liste ve okunmamış sayısı oturum
/// boyunca [NotificationProvider]'da, sekme rozeti de oradan okuyor.
class NotificationsViewModel extends ChangeNotifier {
  NotificationsViewModel({required this._notifications}) {
    _notifications.addListener(notifyListeners);
  }

  final NotificationProvider _notifications;

  List<AppNotification> get notifications => _notifications.notifications;

  bool get isLoading => _notifications.isLoading;

  bool get hasMore => _notifications.hasMore;

  bool get hasUnread => _notifications.hasUnread;

  bool get isMarkingRead => _notifications.isMarkingRead;

  String? get errorMessage => _notifications.errorMessage;

  Future<void> load({bool silent = false}) =>
      _notifications.load(silent: silent);

  Future<void> loadMore() => _notifications.loadMore();

  Future<void> markRead(String id) => _notifications.markRead(id);

  Future<bool> markAllRead() => _notifications.markAllRead();

  @override
  void dispose() {
    _notifications.removeListener(notifyListeners);
    super.dispose();
  }
}
