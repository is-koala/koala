import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:koala/business/features/home/models/employer_stats.dart';
import 'package:koala/business/features/home/repositories/b_company_repository.dart';
import 'package:koala/employee/features/auth/models/current_user.dart';
import 'package:koala/employee/features/company_detail/models/company.dart';
import 'package:koala/employee/features/profile/repositories/user_repository.dart';
import 'package:koala/employee/features/settings/repositories/identity_review_repository.dart';

/// İşverenin profil sekmesi: şirket üyeliği varsa **şirketi**, yoksa
/// **kendisi**. Kullanıcı ve şirket paylaşılan sağlayıcılarda; model onları
/// dinleyip ekrana aktarıyor.
class BProfileViewModel extends ChangeNotifier {
  BProfileViewModel({
    required this._users,
    required this._companies,
    required this._identityReview,
  }) {
    _users.addListener(notifyListeners);
    _companies.addListener(notifyListeners);
  }

  final UserRepository _users;
  final BCompanyRepository _companies;
  final IdentityReviewRepository _identityReview;

  CurrentUser? get user => _users.user;

  Company? get company => _companies.company;

  EmployerStats? get stats => _companies.stats;

  String? get statsErrorMessage => _statsErrorMessage;
  String? _statsErrorMessage;

  bool _isLoadingUser = false;
  String? _userErrorMessage;
  bool _disposed = false;

  bool get isLoading => _isLoadingUser || _isLoadingCompany;
  bool _isLoadingCompany = false;

  bool get hasLoadedCompany => _companies.hasLoaded;

  String? get userErrorMessage => _userErrorMessage;

  String? get companyErrorMessage => _companyErrorMessage;
  String? _companyErrorMessage;

  /// Önce kullanıcı, sonra şirket ve istatistikler; şirket üyelikten çıkıyor.
  Future<void> load({bool force = false}) async {
    // Kimlik rozeti için; kullanıcı yüklemesini bekletmez.
    unawaited(_identityReview.load());
    if (_users.user == null || force) {
      _set(() {
        _isLoadingUser = true;
        _userErrorMessage = null;
      });
      final result = await _users.load();
      _set(() {
        _isLoadingUser = false;
        _userErrorMessage = result.errorOrNull?.message;
      });
    }
    final user = _users.user;
    if (user == null || _disposed) return;
    _set(() {
      _isLoadingCompany = true;
      _companyErrorMessage = null;
      _statsErrorMessage = null;
    });
    final outcome = await _companies.loadFor(user, force: force);
    _set(() {
      _isLoadingCompany = false;
      _companyErrorMessage = outcome.companyError?.message;
      _statsErrorMessage = outcome.statsError?.message;
    });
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
