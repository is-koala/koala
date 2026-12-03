import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/auth/models/current_user.dart';
import 'package:koala/employee/features/auth/models/pending_verification.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/employee/features/settings/models/identity_review.dart';
import 'package:koala/employee/features/settings/presentation/providers/identity_review_provider.dart';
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

/// Hesap bilgileri. Kullanıcı [UserProvider]'da; adres ve kimlik kendi
/// ekranlarında değişip onu yeniliyor. Ekranı rota `CurrentUserGate` ile
/// açtığı için kullanıcı hep yüklü.
class AccountInfoViewModel extends ChangeNotifier {
  AccountInfoViewModel({required this._users, required this._identityReview}) {
    _users.addListener(notifyListeners);
    _identityReview.addListener(notifyListeners);
  }

  final UserProvider _users;
  final IdentityReviewProvider _identityReview;

  CurrentUser get user => _users.requireUser;

  bool get isSaving => _users.isLoading;

  IdentityReview? get identityReview => _identityReview.review;

  /// Kimliği doğrulanmış kullanıcının adı çipten geliyor ve sunucu değişikliği
  /// reddediyor (#151).
  bool get canEditName => !user.identityVerified;

  bool get showsWorkerFields => !user.isEmployer;

  Future<Result<void>> uploadProfilePicture(String path) =>
      _users.uploadProfilePicture(path);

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
    final pending = await _users.updateProfile(
      firstName: canEditName ? _changed(form.firstName, user.firstName) : null,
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
    );

    if (pending == null) {
      // Başka hesaptaki e-posta reddediliyor; belge `409` dese de gerçekte
      // `400` döndüğü için koda bakılmıyor, Türkçe mesaj gösteriliyor.
      return Result.failure(
        ApiException(
          message: _users.errorMessage ?? 'Profil güncellenemedi.',
          type: ApiErrorType.unknown,
        ),
      );
    }
    return Result.ok(pending);
  }

  static String? _changed(String value, String? current) {
    final trimmed = value.trim();
    return trimmed == (current ?? '') ? null : trimmed;
  }

  @override
  void dispose() {
    _users.removeListener(notifyListeners);
    _identityReview.removeListener(notifyListeners);
    super.dispose();
  }
}
