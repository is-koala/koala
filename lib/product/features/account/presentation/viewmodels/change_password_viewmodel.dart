import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/auth/services/user_service.dart';
import 'package:koala/product/constants/password_rule.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// Parola değiştirme. Bu cihazın oturumu açık kalıyor; sunucu diğerlerini
/// kapatıyor.
class ChangePasswordViewModel extends ChangeNotifier {
  ChangePasswordViewModel({UserService? userService})
    : _userService = userService ?? UserService();

  final UserService _userService;

  bool _isSaving = false;
  bool _disposed = false;

  bool get isSaving => _isSaving;

  /// Doğrulayıp parolayı değiştirir; kurallar ağ turu beklemeden istemcide.
  /// Kayıt sürerken `null`.
  Future<Result<void>?> submit({
    required String current,
    required String next,
    required String repeated,
  }) async {
    if (_isSaving) return null;
    final invalid = _validate(current, next, repeated);
    if (invalid != null) {
      return Result.failure(
        ApiException(message: invalid, type: ApiErrorType.validation),
      );
    }

    _set(() => _isSaving = true);
    // Yanlış mevcut parolada sunucu `400` döndürüyor. `401` gelse de
    // `AuthInterceptor` bir kez tazeleyip hatayı buraya bırakıyor; oturum
    // yalnız yenileme de düşerse kapanır.
    final result = await Result.guard(
      () => _userService.changePassword(
        currentPassword: current,
        newPassword: next,
        confirmNewPassword: repeated,
      ),
    );
    _set(() => _isSaving = false);
    return result;
  }

  static String? _validate(String current, String next, String repeated) {
    if (current.isEmpty || next.isEmpty || repeated.isEmpty) {
      return 'Bütün alanları doldurun.';
    }
    if (!PasswordRule.isSatisfiedBy(next)) return PasswordRule.requirement;
    if (next != repeated) return 'Şifreler eşleşmiyor.';
    if (next == current) {
      return 'Yeni şifreniz mevcut şifrenizden farklı olmalı.';
    }
    return null;
  }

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
