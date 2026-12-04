import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/company_detail/models/company.dart';
import 'package:koala/product/models/gallery_image.dart';
import 'package:koala/business/features/home/models/employer_stats.dart';
import 'package:koala/business/features/home/services/b_company_service.dart';
import 'package:koala/employee/features/company_detail/services/company_service.dart';
import 'package:koala/employee/features/auth/models/current_user.dart';
import 'package:koala/product/constants/upload_limits.dart';
import 'package:koala/product/models/confirmed_address.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// Şirket ve istatistik yüklemesinin sonucu; ikisi ayrı düşebilir, sayıların
/// gelmemesi profili gizlememeli.
typedef BCompanyLoad = ({ApiException? companyError, ApiException? statsError});

/// İşverenin şirketi ve özet sayıları; profil, ayarlar ve firma bilgileri aynı
/// kaydı okuyor. Kimlikleri çağıran veriyor ki depolar birbirine bağlanmasın.
/// Yükleniyor/hata durumu ekranındır.
class BCompanyRepository extends ChangeNotifier {
  BCompanyRepository({BCompanyService? service, CompanyService? companyService})
    : _service = service ?? BCompanyService(),
      _companyService = companyService ?? CompanyService();

  final BCompanyService _service;

  final CompanyService _companyService;

  Company? _company;
  EmployerStats? _stats;

  /// Oturum değişince eldeki veri geçersiz olsun; yalnız iki istek de
  /// başarılıysa yazılır, düşen yarı bir sonraki açılışta yeniden denenir.
  String? _loadedKey;
  Future<BCompanyLoad>? _loading;

  /// Çıkıştan sonra dönen istekler yeni oturuma yazmasın.
  int _generation = 0;

  static const BCompanyLoad _loaded = (companyError: null, statsError: null);

  /// Bireysel işverende `null`; hata değil.
  Company? get company => _company;

  EmployerStats? get stats => _stats;

  bool get hasLoaded => _loadedKey != null;

  /// [companyId] `null` ise yalnız istatistikler. [isApproved] `/users/me`'den,
  /// çünkü `CompanyDto` onay bilgisini döndürmüyor. Süren yükleme varsa onu
  /// bekler.
  Future<BCompanyLoad> load({
    required String userId,
    String? companyId,
    bool isApproved = false,
    bool force = false,
  }) {
    final key = '$userId|$companyId';
    if (!force && _loadedKey == key) return Future.value(_loaded);
    final pending = _loading;
    if (pending != null) return pending;

    late final Future<BCompanyLoad> loading;
    loading = _fetch(key, userId, companyId, isApproved).whenComplete(() {
      if (identical(_loading, loading)) _loading = null;
    });
    return _loading = loading;
  }

  Future<BCompanyLoad> _fetch(
    String key,
    String userId,
    String? companyId,
    bool isApproved,
  ) async {
    final generation = _generation;
    // Paralel: biri düşerse öteki yine gelir.
    final (company, stats) = await (
      companyId == null
          ? Future.value(const Result<Company?>.ok(null))
          : Result.guard<Company?>(
              () => _companyService.fetchCompany(companyId),
            ),
      Result.guard(() => _service.fetchEmployerStats(userId)),
    ).wait;
    if (generation != _generation) {
      return (
        companyError: ApiException.sessionChanged,
        statsError: ApiException.sessionChanged,
      );
    }

    _company = company.valueOrNull?.copyWith(isApproved: isApproved);
    _stats = stats.valueOrNull;
    final outcome = (
      companyError: company.errorOrNull,
      statsError: stats.errorOrNull,
    );
    _loadedKey = outcome == _loaded ? key : null;
    notifyListeners();
    return outcome;
  }

  Future<BCompanyLoad> loadFor(CurrentUser user, {bool force = false}) {
    final membership = user.primaryCompany;

    return load(
      userId: user.id,
      companyId: membership?.companyId,
      isApproved: membership?.approved ?? false,
      force: force,
    );
  }

