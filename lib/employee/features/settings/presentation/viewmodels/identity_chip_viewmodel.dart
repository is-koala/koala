import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/auth/services/user_service.dart';
import 'package:koala/employee/features/settings/models/chip_read_failure.dart';
import 'package:koala/employee/features/settings/models/identity_chip_result.dart';
import 'package:koala/employee/features/settings/models/mrz_key.dart';
import 'package:koala/employee/features/settings/services/chip_reader.dart';
import 'package:koala/employee/features/settings/services/device_mrz_camera_session.dart';
import 'package:koala/employee/features/settings/services/mrz_camera_session.dart';
import 'package:koala/product/network/api_exception.dart';

enum IdentityChipStage { intro, manual, scanning, reading, failure }

/// Çip okuma akışı. Sıra kasıtlı: **önce tek kullanımlık sayı**, sonra MRZ,
/// sonra çip; imzalanacak şey sayı. Okuma başarıyla biterse metot
/// [IdentityChipResult] döndürür, ekran onunla kapanır.
class IdentityChipViewModel extends ChangeNotifier {
  IdentityChipViewModel({
    UserService? userService,
    ChipReader? chipReader,
    this._mrzCamera,
  }) : _userService = userService ?? UserService(),
       _reader = chipReader ?? ChipReader() {
    unawaited(_prepare());
  }

  final UserService _userService;
  final ChipReader _reader;
  final MrzCameraSession? _mrzCamera;
  MrzCameraSession? _liveCamera;
  bool _disposed = false;

  static const int earliestYear = 1920;

  /// Kart en çok on yıllık; seçiciyi daha ileri açmak yanlış seçime davet.
  static const int expiryHorizonYears = 15;

  IdentityChipStage _stage = IdentityChipStage.intro;
  IdentityChipStage get stage => _stage;

  /// Kart okunmadan **önce** alınır; çipe imzalatılacak şey bu.
  String? _challenge;

  bool _isPreparing = true;
  bool get isPreparing => _isPreparing;

  DateTime? _birthDate;
  DateTime? get birthDate => _birthDate;

  DateTime? _expiryDate;
  DateTime? get expiryDate => _expiryDate;

  ChipReadFailure? _failure;
  ChipReadFailure? get failure => _failure;

  ChipReadStep? _readStep;
  ChipReadStep? get readStep => _readStep;

  MrzCameraSession get liveCamera =>
      _liveCamera ??= _mrzCamera ?? DeviceMrzCameraSession();

  IdentityChipStage _retryStage = IdentityChipStage.intro;

  /// Elle girişte seri numarası ekranın kontrolcüsünde; tarihler burada.
  bool canReadManually(String documentNumber) =>
      documentNumber.trim().isNotEmpty &&
      _birthDate != null &&
      _expiryDate != null;

  /// NFC yoksa sunucudan boşuna sayı istenmez: tek kullanımlık ve on dakikalık.
  Future<void> _prepare() async {
    final availability = await _reader.availability();
    if (_disposed) return;

    switch (availability) {
      case NfcAvailability.unsupported:
        _fail(ChipReadFailure.nfcUnsupported);
        return;
      case NfcAvailability.disabled:
        _fail(ChipReadFailure.nfcDisabled);
        return;
      case NfcAvailability.available:
        break;
    }

    try {
      final issued = await _userService.startIdentityChallenge();
      _set(() {
        _challenge = issued;
        _isPreparing = false;
      });
    } on ApiException {
      if (_disposed) return;
      _fail(ChipReadFailure.challengeUnavailable);
    }
  }

  void scanAndRead() {
    _retryStage = IdentityChipStage.intro;
    _set(() => _stage = IdentityChipStage.scanning);
  }

  Future<IdentityChipResult?> readLiveKey(MrzKey key) {
    // Kapatılmış kamera sonraki denemede kullanılmasın.
    _liveCamera = null;
    return _read(key);
  }

  void onLiveMrzFailure(ChipReadFailure reason) {
    _liveCamera = null;
    _fail(reason);
  }

  Future<IdentityChipResult?> readManually(String documentNumber) {
    _retryStage = IdentityChipStage.manual;

    return _read(
      MrzKey.manual(
        documentNumber: documentNumber,
        birthDate: _birthDate!,
        expiryDate: _expiryDate!,
      ),
    );
  }

  Future<IdentityChipResult?> _read(MrzKey key) async {
    final issued = _challenge;
    if (issued == null) {
      _fail(ChipReadFailure.challengeUnavailable);
      return null;
    }

    _set(() {
      _stage = IdentityChipStage.reading;
      _readStep = ChipReadStep.waitingForCard;
    });

    try {
      final evidence = await _reader.read(
        key: key,
        challenge: issued,
        onStep: (step) => _set(() => _readStep = step),
      );
      if (_disposed) return null;

      // DG1 kimlik bilgisi vermiyorsa sonuç yok: sunucu da reddederdi.
      final result = IdentityChipResult.parse(evidence);
      if (result == null) _fail(ChipReadFailure.holderUnreadable);
      return result;
    } on ChipReadException catch (error) {
      if (!_disposed) _fail(error.reason);
      return null;
    }
  }

  void _fail(ChipReadFailure reason) {
    _set(() {
      _failure = reason;
      _stage = IdentityChipStage.failure;
      _isPreparing = false;
      _readStep = null;
    });
  }

  void retry() {
    _set(() {
      _failure = null;
      _stage = _retryStage;
      // NFC açılıp dönüldüyse sayı alınmamış olabilir; hazırlık baştan.
      if (_challenge == null) _isPreparing = true;
    });

    if (_challenge == null) unawaited(_prepare());
  }

  void openManualEntry() {
    _liveCamera = null;
    _set(() {
      _failure = null;
      _stage = IdentityChipStage.manual;
    });
  }

  void setBirthDate(DateTime value) => _set(() => _birthDate = value);

  void setExpiryDate(DateTime value) => _set(() => _expiryDate = value);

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
