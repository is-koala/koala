import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/auth/services/auth_service.dart';
import 'package:koala/employee/features/jobs/presentation/providers/timesheet_queue_provider.dart';
import 'package:koala/product/network/realtime_client.dart';
import 'package:koala/product/repositories/notification_repository.dart';
import 'package:koala/product/theme/theme_provider.dart';

/// Ayarlar menüsü; iki kabuk da kullanıyor. Görünüm satırı ve çıkış burada.
class SettingsViewModel extends ChangeNotifier {
  /// [sessionResets] tarafın oturum boyunca veri tutan sağlayıcılarını
  /// temizler. `signOut` testte çıkışı ağ olmadan sürmek için.
  SettingsViewModel({
    required this._theme,
    required this._notifications,
    required this._sessionResets,
    this._timesheetQueue,
    this._signOut,
  }) {
    _theme.addListener(notifyListeners);
  }

  final ThemeProvider _theme;
  final NotificationRepository _notifications;
  final List<VoidCallback> _sessionResets;
  final TimesheetQueueProvider? _timesheetQueue;
  final Future<void> Function()? _signOut;

  ThemeMode get themeMode => _theme.themeMode;

  /// Oturumu kapatır ve tarafın verisini siler. Sağlayıcılar uygulama boyunca
  /// yaşıyor; temizlenmezse sonraki oturum öncekinin verisini görür.
  Future<void> logout() async {
    // İlk `await`'ten önce: çıkış gecikse de eski bildirimler yeni oturuma
    // taşınmasın.
    _notifications.clear();

    final signOut = _signOut;
    if (signOut != null) {
      await signOut();
    } else {
      // Bekleyen kayıtlar diskte kalır; yalnız aktif bölüm işaretçisi
      // temizlenir.
      await _timesheetQueue?.pause();
      // Token silinmeden kapatılıyor ki yeniden bağlanmaya çalışmasın; sunucu
      // çağrısı düşse de token'lar silinir.
      await RealtimeClient().disconnect();
      await AuthService().logout();
    }

    for (final reset in _sessionResets) {
      reset();
    }
  }

  @override
  void dispose() {
    _theme.removeListener(notifyListeners);
    super.dispose();
  }
}
