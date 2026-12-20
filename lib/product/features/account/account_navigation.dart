import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/auth/models/current_user.dart';
import 'package:koala/employee/features/profile/repositories/user_repository.dart';
import 'package:koala/product/features/account/account_routes.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:provider/provider.dart';

/// Hesap ekranlarına kullanıcıyı yükleyerek gider: ekranlar kullanıcıyı
/// `UserRepository`'dan okuyor ve profil henüz yüklenmemiş olabilir. Alınamazsa
/// gidilmez, sebep menüde söylenir (ekranın kendi hata görünümü yerine).
class AccountNavigation {
  const AccountNavigation._();

  static Future<void> openAccountInfo(BuildContext context) =>
      _pushWithUser(context, AccountRoutes.accountInfo);

  /// Adres ekranı; işverenin ödeme ve ilan akışları adres yokken buraya
  /// yönlendiriyor ([AddressRequiredErrorCodes]).
  static Future<void> openAddress(BuildContext context) =>
      _pushWithUser(context, AccountRoutes.address);

  static Future<void> _pushWithUser(BuildContext context, String route) async {
    final user = await loadCurrentUser(context);
    if (user == null || !context.mounted) return;
    await context.push(route);
  }

  /// Depodaki kullanıcı, yoksa sunucudan. Alınamazsa hatayı bildirip
  /// `null` döner; çağıran ekranı açmamalı.
  static Future<CurrentUser?> loadCurrentUser(BuildContext context) async {
    final result = await context.read<UserRepository>().ensure();
    switch (result) {
      case Ok(value: final user):
        return user;
      case Failure(:final error):
        if (context.mounted) AppToast.error(context, error.message);
        return null;
    }
  }
}
