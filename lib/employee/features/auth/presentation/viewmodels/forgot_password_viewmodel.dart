import 'package:flutter/foundation.dart';
import 'package:koala/employee/features/auth/services/auth_service.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// Şifre yenileme bağlantısı ister. Sunucu hesabın varlığını söylemiyor;
/// başarı yalnız "istek alındı" demek.
class ForgotPasswordViewModel extends ChangeNotifier {
  ForgotPasswordViewModel({AuthService? authService})
    : _authService = authService ?? AuthService();

  final AuthService _authService;
  bool _disposed = false;

  bool _isSending = false;
  bool get isSending => _isSending;

  /// Gönderim sürüyorsa `null`.
  Future<Result<void>?> send(String email) async {
    if (_isSending) return null;

    final address = email.trim();
    if (address.isEmpty || !address.contains('@')) {
      return const Result.failure(
        ApiException(
          message: 'Geçerli bir e-posta adresi gir.',
          type: ApiErrorType.validation,
        ),
      );
    }

    _set(() => _isSending = true);
    final result = await Result.guard<void>(
      () => _authService.forgotPassword(address),
    );
    _set(() => _isSending = false);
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
