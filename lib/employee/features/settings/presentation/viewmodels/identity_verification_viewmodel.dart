import 'package:flutter/foundation.dart';
import 'package:koala/employee/features/auth/models/current_user.dart';
import 'package:koala/employee/features/auth/services/user_service.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/employee/features/settings/models/identity_chip_result.dart';
import 'package:koala/employee/features/settings/models/identity_declaration.dart';
import 'package:koala/employee/features/settings/models/identity_error.dart';
import 'package:koala/employee/features/settings/models/identity_review.dart';
import 'package:koala/employee/features/settings/presentation/providers/identity_review_provider.dart';
import 'package:koala/employee/features/settings/services/chip_reader.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// Kimlik doğrulamanın giriş ekranı; başvurunun ilk şartı.
///
/// Çip okunduğunda beş alan kanıttan türer ve salt okunur; elle düzenlemeye
/// dönüş yalnız "Okumayı Kaldır" ya da `IDENTITY_CHALLENGE_INVALID` ile (#136).
class IdentityVerificationViewModel extends ChangeNotifier {
  IdentityVerificationViewModel({
    required this._users,
    required this._identityReview,
    UserService? userService,
    ChipReader? chipReader,
  }) : _userService = userService ?? UserService(),
       _chipReader = chipReader ?? ChipReader();

  final UserProvider _users;
  final IdentityReviewProvider _identityReview;
  final UserService _userService;
  final ChipReader _chipReader;
  bool _disposed = false;

  /// Kayıttaki ad çoğu kullanıcıda kimliktekiyle aynı; form bununla dolar.
  CurrentUser get user => _users.requireUser;

  bool _isSubmitting = false;
  bool get isSubmitting => _isSubmitting;

  /// `false` iken karar bekleniyor ya da fotoğraf akışı açık.
  bool _isReady = false;
  bool get isReady => _isReady;

  /// Fotoğraf kartı uyarı olarak çizilir.
  bool _chipFailed = false;
  bool get chipFailed => _chipFailed;

  /// Çip kanıtı ve sahibi; `null` ise beyan formu. Beş alan ayrıca saklanmıyor:
  /// `chip = null` ikisini birden bırakır, ayrışamaz.
  IdentityChipResult? _chip;
  IdentityChipResult? get chip => _chip;

  IdentityReview? get rejectedReview {
    final review = _identityReview.review;
    return (review?.isRejected ?? false) ? review : null;
  }

  /// Gösterilen ve gönderilen beyan, **tek kaynak**: çip varsa
  /// [ChipDeclaration], yoksa ekranın formundan gelen [manual].
  IdentityDeclaration declaration(ManualDeclaration manual) {
    return switch (_chip) {
      null => manual,
      final read => ChipDeclaration(read),
    };
  }

  /// Yolu seçer; `true` dönerse ekran doğrudan fotoğraf akışını açar ve akış
  /// kapanınca aynı sonuçla kapanır. Bekleyen/onaylı inceleme, doğrulanmış
  /// kullanıcı, iOS ya da NFC yok bu yola gider. **Reddedilen** inceleme çip
  /// yolunu kapatmaz. Durum okunamazsa "yok" sayılır, form açılır.
  Future<bool> enter() async {
    await _identityReview.load(silent: true);
    if (_disposed) return false;

    final review = _identityReview.review;
    final reviewSettled =
        review != null && (review.isPending || review.isApproved);
    final chipPossible = await _chipPossible();
    if (_disposed) return false;

    if (reviewSettled || user.identityVerified || !chipPossible) return true;

    _set(() => _isReady = true);
    return false;
  }

  /// iOS'ta hayır (NFC yetkisi bu sürümde yok); Android'de donanım yoksa hayır,
  /// kapalıysa evet.
  Future<bool> _chipPossible() async {
    if (defaultTargetPlatform == TargetPlatform.iOS) return false;
    final availability = await _chipReader.availability();
    return availability != NfcAvailability.unsupported;
  }

  /// Fotoğraf akışından dönüşte bu ekran da kapanmalı mı: akış `true` ile
  /// kapandıysa ya da bekleyen inceleme varsa. Hiçbir şey yapılmadıysa form
  /// kalır.
  bool closesAfterPhotos(bool? result) =>
      result == true || (_identityReview.review?.isPending ?? false);

  void useChip(IdentityChipResult read) {
    _set(() {
      _chip = read;
      _chipFailed = false;
    });
  }

  /// Okumayı bırakır: kanıt ve beş alan **tek geçişte** gider. Kullanıcının
  /// "Okumayı Kaldır"ı ve `IDENTITY_CHALLENGE_INVALID` aynı yoldan geçer;
  /// geçersiz kanıtın türevleri kilitli beyan gibi kalmasın.
  void removeChip() => _set(() => _chip = null);

  /// Beyanı gönderir. Doğum tarihi yoksa ya da gönderim sürüyorsa `null`.
  /// Hatada mesaj, tanınan `IDENTITY_*` kodunda bizim karşılık, tanınmayanda
  /// sunucununki.
  Future<Result<void>?> submit(IdentityDeclaration declaration) async {
    final birthDate = declaration.birthDate;
    if (birthDate == null || _isSubmitting) return null;

    _set(() => _isSubmitting = true);

    try {
      await _userService.verifyIdentity(
        firstName: declaration.firstName,
        lastName: declaration.lastName,
        birthDate: birthDate,
        tcIdentityNumber: declaration.tcIdentityNumber,
        tcDocumentNumber: declaration.tcDocumentNumber,
        evidence: declaration.evidence,
      );
      // Başvuru kapısı `/users/me`'ye bakıyor; tazelenmeden dönülmemeli.
      await _users.load(silent: true);
      return const Result.ok(null);
    } on ApiException catch (error) {
      return Result.failure(_failed(error));
    } finally {
      _set(() => _isSubmitting = false);
    }
  }

  /// Her hatada fotoğraf kartı uyarı olur ki aynı okuma döngüye girmesin.
  ApiException _failed(ApiException error) {
    final known = IdentityError.fromErrorCode(error.errorCode);
    _set(() {
      _chipFailed = true;
      // Süresi dolmuş sayıyla kanıt bütünüyle geçersiz ve baştan okunmalı;
      // kullanıcı eylemi olmayan tek dönüş yolu, [removeChip] ile aynı geçiş.
      // Yalnız bu kodda: imza ya da makam hatası kanıtı geçersiz kılmıyor.
      if (known?.needsFreshChallenge ?? false) _chip = null;
    });
    if (known == null) return error;

    return ApiException(
      message: known.message,
      type: error.type,
      statusCode: error.statusCode,
      errorCode: error.errorCode,
      fieldErrors: error.fieldErrors,
      cause: error.cause,
    );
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
