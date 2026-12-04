import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:koala/business/features/home/repositories/b_company_repository.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/employee/features/auth/models/current_user.dart';
import 'package:koala/employee/features/company_detail/models/company.dart';
import 'package:koala/employee/features/profile/repositories/user_repository.dart';
import 'package:koala/product/constants/upload_limits.dart';

/// Firma formundaki metinler; ekranın kontrolcülerinden okunur.
typedef CompanyInfoForm = ({
  String name,
  String email,
  String phoneNumber,
  String website,
  String description,
});

/// Bir eylemin sonucu ve ekranda gösterilecek cümle.
typedef CompanyInfoOutcome = ({bool succeeded, String message});

/// Firma bilgileri. `PATCH /companies/{id}` beş metin alanını alıyor; adres
/// ayrı ekranda (`BCompanyAddressPage`, yalnız `ADMIN`). Kullanıcı ve şirket
/// paylaşılan sağlayıcılarda; model onları dinleyip ekrana aktarıyor.
class BCompanyInfoViewModel extends ChangeNotifier {
  BCompanyInfoViewModel({required this._users, required this._companies}) {
    _users.addListener(notifyListeners);
    _companies.addListener(notifyListeners);
  }

  final UserRepository _users;
  final BCompanyRepository _companies;

  bool _disposed = false;

  CurrentUser? get user => _users.user;

  /// Kullanıcı okunamadıysa sebebi; firma ondan bulunuyor.
  String? get userErrorMessage => _userErrorMessage;
  String? _userErrorMessage;

  Company? get company => _companies.company;

  bool get isCompanyLoading => _isCompanyLoading;
  bool _isCompanyLoading = false;

  String? get companyErrorMessage => _companyErrorMessage;
  String? _companyErrorMessage;

  bool get isLogoBusy => _isLogoBusy;
  bool _isLogoBusy = false;

  bool get isSaving => _isSaving;
  bool _isSaving = false;

  /// Rol `/users/me`'deki üyelikten.
  bool get canEditAddress => user?.primaryCompany?.isAdmin ?? false;

  /// Önce kullanıcıyı, sonra şirketini çeker; şirket üyelikten çıkıyor.
  /// Kullanıcı okunmadan karar verilseydi şirketi olan işverene "firmanız yok"
  /// denirdi.
  Future<void> load({bool force = false}) async {
    final result = await _users.ensure();
    if (_disposed) return;
    if (result.errorOrNull?.message != _userErrorMessage) {
      _set(() => _userErrorMessage = result.errorOrNull?.message);
    }
    final user = result.valueOrNull;
    if (user == null) return;
    _set(() {
      _isCompanyLoading = true;
      _companyErrorMessage = null;
    });
    final outcome = await _companies.loadFor(user, force: force);
    _set(() {
      _isCompanyLoading = false;
      _companyErrorMessage = outcome.companyError?.message;
    });
  }

  /// Uzantı ve boyut istemcide de kontrol ediliyor. Dosya olduğu gibi gider:
  /// yeniden kodlamak PNG saydamlığını bozar. Meşgulse `null`.
  Future<CompanyInfoOutcome?> updateLogo(String path) async {
    if (_isLogoBusy) return null;
    if (!UploadLimits.hasAllowedImageExtension(path)) {
      return (
        succeeded: false,
        message: 'Yalnızca PNG veya JPG yükleyebilirsiniz',
      );
    }
    final length = await File(path).length();
    if (length > UploadLimits.maxImageBytes) {
      return (succeeded: false, message: 'Görsel en fazla 10 MB olabilir');
    }
    return _runLogoAction(
      () => _companies.updateLogo(path),
      successMessage: 'Logo güncellendi',
    );
  }

  Future<CompanyInfoOutcome?> removeLogo() async {
    if (_isLogoBusy) return null;
    return _runLogoAction(
      _companies.removeLogo,
      successMessage: 'Logo kaldırıldı',
    );
  }

  Future<CompanyInfoOutcome> _runLogoAction(
    Future<Result<void>> Function() action, {
    required String successMessage,
  }) async {
    _set(() => _isLogoBusy = true);
    final result = await action();
    _set(() => _isLogoBusy = false);
    return _outcome(result, successMessage);
  }

  /// Meşgulse `null`. Boş alan `null` gider; boş metin değeri silerdi.
  Future<CompanyInfoOutcome?> save(CompanyInfoForm form) async {
    if (_isSaving) return null;

    final name = form.name.trim();
    if (name.isEmpty) {
      return (succeeded: false, message: 'Firma adı boş bırakılamaz');
    }

    _set(() => _isSaving = true);
    final result = await _companies.updateCompany(
      name: name,
      email: _trimmedOrNull(form.email),
      phoneNumber: _trimmedOrNull(form.phoneNumber),
      website: _trimmedOrNull(form.website),
      description: _trimmedOrNull(form.description),
    );
    _set(() => _isSaving = false);

    return _outcome(result, 'Firma bilgileri güncellendi');
  }

  static CompanyInfoOutcome _outcome(Result<void> result, String success) {
    return switch (result) {
      Ok() => (succeeded: true, message: success),
      Failure(:final error) => (succeeded: false, message: error.message),
    };
  }

  static String? _trimmedOrNull(String text) {
    final value = text.trim();
    return value.isEmpty ? null : value;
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
    _companies.removeListener(notifyListeners);
    super.dispose();
  }
}
