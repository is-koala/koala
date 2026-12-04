import 'package:material_ui/material_ui.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/business/features/home/repositories/b_company_repository.dart';
import 'package:koala/business/features/home/services/b_gallery_upload_validator.dart';
import 'package:koala/employee/features/profile/repositories/user_repository.dart';
import 'package:koala/product/models/gallery_image.dart';

/// Galeri eyleminin sonucu; ekran mesajı bildirime çevirir.
typedef GalleryActionResult = ({bool succeeded, String message});

/// Şirket galerisi. Galeri [BCompanyRepository]'daki şirketin parçası; denetimler
/// yalnız `ADMIN`'de, çünkü sunucu yetkisize `404` döndürüyor.
class BCompanyGalleryViewModel extends ChangeNotifier {
  BCompanyGalleryViewModel({required this._users, required this._company}) {
    _users.addListener(notifyListeners);
    _company.addListener(notifyListeners);
  }

  static const String _adminRole = 'ADMIN';

  final UserRepository _users;
  final BCompanyRepository _company;
  bool _disposed = false;

  /// Sunucu yanıtına kadar gösterilen sıra; yoksa liste eski sıraya dönüp sonra
  /// yerine oturur.
  List<GalleryImage>? _pendingOrder;

  List<GalleryImage> get images => _pendingOrder ?? _company.galleryImages;

  /// Rol `/users/me`'deki üyelikte.
  bool get canManage => _users.user?.primaryCompany?.role == _adminRole;

  bool get isLoading => _isLoading;
  bool _isLoading = false;

  String? get errorMessage => _errorMessage;
  String? _errorMessage;

  bool get hasCompany => _company.company != null;

  bool get isGalleryBusy => _isGalleryBusy;
  bool _isGalleryBusy = false;

  bool get canAddGalleryImage => _company.canAddGalleryImage;

  Future<void> reload({bool force = false}) async {
    final user = _users.user;
    if (user == null || _isLoading) return;
    _set(() {
      _isLoading = true;
      _errorMessage = null;
    });
    final outcome = await _company.loadFor(user, force: force);
    _set(() {
      _isLoading = false;
      _errorMessage = outcome.companyError?.message;
    });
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
    Future<Result<void>> Function() action, {
    required String successMessage,
  }) async {
    if (_isGalleryBusy) {
      return (succeeded: false, message: 'Önceki işlem sürüyor');
    }
    _set(() => _isGalleryBusy = true);
    final result = await action();

    // Sunucunun listesi tek kaynak.
    _set(() {
      _pendingOrder = null;
      _isGalleryBusy = false;
    });

    return switch (result) {
      Ok() => (succeeded: true, message: successMessage),
      Failure(:final error) => (succeeded: false, message: error.message),
    };
  }

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _users.removeListener(notifyListeners);
    _company.removeListener(notifyListeners);
    super.dispose();
  }
}
