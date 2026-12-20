import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/auth/models/current_user.dart';
import 'package:koala/employee/features/auth/models/pending_verification.dart';
import 'package:koala/employee/features/auth/services/user_service.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// Oturum sahibinin profili; profil, ayarlar ve hesap düzenleme aynı kaydı
/// okuyor. Yükleniyor/hata durumu ekranındır: her çağrı [Result] döndürür,
/// dinleyenlere yalnız kullanıcı değişince haber gider.
class UserRepository extends ChangeNotifier {
  UserRepository({UserService? userService})
    : _userService = userService ?? UserService();

  /// Kullanıcısı yüklenmiş depo; sayfa testleri `/users/me`'yi sahtelemeden
  /// `CurrentUserGate`'in içini kurabilsin.
  @visibleForTesting
  UserRepository.withUser(CurrentUser user, {UserService? userService})
    : _userService = userService ?? UserService(),
      _user = user;

  final UserService _userService;

  CurrentUser? _user;

  /// Çıkıştan sonra dönen istekler yeni oturuma yazmasın.
  int _generation = 0;

  /// Süren yükleme; ikinci çağıran yeni istek atmaz, bunu bekler.
  Future<Result<CurrentUser>>? _loading;

  /// İlk yükleme bitene kadar `null`.
  CurrentUser? get user => _user;

  /// `CurrentUserGate`'in içindeki sayfalar için: kapı kullanıcı gelmeden
  /// sayfayı kurmuyor, burada `null` programlama hatasıdır.
  CurrentUser get requireUser =>
      _user ??
      (throw StateError(
        'UserRepository.requireUser kullanıcı yüklenmeden okundu; sayfa '
        'CurrentUserGate içinde açılmalı.',
      ));

  /// Kullanıcıyı sunucudan çeker. Süren istek varken yeni istek atmaz ama
  /// **bekler**: soğuk açılışta push dokunması boş kullanıcı bulmasın (#170).
  Future<Result<CurrentUser>> load() {
    final pending = _loading;
    if (pending != null) return pending;

    late final Future<Result<CurrentUser>> loading;
    loading = _fetch().whenComplete(() {
      if (identical(_loading, loading)) _loading = null;
    });
    return _loading = loading;
  }

  /// Eldeki kullanıcı; yoksa [load].
  Future<Result<CurrentUser>> ensure() {
    final user = _user;
    return user != null ? Future.value(Result.ok(user)) : load();
  }

  Future<Result<CurrentUser>> _fetch() async {
    final generation = _generation;
    final result = await Result.guard(_userService.fetchCurrentUser);
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    if (result case Ok(value: final user)) _setUser(user);
    return result;
  }

  /// Profili günceller. Başarıda doğrulama bekleyen alanlar döner (boş değilse
  /// e-posta/telefon henüz yazılmadı).
  Future<Result<List<PendingVerification>>> updateProfile({
    String? firstName,
    String? lastName,
    String? phoneNumber,
    String? email,
    DateTime? birthDate,
    Gender? gender,
    String? jobTitle,
    String? about,
    String? qualifications,
    String? interests,
    String? iban,
  }) async {
    final generation = _generation;
    final result = await Result.guard(
      () => _userService.updateProfile(
        firstName: firstName,
        lastName: lastName,
        phoneNumber: phoneNumber,
        email: email,
        birthDate: birthDate,
        gender: gender,
        jobTitle: jobTitle,
        about: about,
        qualifications: qualifications,
        interests: interests,
        iban: iban,
      ),
    );
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    switch (result) {
      case Ok(value: final update):
        _setUser(update.user);
        return Result.ok(update.pendingVerifications);
      case Failure(:final error):
        return Result.failure(error);
    }
  }

  Future<Result<void>> uploadProfilePicture(String filePath) {
    return _mutateAndReload(() => _userService.uploadProfilePicture(filePath));
  }

  Future<Result<void>> uploadCv(String filePath) {
    return _mutateAndReload(() async {
      await _userService.uploadCv(filePath);
    });
  }

  Future<Result<void>> deleteCv() => _mutateAndReload(_userService.deleteCv);

  Future<Result<void>> _mutateAndReload(Future<void> Function() action) async {
    final generation = _generation;
    final result = await Result.guard(() async {
      await action();
      if (generation != _generation) return null;
      return _userService.fetchCurrentUser();
    });
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    switch (result) {
      case Ok(:final value):
        if (value != null) _setUser(value);
        return const Result.ok(null);
      case Failure(:final error):
        return Result.failure(error);
    }
  }

  /// Aynı veriyle gelen kayıt bildirim üretmez: sessiz tazeleme dinleyen her
  /// sayfayı boşuna yeniden kurardı.
  void _setUser(CurrentUser user) {
    if (user.hasSameDataAs(_user)) return;
    _user = user;
    notifyListeners();
  }

  void clear() {
    _generation++;
    _loading = null;
    if (_user == null) return;
    _user = null;
    notifyListeners();
  }
}
