import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/auth/models/pending_verification.dart';
import 'package:koala/employee/features/auth/services/verification_service.dart';
import 'package:koala/employee/features/profile/repositories/user_repository.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// Kodun yeniden gönderilme sonucu.
enum ResendOutcome {
  /// Yeni kod gitti.
  sent,

  /// Değer bu arada başka yerde doğrulanıp uygulanmış.
  alreadyVerified,

  failed,
}

/// E-posta / telefon değişikliğinin 6 haneli kodu; onaylanana kadar eski değer
/// geçerli. Kodun süresi ve yeniden gönderme soğuması saniyede bir sayılır.
class VerificationCodeViewModel extends ChangeNotifier {
  VerificationCodeViewModel({
    required PendingVerification verification,
    required this._users,
    VerificationService? verificationService,
    DateTime Function()? now,
  }) : _verification = verification,
       _verificationService = verificationService ?? VerificationService(),
       _now = now ?? DateTime.now {
    _codeDeadline = _deadlineFor(verification);
    // Kod yeni gönderilmiş olduğu için soğuma şimdi başlıyor.
    _startTicker();
  }

  static const int codeLength = 6;

  /// Eski sunucu son kullanma anını döndürmezse.
  static const Duration codeLifetime = Duration(minutes: 15);

  /// Düğme `PATCH`'i tekrarlıyor; arka arkaya basmak art arda SMS gönderirdi.
  static const Duration resendCooldown = Duration(seconds: 60);

  final UserRepository _users;
  final VerificationService _verificationService;
  final DateTime Function() _now;

  /// Tekrar gönderim yeni kayıt ürettiği için ilk kayıt değil bu.
  PendingVerification _verification;
  late DateTime _codeDeadline;
  int _resendSecondsLeft = resendCooldown.inSeconds;
  bool _isConfirming = false;

  /// Soğuma istek dönünce kuruluyor; bu bayrak olmadan ikinci dokunuş ikinci
  /// SMS gönderirdi.
  bool _isResending = false;
  Timer? _ticker;
  bool _disposed = false;

  PendingVerification get verification => _verification;

  bool get isConfirming => _isConfirming;

  int get resendCooldownSeconds => _resendSecondsLeft;

  bool get canResend =>
      !_isConfirming && !_isResending && _resendSecondsLeft == 0;

  int get _codeSecondsLeft {
    final microseconds = _codeDeadline.difference(_now()).inMicroseconds;
    if (microseconds <= 0) return 0;
    return (microseconds + Duration.microsecondsPerSecond - 1) ~/
        Duration.microsecondsPerSecond;
  }

  bool get hasTimeLeft => _codeSecondsLeft > 0;

  String get remainingLabel {
    final minutes = (_codeSecondsLeft ~/ 60).toString().padLeft(2, '0');
    final seconds = (_codeSecondsLeft % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  DateTime _deadlineFor(PendingVerification value) =>
      value.expiresAt ?? _now().add(codeLifetime);

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_disposed) return;
      if (_resendSecondsLeft > 0) _resendSecondsLeft--;
      notifyListeners();
      if (_codeSecondsLeft == 0 && _resendSecondsLeft == 0) timer.cancel();
    });
  }

  /// Kodu onaylar ve profili tazeler. Biçim hatası `validation`; başkasının
  /// ya da olmayan kayıt `forbidden`/`notFound` döner.
  Future<Result<void>> confirm(String code) async {
    final token = code.trim();
    if (token.length != codeLength) {
      return const Result.failure(
        ApiException(
          message: 'Doğrulama kodu $codeLength haneli olmalı.',
          type: ApiErrorType.validation,
        ),
      );
    }

    _set(() => _isConfirming = true);
    try {
      final result = await Result.guard(
        () => _verificationService.confirm(_verification.id, token),
      );
      if (result is Ok && !_disposed) await _users.load();
      return result;
    } finally {
      _set(() => _isConfirming = false);
    }
  }

  /// Kodu yeniden göndertir: aynı değerle `PATCH` yeni kod üretir. Dönen yeni
  /// kimlik eskisinin yerine geçer. Hatada mesaj da döner; başka gönderim
  /// sürerken `null`.
  Future<(ResendOutcome, String?)?> resend() async {
    if (_isResending) return null;

    final target = _verification.sentTo;
    if (target == null || target.isEmpty) {
      return (ResendOutcome.failed, 'Kod yeniden gönderilemedi.');
    }

    _set(() => _isResending = true);
    try {
      final result = await _users.updateProfile(
        email: _verification.isEmail ? target : null,
        phoneNumber: _verification.isEmail ? null : target,
      );
      final List<PendingVerification> pending;
      switch (result) {
        case Ok(:final value):
          pending = value;
        case Failure(:final error):
          // Hatada da kuruluyor: zaman aşımına uğrayan `PATCH` sunucuda
          // işlenmiş ve SMS gitmiş olabilir.
          _armResendCooldown();
          return (ResendOutcome.failed, error.message);
      }

      final refreshed = pending.where(
        (item) => item.type == _verification.type,
      );
      if (refreshed.isEmpty) return (ResendOutcome.alreadyVerified, null);

      _verification = refreshed.first;
      _codeDeadline = _deadlineFor(_verification);
      _armResendCooldown();
      return (ResendOutcome.sent, null);
    } finally {
      _set(() => _isResending = false);
    }
  }

  /// Sayaç sıfırda kendini durdurduğu için yeniden başlatılmalı.
  void _armResendCooldown() {
    if (_disposed) return;
    _resendSecondsLeft = resendCooldown.inSeconds;
    notifyListeners();
    _startTicker();
  }

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    super.dispose();
  }
}
