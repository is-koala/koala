import 'package:flutter/foundation.dart';
import 'package:koala/business/features/home/presentation/providers/b_company_provider.dart';
import 'package:koala/business/features/home/services/b_company_service.dart';
import 'package:koala/employee/features/company_detail/models/company.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/product/models/confirmed_address.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// Şirket formundaki metinler; ekranın kontrolcülerinden okunur.
typedef CompanyInformationsForm = ({
  String name,
  String taxNumber,
  String phoneNumber,
  String email,
  String website,
  String description,
});

/// İşverenin şirketini açar: kayıt akışında ya da ayarlardan.
class CompanyInformationsViewModel extends ChangeNotifier {
  CompanyInformationsViewModel({
    required this._users,
    required this._companies,
    BCompanyService? service,
    ConfirmedAddress? initialAddress,
  }) : _service = service ?? BCompanyService(),
       _address = initialAddress;

  final UserProvider _users;
  final BCompanyProvider _companies;
  final BCompanyService _service;
  bool _disposed = false;

  ConfirmedAddress? _address;
  ConfirmedAddress? get address => _address;

  CompanyType _companyType = CompanyType.limited;
  CompanyType get companyType => _companyType;

  String? _logoPath;
  String? get logoPath => _logoPath;

  bool _isSaving = false;
  bool get isSaving => _isSaving;

  void setAddress(ConfirmedAddress value) => _set(() => _address = value);

  void setCompanyType(CompanyType value) => _set(() => _companyType = value);

  void setLogo(String path) => _set(() => _logoPath = path);

  /// Şirketi açar ve yeni üyeliği sağlayıcılara işler. Kaydetme sürüyorsa
  /// `null`. Kimlik isteyen ret `CompanyIdentityGate` ile ayırt edilir.
  Future<Result<void>?> save(CompanyInformationsForm form) async {
    if (_isSaving) return null;

    final requiredFields = {
      'firma adını': form.name,
      'vergi numarasını': form.taxNumber,
      'şirket telefonunu': form.phoneNumber,
      'şirket e-postasını': form.email,
    };
    for (final entry in requiredFields.entries) {
      if (entry.value.trim().isEmpty) {
        return _invalid('Lütfen ${entry.key} giriniz');
      }
    }

    final confirmedAddress = _address;
    if (confirmedAddress == null) {
      return _invalid('Lütfen şirket adresini haritadan seçiniz');
    }

    final website = form.website.trim();
    final description = form.description.trim();

    _set(() => _isSaving = true);
    final result = await Result.guard<void>(() async {
      await _service.createCompany(
        name: form.name.trim(),
        email: form.email.trim(),
        phoneNumber: form.phoneNumber.trim(),
        taxNumber: form.taxNumber.trim(),
        type: _companyType,
        address: confirmedAddress.toWrite(),
        website: website.isEmpty ? null : website,
        description: description.isEmpty ? null : description,
        logoPath: _logoPath,
      );
      await _refreshMembership();
    });
    _set(() => _isSaving = false);
    return result;
  }

  /// Tazelenmezse ana sayfa kullanıcıyı bireysel sanır.
  Future<void> _refreshMembership() async {
    await _users.load(silent: true);
    final user = _users.user;
    if (user == null || _disposed) return;

    await _companies.loadFor(user, force: true);
  }

  static Result<void> _invalid(String message) => Result.failure(
    ApiException(message: message, type: ApiErrorType.validation),
  );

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