  /// Firma bilgilerini günceller (adres [updateAddress] ile ayrı).
  Future<Result<void>> updateCompany({
    String? name,
    String? email,
    String? phoneNumber,
    String? website,
    String? description,
  }) async {
    final current = _company;
    if (current == null) return const Result.failure(_noCompany);

    return _replaceCompany(
      () => _service.updateCompany(
        current.id,
        name: name,
        email: email,
        phoneNumber: phoneNumber,
        website: website,
        description: description,
      ),
    );
  }

  /// Şirket adresini değiştirir. `bool` değil `ApiException` fırlatır: harita
  /// ekranı açık kalıp mesajı gösterir ve kullanıcı yeniden dener.
  Future<void> updateAddress(ConfirmedAddress address) async {
    final current = _company;
    if (current == null) {
      throw StateError('Şirket yüklenmeden adres güncellenemez');
    }

    final generation = _generation;
    final updated = await _service.updateCompany(
      current.id,
      address: address.toWrite(),
    );
    if (generation != _generation || _company?.id != current.id) return;

    _company = updated.copyWith(
      isApproved: updated.isApproved || current.isApproved,
    );
    notifyListeners();
  }

  Future<Result<void>> updateLogo(String filePath) {
    final current = _company;
    if (current == null) return Future.value(const Result.failure(_noCompany));

    return _replaceCompany(() => _service.updateLogo(current.id, filePath));
  }

  Future<Result<void>> removeLogo() {
    final current = _company;
    if (current == null) return Future.value(const Result.failure(_noCompany));

    return _replaceCompany(() => _service.removeLogo(current.id));
  }

  // ----------------------------------------------------------------- Galeri

  /// Galeri şirketin içinde duruyor; iki kopya tutmak ayrışmaya kapı açardı.
  List<GalleryImage> get galleryImages => _company?.images ?? const [];

  /// Sınırda düğme kapanır, kullanıcı `409` almasın.
  bool get canAddGalleryImage =>
      _company != null && galleryImages.length < UploadLimits.maxGalleryImages;

  /// Uzantı ve boyut denetimi çağıranda.
  Future<Result<void>> addGalleryImage(String filePath) {
    return _replaceGallery(
      (companyId) => _service.addCompanyImage(companyId, filePath),
    );
  }

  /// [images] galerinin **tamamı** olmalı.
  Future<Result<void>> replaceGallery(List<GalleryImage> images) {
    return _replaceGallery(
      (companyId) => _service.replaceCompanyGallery(companyId, images),
    );
  }

  Future<Result<void>> removeGalleryImage(String imageId) {
    return _replaceGallery(
      (companyId) => _service.removeCompanyImage(companyId, imageId),
    );
  }

  /// Yanıt `List<GalleryImageDto>` olduğu için yalnız galeri değişiyor.
  Future<Result<void>> _replaceGallery(
    Future<List<GalleryImage>> Function(String companyId) call,
  ) {
    return _write((current) async {
      final images = await call(current.id);
      return current.copyWith(images: images);
    });
  }

  /// Onay bilgisi yanıtlarda gelmeyebiliyor; eldeki korunur.
  Future<Result<void>> _replaceCompany(Future<Company> Function() call) {
    return _write((current) async {
      final updated = await call();
      return updated.copyWith(
        isApproved: updated.isApproved || current.isApproved,
      );
    });
  }

  Future<Result<void>> _write(
    Future<Company> Function(Company current) call,
  ) async {
    final current = _company;
    if (current == null) return const Result.failure(_noCompany);

    final generation = _generation;
    final result = await Result.guard(() => call(current));
    if (generation != _generation || _company?.id != current.id) {
      return const Result.failure(ApiException.sessionChanged);
    }
    switch (result) {
      case Ok(value: final updated):
        _company = updated;
        notifyListeners();
        return const Result.ok(null);
      case Failure(:final error):
        return Result.failure(error);
    }
  }

  static const ApiException _noCompany = ApiException(
    message: 'Şirket bilgisi yüklenmedi.',
    type: ApiErrorType.unknown,
  );

  void clear() {
    _generation++;
    _company = null;
    _stats = null;
    _loading = null;
    _loadedKey = null;
    notifyListeners();
  }
}
