import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/auth/models/current_user.dart';
import 'package:koala/employee/features/auth/models/pending_verification.dart';
import 'package:koala/employee/features/profile/repositories/user_repository.dart';
import 'package:koala/employee/features/settings/models/identity_review.dart';
import 'package:koala/employee/features/settings/repositories/identity_review_repository.dart';
import 'package:koala/product/constants/upload_limits.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// Hesap formundaki metinler; ekranın kontrolcülerinden okunur.
typedef AccountInfoForm = ({
  String firstName,
  String lastName,
  String jobTitle,
  String phoneNumber,
  String email,
  String iban,
  String about,
  String qualifications,
  String interests,
});

/// Hesap bilgileri. Kullanıcı [UserRepository]'de; adres ve kimlik kendi
/// ekranlarında değişip onu yeniliyor. Ekranı rota `CurrentUserGate` ile
/// açtığı için kullanıcı hep yüklü.
class AccountInfoViewModel extends ChangeNotifier {
  AccountInfoViewModel({required this._users, required this._identityReview}) {
    _users.addListener(notifyListeners);
    _identityReview.addListener(notifyListeners);
  }

  final UserRepository _users;
  final IdentityReviewRepository _identityReview;

  CurrentUser get user => _users.requireUser;

  /// Kayıt ya da fotoğraf yüklemesi sürüyor.
  bool get isSaving => _isSaving;
  bool _isSaving = false;
  bool _disposed = false;

  IdentityReview? get identityReview => _identityReview.review;

  /// Kimliği doğrulanmış kullanıcının adı çipten geliyor ve sunucu değişikliği
  /// reddediyor (#151).
  bool get canEditName => !user.identityVerified;

  bool get showsWorkerFields => !user.isEmployer;

  /// Sunucu WebP'yi okuyamıyor; galeriden gelen başka biçim istek atılmadan
  /// reddedilir. Sunucu yine de `STORAGE_UNSUPPORTED_TYPE` derse aynı mesaj
  /// gösterilir.
  Future<Result<void>> uploadProfilePicture(String path) async {
    if (!UploadLimits.hasAllowedImageExtension(path)) {
      return const Result.failure(_unsupportedImage);
    }
    final result = await _whileSaving(() => _users.uploadProfilePicture(path));
    if (result case Failure(:final error)
        when error.errorCode == 'STORAGE_UNSUPPORTED_TYPE') {
      return const Result.failure(_unsupportedImage);
    }
    return result;
  }

  static const _unsupportedImage = ApiException(
    message: 'Yalnızca PNG veya JPG yükleyebilirsiniz',
    type: ApiErrorType.validation,
    errorCode: 'STORAGE_UNSUPPORTED_TYPE',
  );

  /// Değişen alanları kaydeder. Başarıda doğrulama bekleyen e-posta/telefon
  /// listesi döner; boşsa her şey yazıldı.
  Future<Result<List<PendingVerification>>> save(AccountInfoForm form) async {
    // Taban güncel kullanıcı: doğrulamadan sonra tazelenen değer, yoksa ikinci
    // kaydetme e-postayı boşuna yeniden gönderirdi.
    final user = this.user;
    final worker = showsWorkerFields;

    // `PATCH` kısmi: değişmeyen alan gönderilmez, yoksa kimliği doğrulanmış
    // kullanıcı ad alanı yüzünden hata alırdı. Çalışan alanlarının gövdeye
    // girip girmemesi role bağlı.
    // Boş IBAN gönderilmez: kayıtlı IBAN maskeli olduğu için karşılaştırma
    // yapılamıyor, boş metin kayıtlıyı bozardı.
    final iban = worker ? form.iban.trim() : '';
    return _whileSaving(
      () => _users.updateProfile(
        firstName: canEditName
            ? _changed(form.firstName, user.firstName)
            : null,
        lastName: canEditName ? _changed(form.lastName, user.lastName) : null,
        about: worker ? _changed(form.about, user.about) : null,
        jobTitle: worker ? _changed(form.jobTitle, user.jobTitle) : null,
        qualifications: worker
            ? _changed(form.qualifications, user.qualifications)
            : null,
        interests: worker ? _changed(form.interests, user.interests) : null,
        phoneNumber: _changed(form.phoneNumber, user.phoneNumber),
        // E-posta ve telefon hemen yazılmıyor; sunucu kod gönderip bekliyor.
        email: _changed(form.email, user.email),
        iban: iban.isEmpty ? null : iban,
      ),
    );
  }

  Future<T> _whileSaving<T>(Future<T> Function() action) async {
    _set(() => _isSaving = true);
    try {
      return await action();
    } finally {
      _set(() => _isSaving = false);
    }
  }

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  static String? _changed(String value, String? current) {
    final trimmed = value.trim();
    return trimmed == (current ?? '') ? null : trimmed;
  }

  @override
  void dispose() {
    _disposed = true;
    _users.removeListener(notifyListeners);
    _identityReview.removeListener(notifyListeners);
    super.dispose();
  }
}
