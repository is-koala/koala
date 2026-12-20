import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/profile/repositories/availability_repository.dart';
import 'package:koala/employee/features/profile/repositories/user_repository.dart';
import 'package:koala/employee/features/profile/presentation/widgets/availability_exception_sheet.dart';
import 'package:koala/product/models/availability_day.dart';
import 'package:koala/product/models/availability_exception.dart';
import 'package:koala/product/models/availability_slot.dart';
import 'package:koala/product/utils/result.dart';

/// Müsaitliğim: haftalık şablon ve tarih istisnaları. Taslak [AvailabilityRepository]'de;
/// profil sekmesi aynı kaydı okuyor.
///
/// Düzenleme yalnız kayıt bu kullanıcı için yüklüyse açık. Seçiciler açıkken
/// oturum değişebilir; ekran düzenlemeye başlarken [editableUserId]'yi alır,
/// sonuçta aynı kullanıcıyla geri verir.
class AvailabilityViewModel extends ChangeNotifier {
  AvailabilityViewModel({required this._users, required this._availability}) {
    _users.addListener(notifyListeners);
    _availability.addListener(notifyListeners);
  }

  final UserRepository _users;
  final AvailabilityRepository _availability;

  String? get _userId => _users.user?.id;

  /// Kayıt bu kullanıcı için yüklüyse kullanıcı kimliği, değilse `null`.
  String? get editableUserId {
    final userId = _userId;
    if (userId == null) return null;
    return _availability.isLoadedFor(userId) ? userId : null;
  }

  bool get isInitialized => editableUserId != null;

  /// Yükleme durduysa nedeni.
  String? get initializationError =>
      _users.user == null ? _userErrorMessage : _loadErrorMessage;

  /// Profil okunamadıysa sebebi; müsaitlik kullanıcıya bağlı.
  String? _userErrorMessage;
  String? _loadErrorMessage;
  bool _disposed = false;

  bool get isSaving => _isSaving;
  bool _isSaving = false;

  /// Son kaydın hatası.
  String? get errorMessage => _errorMessage;
  String? _errorMessage;

  List<AvailabilitySlot> slotsForDay(AvailabilityDay day) =>
      _availability.slotsForDay(day);

  List<AvailabilityException> get exceptions =>
      _availability.availability?.exceptions ?? const [];

  /// Profil gelmezse ekrana gösterilecek hata.
  Future<String?> ensureLoaded() async {
    final result = await _users.ensure();
    _userErrorMessage = result.errorOrNull?.message;
    final userId = result.valueOrNull?.id;
    if (userId == null) {
      if (!_disposed) notifyListeners();
      return _userErrorMessage ?? 'Profil bilgisi alınamadı.';
    }
    if (!_availability.isLoadedFor(userId)) await _loadAvailability(userId);
    return null;
  }

  Future<void> _loadAvailability(String userId) async {
    final result = await _availability.load(userId);
    _set(() => _loadErrorMessage = result.errorOrNull?.message);
  }

  Future<void> reload() async {
    final userId = _userId;
    if (userId == null) {
      await ensureLoaded();
      return;
    }
    await _loadAvailability(userId);
  }

  /// Aralık geçersizse hata metni; oturum değiştiyse sessizce `null`.
  String? addSlot(
    String userId,
    AvailabilityDay day, {
    required TimeOfDay start,
    required TimeOfDay end,
  }) {
    if (editableUserId != userId) return null;
    final slot = AvailabilitySlot(
      day: day,
      startTime: _asApiTime(start),
      endTime: _asApiTime(end),
    );
    if (slot.startMinutes >= slot.endMinutes) {
      return 'Bitiş saati başlangıç saatinden sonra olmalı.';
    }
    _availability.replaceDaySlots(userId, day, [...slotsForDay(day), slot]);
    return null;
  }

  void removeSlot(AvailabilityDay day, int index) {
    final userId = editableUserId;
    if (userId == null) return;
    final slots = slotsForDay(day);
    if (index < 0 || index >= slots.length) return;
    _availability.replaceDaySlots(userId, day, [...slots]..removeAt(index));
  }

  /// `null`: düzenlenemiyor, istek gitmedi.
  Future<bool?> saveWeekly() async {
    final userId = editableUserId;
    if (userId == null) return null;
    return _save(() => _availability.saveWeekly(userId));
  }

  /// `null`: oturum değişti, istek gitmedi.
  Future<bool?> saveException(
    String userId,
    AvailabilityExceptionInput input,
  ) async {
    if (editableUserId != userId) return null;
    return _save(
      () => _availability.saveException(
        userId: userId,
        date: input.date,
        available: input.available,
        note: input.note,
      ),
    );
  }

  /// `null`: oturum değişti ya da kayıt sunucuda değil, istek gitmedi.
  Future<bool?> deleteException(
    String userId,
    AvailabilityException exception,
  ) async {
    final exceptionId = exception.id;
    if (editableUserId != userId || exceptionId == null) return null;
    return _save(() => _availability.deleteException(userId, exceptionId));
  }

  /// Kayıt sırasında ikinci istek gitmez; hata [errorMessage]'a yazılır.
  Future<bool> _save(Future<Result<void>> Function() action) async {
    if (_isSaving) return false;
    _set(() {
      _isSaving = true;
      _errorMessage = null;
    });
    final result = await action();
    _set(() {
      _isSaving = false;
      _errorMessage = result.errorOrNull?.message;
    });
    return result is Ok;
  }

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  static String _asApiTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  @override
  void dispose() {
    _disposed = true;
    _users.removeListener(notifyListeners);
    _availability.removeListener(notifyListeners);
    super.dispose();
  }
}
