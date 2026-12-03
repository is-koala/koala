import 'package:flutter/foundation.dart';
import 'package:koala/business/features/home/models/company_contact.dart';
import 'package:koala/business/features/home/services/company_contact_service.dart';
import 'package:koala/employee/features/auth/models/company_membership.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/product/network/api_exception.dart';

/// Şirket yetkilileri. Şirket ve rol `/users/me`'deki üyelikten; davet ve
/// çıkarma yalnız `ADMIN`'de.
class BCompanyContactsViewModel extends ChangeNotifier {
  BCompanyContactsViewModel({
    required this._users,
    CompanyContactService? service,
  }) : _service = service ?? CompanyContactService();

  final UserProvider _users;
  final CompanyContactService _service;
  bool _disposed = false;

  List<CompanyContact> _contacts = const [];
  List<CompanyContact> get contacts => _contacts;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  bool _inviteBusy = false;
  bool get inviteBusy => _inviteBusy;

  CompanyMembership? get _membership => _users.user?.primaryCompany;

  bool get canManage => _membership?.isAdmin ?? false;

  String? get _companyId => _membership?.companyId;

  Future<void> load() async {
    final companyId = _companyId;
    if (companyId == null) {
      _set(() {
        _contacts = const [];
        _errorMessage = 'Kayıtlı firmanız yok';
        _isLoading = false;
      });
      return;
    }

    _set(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final contacts = await _service.fetchContacts(companyId);
      _set(() {
        _contacts = contacts;
        _isLoading = false;
      });
    } on ApiException catch (error) {
      _set(() {
        _errorMessage = CompanyContactService.messageFor(error);
        _isLoading = false;
      });
    }
  }

  /// Başarıda `null`, değilse gösterilecek hata. Başarıda liste yenilenir.
  Future<String?> invite({
    required String email,
    required CompanyContactRole role,
  }) async {
    final companyId = _companyId;
    if (companyId == null) return 'Kayıtlı firmanız yok';

    _set(() => _inviteBusy = true);
    try {
      await _service.inviteContact(companyId, email: email, role: role);
    } on ApiException catch (error) {
      return CompanyContactService.messageFor(error);
    } finally {
      _set(() => _inviteBusy = false);
    }
    await load();
    return null;
  }

  /// Başarıda `null`, değilse gösterilecek hata. Başarıda liste yenilenir.
  Future<String?> remove(CompanyContact contact) async {
    final companyId = _companyId;
    if (companyId == null) return 'Kayıtlı firmanız yok';

    try {
      await _service.removeContact(companyId, contact.user.id);
    } on ApiException catch (error) {
      return CompanyContactService.messageFor(error);
    }
    await load();
    return null;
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
