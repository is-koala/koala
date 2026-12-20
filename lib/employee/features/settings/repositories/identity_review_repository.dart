import 'package:flutter/foundation.dart';
import 'package:koala/employee/features/settings/models/identity_review.dart';
import 'package:koala/employee/features/settings/services/identity_document_service.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// Son kimlik incelemesi, uygulama boyunca. `/users/me` bunu taşımadığı için
/// ayrı uçtan; açılışta çekilir, gönderimde yanıtla güncellenir. Yükleniyor/
/// hata durumu ekranındır.
class IdentityReviewRepository extends ChangeNotifier {
  IdentityReviewRepository({IdentityDocumentService? service})
    : _service = service ?? IdentityDocumentService();

  final IdentityDocumentService _service;

  IdentityReview? _review;
  bool _hasLoaded = false;

  /// İkinci [load] bunu bekler: karar bitmemiş okumanın eski değerine değil
  /// yanıtın kendisine dayanmalı.
  Future<Result<IdentityReview?>>? _inFlight;

  /// Çıkıştan sonra dönen istekler yeni oturuma yazmasın.
  int _generation = 0;

  /// Yükleme yoksa ya da okunmadıysa `null`; [hasLoaded] ayırır.
  IdentityReview? get review => _review;

  /// `false` iken `null` "bilinmiyor" demek.
  bool get hasLoaded => _hasLoaded;

  IdentityStatus statusFor({required bool identityVerified}) {
    return IdentityStatus.resolve(
      identityVerified: identityVerified,
      review: _review,
    );
  }

  /// Hatada eldeki kayıt korunur: bayat durum hiç durumdan iyi.
  Future<Result<IdentityReview?>> load() {
    final pending = _inFlight;
    if (pending != null) return pending;

    late final Future<Result<IdentityReview?>> request;
    request = _load().whenComplete(() {
      if (identical(_inFlight, request)) _inFlight = null;
    });
    return _inFlight = request;
  }

  Future<Result<IdentityReview?>> _load() async {
    final generation = _generation;
    final result = await Result.guard(_service.fetchCurrent);
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    if (result case Ok(value: final review)) {
      _review = review;
      _hasLoaded = true;
      notifyListeners();
    }
    return result;
  }

  /// `POST` açılan incelemeyi döndürüyor; ikinci okuma yok.
  void apply(IdentityReview review) {
    _review = review;
    _hasLoaded = true;
    notifyListeners();
  }

  void clear() {
    _generation++;
    _review = null;
    _hasLoaded = false;
    _inFlight = null;
    notifyListeners();
  }
}
