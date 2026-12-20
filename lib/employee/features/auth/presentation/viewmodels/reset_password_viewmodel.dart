import 'package:flutter/foundation.dart';
import 'package:koala/employee/features/auth/services/auth_service.dart';
import 'package:koala/product/constants/password_rule.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// E-postadaki bağlantının [_token]'ıyla yeni şifre koyar.
class ResetPasswordViewModel extends ChangeNotifier {
  ResetPasswordViewModel({required this._token, AuthService? authService})
    : _authService = authService ?? AuthService();

  final String _token;
  final AuthService _authService;
  bool _disposed = false;

  bool _isSaving = false;
  bool get isSaving => _isSaving;

  /// Kaydetme sürüyorsa `null`.
  Future<Result<void>?> submit({
    required String password,
    required String confirmation,
  }) async {
    if (_isSaving) return null;

    if (!PasswordRule.isSatisfiedBy(password)) {
      return const Result.failure(
        ApiException(
          message: PasswordRule.requirement,
          type: ApiErrorType.validation,
        ),
      );
    }
    if (password != confirmation) {
      return const Result.failure(
        ApiException(
          message: 'Şifreler eşleşmiyor.',
          type: ApiErrorType.validation,
        ),
      );
    }

    _set(() => _isSaving = true);
    final result = await Result.guard<void>(
      () =>
          _authService.resetPassword(resetToken: _token, newPassword: password),
    );
    _set(() => _isSaving = false);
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
