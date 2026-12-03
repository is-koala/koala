import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:koala/business/features/home/models/employer_stats.dart';
import 'package:koala/business/features/home/presentation/providers/b_company_provider.dart';
import 'package:koala/employee/features/auth/models/current_user.dart';
import 'package:koala/employee/features/company_detail/models/company.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/employee/features/settings/presentation/providers/identity_review_provider.dart';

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

  final UserProvider _users;
  final BCompanyProvider _companies;
  final IdentityReviewProvider _identityReview;

  CurrentUser? get user => _users.user;

  Company? get company => _companies.company;

  EmployerStats? get stats => _companies.stats;

  String? get statsErrorMessage => _companies.statsErrorMessage;

  bool get isLoading => _users.isLoading || _companies.isLoading;

  bool get hasLoadedCompany => _companies.hasLoaded;

  String? get userErrorMessage => _users.errorMessage;

  String? get companyErrorMessage => _companies.errorMessage;

  /// Önce kullanıcı, sonra şirket ve istatistikler; şirket üyelikten çıkıyor.
  Future<void> load({bool force = false}) async {
    // Kimlik rozeti için; kullanıcı yüklemesini bekletmez.
    unawaited(_identityReview.load(silent: true));
    if (_users.user == null || force) {
      await _users.load(silent: !force);
    }
    final user = _users.user;
    if (user == null) return;
    await _companies.loadFor(user, force: force);
  }

  @override
  void dispose() {
    _users.removeListener(notifyListeners);
    _companies.removeListener(notifyListeners);
    super.dispose();
  }
}
