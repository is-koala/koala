import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/home/models/job.dart';
import 'package:koala/employee/features/jobs/models/application_readiness.dart';
import 'package:koala/employee/features/jobs/models/job_application.dart';
import 'package:koala/employee/features/jobs/presentation/providers/apply_provider.dart';
import 'package:koala/employee/features/profile/repositories/user_repository.dart';
import 'package:koala/product/utils/command.dart';
import 'package:koala/product/utils/result.dart';

/// Başvuru ekranının durumu ve eylemleri.
///
/// Kullanıcıyı ve başvuruları paylaşılan kaynaklardan okur ama ekrana yalnız
/// **kendi gösterdiği** şey değişince haber verir: kullanıcı kaydı ya da
/// başvuru listesi başka bir sebeple yenilendiğinde (sessiz tazeleme, başka
/// sekmedeki işlem) ekran yeniden kurulmaz.
class ApplyViewModel extends ChangeNotifier {
  ApplyViewModel({
    required this.job,
    required this._users,
    required this._applications,
  }) {
    submit = Command1(_submit);
    _snapshot = _read();
    _users.addListener(_onSourceChanged);
    _applications.addListener(_onSourceChanged);
  }

  final Job job;
  final UserRepository _users;
  final ApplyProvider _applications;

  /// Başvuruyu gönderir; argüman ön yazı (boşsa `null`).
  late final Command1<JobApplication, String?> submit;

  late _ApplySnapshot _snapshot;
  bool _isLoadingUser = false;
  String? _userLoadError;
  bool _disposed = false;
  bool _agreedToTerms = false;

  /// Eksik şartlar `/users/me`'den hesaplanıyor; kullanıcı bilinmeden
  /// bilinmiyor.
  bool get readinessKnown => _snapshot.readinessKnown;

  ApplicationReadiness get readiness => _snapshot.readiness;

  /// Kullanıcı yüklenemediyse sebebi; bilinmiyorken gösterilir.
  String? get userLoadError => _snapshot.userLoadError;

  bool get alreadyApplied => _snapshot.alreadyApplied;

  bool get agreedToTerms => _agreedToTerms;

  /// Kullanıcı bilinmeden gönder kapalı: "eksiği yok" saymak sunucunun
  /// `APPLICANT_IDENTITY_NOT_VERIFIED` reddine yol açar.
  bool get canSubmit =>
      !alreadyApplied && _agreedToTerms && readinessKnown && readiness.isReady;

  String get submitLabel {
    if (alreadyApplied) return 'Zaten Başvurdunuz';
    if (readinessKnown && !readiness.isReady) return 'Önce Eksikleri Tamamla';
    return 'Başvuruyu Gönder';
  }

  void setAgreedToTerms(bool value) {
    if (alreadyApplied || value == _agreedToTerms) return;
    _agreedToTerms = value;
    notifyListeners();
  }

  /// Eksikler başka cihazda değişmiş olabilir; ekran açıldıktan sonra sessizce
  /// tazelenir. Elde kullanıcı varken ekran beklemez.
  void refreshUser() => _loadUser();

  /// Kullanıcı hiç yüklenemediyse *Tekrar dene*.
  void retryUser() => _loadUser();

  /// Kullanıcının yükleniyor/hata durumu ekranın; depo yalnız veriyi tutar.
  Future<void> _loadUser() async {
    _isLoadingUser = true;
    _userLoadError = null;
    _onSourceChanged();
    final result = await _users.load();
    if (_disposed) return;
    _isLoadingUser = false;
    _userLoadError = result.errorOrNull?.message;
    _onSourceChanged();
  }

  Future<Result<JobApplication>> _submit(String? coverLetter) =>
      _applications.applyToJob(job, coverLetter: coverLetter);

  _ApplySnapshot _read() {
    final user = _users.user;
    return _ApplySnapshot(
      readinessKnown: user != null,
      readiness: ApplicationReadiness.of(user),
      userLoadError: user == null && !_isLoadingUser ? _userLoadError : null,
      alreadyApplied: _applications.hasApplied(job.id),
    );
  }

  void _onSourceChanged() {
    final next = _read();
    if (next == _snapshot) return;
    _snapshot = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _users.removeListener(_onSourceChanged);
    _applications.removeListener(_onSourceChanged);
    submit.dispose();
    super.dispose();
  }
}

/// Ekranın paylaşılan kaynaklardan gösterdiği kısım; eşitse bildirim yok.
@immutable
class _ApplySnapshot {
  const _ApplySnapshot({
    required this.readinessKnown,
    required this.readiness,
    required this.userLoadError,
    required this.alreadyApplied,
  });

  final bool readinessKnown;
  final ApplicationReadiness readiness;
  final String? userLoadError;
  final bool alreadyApplied;

  @override
  bool operator ==(Object other) =>
      other is _ApplySnapshot &&
      other.readinessKnown == readinessKnown &&
      listEquals(other.readiness.missing, readiness.missing) &&
      other.userLoadError == userLoadError &&
      other.alreadyApplied == alreadyApplied;

  @override
  int get hashCode => Object.hash(
    readinessKnown,
    Object.hashAll(readiness.missing),
    userLoadError,
    alreadyApplied,
  );
}
