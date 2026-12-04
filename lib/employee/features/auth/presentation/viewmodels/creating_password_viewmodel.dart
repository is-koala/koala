import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:koala/employee/features/auth/models/agreement_version.dart';
import 'package:koala/employee/features/auth/models/consent_decision.dart';
import 'package:koala/employee/features/auth/presentation/registration_routes.dart';
import 'package:koala/employee/features/auth/services/auth_service.dart';
import 'package:koala/employee/features/auth/services/legal_service.dart';
import 'package:koala/product/constants/password_rule.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/network/session_manager.dart';
import 'package:koala/product/utils/result.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kaydın son adımı: e-postadaki [_token] doğrulanır, sözleşmeler onaylanır,
/// şifre konur.
class CreatingPasswordViewModel extends ChangeNotifier {
  CreatingPasswordViewModel({
    this._token,
    AuthService? authService,
    LegalService? legalService,
  }) : _authService = authService ?? AuthService(),
       _legalService = legalService ?? LegalService() {
    unawaited(bootstrap());
  }

  final String? _token;
  final AuthService _authService;
  final LegalService _legalService;
  bool _disposed = false;

  /// İşveren şifreden sonra şirket bilgilerine gider. Kaynak token yanıtı;
  /// yoksa kayıt tipi ekranının yerel bayrağı.
  bool _isBusiness = false;
  bool get isBusiness => _isBusiness;

  bool _isPreparing = true;
  bool get isPreparing => _isPreparing;

  String? _preparationError;
  String? get preparationError => _preparationError;

  List<AgreementVersion> _agreements = const [];
  List<AgreementVersion> get agreements => _agreements;

  final Map<String, bool> _consents = {};

  String? _setPasswordToken;

  bool _isSubmitting = false;
  bool get isSubmitting => _isSubmitting;

  bool isConsentGranted(String agreementId) => _consents[agreementId] ?? false;

  /// Backend eksik onayla kaydı reddediyor.
  bool get areMandatoryConsentsGranted => _agreements
      .where((agreement) => agreement.mandatory)
      .every((agreement) => _consents[agreement.id] == true);

  bool get canSubmit =>
      _setPasswordToken != null && areMandatoryConsentsGranted;

  /// Başarıdan sonra açılacak yol: işveren bireysel ya da şirket yolunu seçer.
  String get _destination =>
      _isBusiness ? RegistrationRoutes.employerType : '/explore';

  /// Token doğrulama ve sözleşmeler paralel; ikisi de zorunlu.
  Future<void> bootstrap() async {
    _set(() {
      _isPreparing = true;
      _preparationError = null;
    });

    await Future.wait([_resolveToken(), _loadAgreements()]);

    _set(() => _isPreparing = false);
  }

  Future<void> _resolveToken() async {
    final token = _token;

    if (token == null) {
      final prefs = await SharedPreferences.getInstance();
      _isBusiness = prefs.getBool('isBusiness') ?? false;
      _preparationError =
          'Doğrulama bağlantısı bulunamadı. Lütfen e-postandaki linke tıkla.';
      return;
    }

    try {
      final verification = await _authService.verifyRegistrationToken(token);
      _setPasswordToken = verification.setPasswordToken;
      _isBusiness = verification.isEmployer;
    } on ApiException catch (error) {
      _preparationError = error.message;
    }
  }

  /// Alınamazsa kayıt tamamlanamaz: zorunlu onaylar bilinmiyor.
  Future<void> _loadAgreements() async {
    try {
      final current = await _legalService.fetchCurrentAgreements();
      _agreements = current;
      _consents
        ..clear()
        ..addEntries(current.map((agreement) => MapEntry(agreement.id, false)));
    } on ApiException catch (error) {
      _preparationError ??= error.message;
    }
  }

  void toggleConsent(String agreementId, bool isGranted) {
    _set(() => _consents[agreementId] = isGranted);
  }

  /// Başarıda açılacak yol; gönderim sürüyorsa `null`.
  Future<Result<String>?> submit({
    required String password,
    required String confirmation,
  }) async {
    if (_isSubmitting) return null;

    if (!PasswordRule.isSatisfiedBy(password)) {
      return _invalid('Lütfen güçlü bir şifre oluşturun');
    }
    if (password.isEmpty || password != confirmation) {
      return _invalid('Şifreler eşleşmiyor');
    }

    final setPasswordToken = _setPasswordToken;
    if (setPasswordToken == null) {
      return _invalid(
        'Doğrulama bağlantısı geçersiz. Lütfen kaydı yeniden başlat.',
      );
    }

    _set(() => _isSubmitting = true);
    try {
      await _authService.completeRegistration(
        setPasswordToken: setPasswordToken,
        password: password,
        isEmployer: _isBusiness,
        consents: [
          for (final entry in _consents.entries)
            ConsentDecision(
              agreementVersionId: entry.key,
              granted: entry.value,
            ),
        ],
      );
      return Result.ok(_destination);
    } on ApiException catch (error) {
      // Kayıt ilk çağrıda tamamlanmış olabilir (ikinci `404`); oturum açıksa
      // hesap oluşmuştur, hata göstermek başarıyı başarısız gösterir.
      if (SessionManager().isLoggedIn) return Result.ok(_destination);
      return Result.failure(error);
    } finally {
      _set(() => _isSubmitting = false);
    }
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
