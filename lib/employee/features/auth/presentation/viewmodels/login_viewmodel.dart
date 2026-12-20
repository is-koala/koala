import 'package:flutter/foundation.dart';
import 'package:koala/employee/features/auth/services/auth_service.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// E-posta ve şifreyle giriş. Başarıda kullanıcının tarafına göre açılacak
/// yol döner.
class LoginViewModel extends ChangeNotifier {
  LoginViewModel({AuthService? authService})
    : _authService = authService ?? AuthService();

  final AuthService _authService;
  bool _disposed = false;

  bool _isSubmitting = false;
  bool get isSubmitting => _isSubmitting;

  /// Giriş sürüyorsa `null`.
  Future<Result<String>?> login({
    required String email,
    required String password,
  }) async {
    if (_isSubmitting) return null;

    final address = email.trim();
    if (address.isEmpty || password.isEmpty) {
      return const Result.failure(
        ApiException(
          message: 'E-posta ve şifreni gir.',
          type: ApiErrorType.validation,
        ),
      );
    }

    _set(() => _isSubmitting = true);
    final result = await Result.guard(() async {
      final user = await _authService.login(email: address, password: password);
      return user.isEmployer ? '/business/home' : '/explore';
    });
    _set(() => _isSubmitting = false);
    return result;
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
