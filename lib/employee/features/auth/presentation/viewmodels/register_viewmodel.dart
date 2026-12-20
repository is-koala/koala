import 'package:flutter/foundation.dart';
import 'package:koala/employee/features/auth/services/auth_service.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// Kaydın ilk adımı: ad, soyad ve e-posta; sunucu doğrulama bağlantısı
/// gönderir. Kayıtlı adreste de başarı dönüyor, hesap varlığı sızmasın.
class RegisterViewModel extends ChangeNotifier {
  RegisterViewModel({required this.isBusiness, AuthService? authService})
    : _authService = authService ?? AuthService();

  final bool isBusiness;
  final AuthService _authService;
  bool _disposed = false;

  /// Kaba kontrol; asıl doğrulama backend'de.
  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  bool _isSubmitting = false;
  bool get isSubmitting => _isSubmitting;

  /// Başarıda bekleme ekranının yolu; gönderim sürüyorsa `null`.
  Future<Result<String>?> register({
    required String firstName,
    required String lastName,
    required String email,
  }) async {
    if (_isSubmitting) return null;

    final first = firstName.trim();
    final last = lastName.trim();
    final address = email.trim();
    if (first.isEmpty || last.isEmpty || address.isEmpty) {
      return _invalid('Lütfen tüm alanları doldur.');
    }
    if (!_emailPattern.hasMatch(address)) {
      return _invalid('Geçerli bir e-posta adresi gir.');
    }

    _set(() => _isSubmitting = true);
    final result = await Result.guard(() async {
      await _authService.startRegistration(
        firstName: first,
        lastName: last,
        email: address,
        isEmployer: isBusiness,
      );
      return '/auth/register-type/register/email-verification-pending'
          '?isBusiness=$isBusiness&email=${Uri.encodeQueryComponent(address)}';
    });
    _set(() => _isSubmitting = false);
    return result;
  }

  static Result<String> _invalid(String message) => Result.failure(
    ApiException(message: message, type: ApiErrorType.validation),
  );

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
