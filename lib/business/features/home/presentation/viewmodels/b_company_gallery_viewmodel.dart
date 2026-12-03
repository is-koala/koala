import 'package:flutter/foundation.dart';
import 'package:koala/business/features/home/presentation/providers/b_company_provider.dart';
import 'package:koala/business/features/home/services/b_gallery_upload_validator.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/product/models/gallery_image.dart';

/// Galeri eyleminin sonucu; ekran mesajı bildirime çevirir.
typedef GalleryActionResult = ({bool succeeded, String message});

/// Şirket galerisi. Galeri [BCompanyProvider]'daki şirketin parçası; denetimler
/// yalnız `ADMIN`'de, çünkü sunucu yetkisize `404` döndürüyor.
class BCompanyGalleryViewModel extends ChangeNotifier {
  BCompanyGalleryViewModel({required this._users, required this._company}) {
    _users.addListener(notifyListeners);
    _company.addListener(notifyListeners);
  }

  static const String _adminRole = 'ADMIN';

  final UserProvider _users;
  final BCompanyProvider _company;
  bool _disposed = false;

  /// Sunucu yanıtına kadar gösterilen sıra; yoksa liste eski sıraya dönüp sonra
  /// yerine oturur.
  List<GalleryImage>? _pendingOrder;

  List<GalleryImage> get images => _pendingOrder ?? _company.galleryImages;

  /// Rol `/users/me`'deki üyelikte.
  bool get canManage => _users.user?.primaryCompany?.role == _adminRole;

  bool get isLoading => _company.isLoading;

  String? get errorMessage => _company.errorMessage;

  bool get hasCompany => _company.company != null;

  bool get isGalleryBusy => _company.isGalleryBusy;

  bool get canAddGalleryImage => _company.canAddGalleryImage;

  void reload({bool force = false}) {
    final user = _users.user;
    if (user != null) _company.loadFor(user, force: force);
  }

  /// Uzantı ve boyut istemcide de kontrol ediliyor; dosya ham gönderiliyor.
  Future<GalleryActionResult> addImage(String path) async {
    final error = await BGalleryUploadValidator.errorFor(path);
    if (error != null) return (succeeded: false, message: error);

    return _run(
      () => _company.addGalleryImage(path),
      successMessage: 'Görsel eklendi',
    );
  }

  /// İstek yalnız sürükleme bitince atılıyor. `onReorderItem` hedefi zaten
  /// düzeltilmiş veriyor.
  Future<GalleryActionResult> reorder(int oldIndex, int newIndex) {
    final reordered = [...images];
    reordered.insert(newIndex, reordered.removeAt(oldIndex));

    _pendingOrder = reordered;
    notifyListeners();

    return _run(
      () => _company.replaceGallery(reordered),
      successMessage: 'Sıralama kaydedildi',
    );
  }

  /// Eski kapağın bayrağı da düşer: birden çok kapak `400`.
  Future<GalleryActionResult> setCover(GalleryImage image) {
    final updated = [
      for (final current in images) current.copyWith(isCover: current == image),
    ];

    return _run(
      () => _company.replaceGallery(updated),
      successMessage: 'Kapak güncellendi',
    );
  }

  Future<GalleryActionResult> remove(GalleryImage image) => _run(
    () => _company.removeGalleryImage(image.id),
    successMessage: 'Görsel kaldırıldı',
  );

  Future<GalleryActionResult> _run(
    Future<bool> Function() action, {
    required String successMessage,
  }) async {
    final succeeded = await action();

    // Sunucunun listesi tek kaynak.
    _pendingOrder = null;
    if (!_disposed) notifyListeners();

    return (
      succeeded: succeeded,
      message: succeeded
          ? successMessage
          : _company.galleryErrorMessage ?? 'İşlem tamamlanamadı',
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _users.removeListener(notifyListeners);
    _company.removeListener(notifyListeners);
    super.dispose();
  }
}
