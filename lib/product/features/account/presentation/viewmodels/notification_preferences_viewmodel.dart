import 'package:material_ui/material_ui.dart';
import 'package:koala/product/features/account/models/notification_preference.dart';
import 'package:koala/product/features/account/services/notification_preference_service.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// Bildirim tercihleri: kategori × kanal tablosu. Her anahtar kendi başına
/// kaydediliyor.
class NotificationPreferencesViewModel extends ChangeNotifier {
  NotificationPreferencesViewModel({NotificationPreferenceService? service})
    : _service = service ?? NotificationPreferenceService();

  final NotificationPreferenceService _service;

  List<NotificationPreferenceGroup> _groups = const [];
  bool _isLoading = true;
  String? _errorMessage;
  bool _disposed = false;

  /// Yazılmakta olan kombinasyonlar; aynı anahtar istek sürerken çevrilemez.
  final Set<String> _saving = {};

  List<NotificationPreferenceGroup> get groups => _groups;

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  bool isSaving(NotificationPreference row) => _saving.contains(_keyOf(row));

  Future<void> load({bool silent = false}) async {
    if (!silent) _set(() => _isLoading = true);

    try {
      final rows = await _service.fetchAll();
      _set(() {
        _groups = NotificationPreferenceGroup.groupAll(rows);
        _errorMessage = null;
      });
    } on ApiException catch (error) {
      _set(() => _errorMessage = error.message);
    } finally {
      _set(() => _isLoading = false);
    }
  }

  /// Anahtarı çevirir, sunucunun tablosuyla yeniler. İyimser değil: karar
  /// sunucuda, `400`'de geri dönen anahtar kafa karıştırır. Aynı anahtar
  /// kaydedilirken `null`.
  Future<Result<void>?> toggle(NotificationPreference row) async {
    final key = _keyOf(row);
    if (_saving.contains(key)) return null;
    _set(() => _saving.add(key));

    final result = await Result.guard(
      () => _service.update([
        NotificationPreferenceWrite(
          category: row.category,
          channel: row.channel,
          enabled: !row.enabled,
        ),
      ]),
    );
    _set(() {
      if (result case Ok(:final value)) {
        _groups = NotificationPreferenceGroup.groupAll(value);
      }
      _saving.remove(key);
    });
    return switch (result) {
      Ok() => const Result.ok(null),
      Failure(:final error) => Result.failure(error),
    };
  }

  static String _keyOf(NotificationPreference row) =>
      '${row.category}/${row.channel}';

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
