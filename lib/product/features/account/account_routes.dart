import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/jobs/presentation/providers/boarding_queue_provider.dart';
import 'package:provider/provider.dart';
import 'package:koala/employee/features/auth/models/pending_verification.dart';
import 'package:koala/product/models/session_detail.dart';
import 'package:koala/product/widgets/current_user_gate.dart';
import 'package:koala/product/features/account/presentation/pages/account_deletion_page.dart';
import 'package:koala/product/features/account/presentation/pages/account_info_page.dart';
import 'package:koala/product/features/account/presentation/pages/address_page.dart';
import 'package:koala/product/features/account/presentation/pages/blocked_users_page.dart';
import 'package:koala/product/features/account/presentation/pages/change_password_page.dart';
import 'package:koala/product/features/account/presentation/pages/notification_preferences_page.dart';
import 'package:koala/product/features/account/presentation/pages/reports_page.dart';
import 'package:koala/product/features/account/presentation/pages/session_detail_page.dart';
import 'package:koala/product/features/account/presentation/pages/sessions_page.dart';
import 'package:koala/product/features/account/presentation/pages/verification_code_page.dart';
import 'package:koala/product/features/account/presentation/viewmodels/blocked_users_viewmodel.dart';
import 'package:koala/product/features/account/presentation/viewmodels/reports_viewmodel.dart';
import 'package:koala/product/features/account/presentation/viewmodels/sessions_viewmodel.dart';
import 'package:koala/product/features/account/presentation/viewmodels/account_deletion_viewmodel.dart';
import 'package:koala/product/features/account/presentation/viewmodels/change_password_viewmodel.dart';
import 'package:koala/product/features/account/presentation/viewmodels/notification_preferences_viewmodel.dart';
import 'package:koala/product/features/account/presentation/viewmodels/session_detail_viewmodel.dart';
import 'package:koala/product/features/account/presentation/viewmodels/verification_code_viewmodel.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/product/features/account/presentation/viewmodels/account_info_viewmodel.dart';
import 'package:koala/employee/features/settings/presentation/providers/identity_review_provider.dart';
import 'package:koala/product/widgets/view_model_host.dart';

/// Hesap modülünün rotaları. Hesap kullanıcıya ait, tarafına değil; yollar
/// `/business/` öneki taşımıyor ki iki tarafa da açık olsun.
class AccountRoutes {
  const AccountRoutes._();

  /// Kullanıcıyı `UserProvider`'dan okur; [CurrentUserGate] yükler.
  static const String accountInfo = '/account-info';

  /// Kendi adres; mevcut adresi `UserProvider`'dan okur.
  static const String address = '/address';

  static const String changePassword = '/change-password';

  static const String sessions = '/sessions';

  /// `extra`: yüklenmiş [SessionDetail]; liste ayrıntıyı önce çekiyor ki eski
  /// sunucunun `404`'ü boş sayfa açmasın. Oturum kapatıldıysa `true` ile
  /// kapanır.
  static const String sessionDetail = '/session-detail';

  static const String notificationPreferences = '/notification-preferences';

  static const String reports = '/reports';

  static const String blockedUsers = '/blocked-users';

  static const String accountDeletion = '/account-deletion';

  /// `extra`: [PendingVerification]; `bool` sonucuyla kapanır.
  static const String verification = '/verification';

  /// [page] shell dışı sayfaların `Page`'ini üretir; vermezsek go_router
  /// animasyonsuz açar.
  static List<GoRoute> routes(
    Page<void> Function(GoRouterState state, Widget child) page,
  ) {
    return [
      GoRoute(
        path: accountInfo,
        pageBuilder: (context, state) => page(
          state,
          CurrentUserGate(
            title: AccountInfoPage.title,
            child: ViewModelHost(
              create: (context) => AccountInfoViewModel(
                users: context.read<UserProvider>(),
                identityReview: context.read<IdentityReviewProvider>(),
              ),
              builder: (context, viewModel) =>
                  AccountInfoPage(viewModel: viewModel),
            ),
          ),
        ),
      ),
      GoRoute(
        path: address,
        pageBuilder: (context, state) => page(state, const AddressPage()),
      ),
      GoRoute(
        path: changePassword,
        pageBuilder: (context, state) => page(
          state,
          ViewModelHost(
            create: (context) => ChangePasswordViewModel(),
            builder: (context, viewModel) =>
                ChangePasswordPage(viewModel: viewModel),
          ),
        ),
      ),
      GoRoute(
        path: sessions,
        pageBuilder: (context, state) => page(
          state,
          ViewModelHost(
            create: (context) => SessionsViewModel(),
            builder: (context, viewModel) => SessionsPage(viewModel: viewModel),
          ),
        ),
      ),
      GoRoute(
        path: sessionDetail,
        pageBuilder: (context, state) {
          final detail = state.extra as SessionDetail;
          return page(
            state,
            ViewModelHost(
              create: (context) => SessionDetailViewModel(initial: detail),
              builder: (context, viewModel) =>
                  SessionDetailPage(viewModel: viewModel),
            ),
          );
        },
      ),
      GoRoute(
        path: notificationPreferences,
        pageBuilder: (context, state) => page(
          state,
          ViewModelHost(
            create: (context) => NotificationPreferencesViewModel(),
            builder: (context, viewModel) =>
                NotificationPreferencesPage(viewModel: viewModel),
          ),
        ),
      ),
      GoRoute(
        path: reports,
        pageBuilder: (context, state) => page(
          state,
          ViewModelHost(
            create: (context) => ReportsViewModel(),
            builder: (context, viewModel) => ReportsPage(viewModel: viewModel),
          ),
        ),
      ),
      GoRoute(
        path: blockedUsers,
        pageBuilder: (context, state) => page(
          state,
          ViewModelHost(
            create: (context) => BlockedUsersViewModel(),
            builder: (context, viewModel) =>
                BlockedUsersPage(viewModel: viewModel),
          ),
        ),
      ),
      GoRoute(
        path: accountDeletion,
        pageBuilder: (context, state) => page(
          state,
          ViewModelHost(
            create: (context) => AccountDeletionViewModel(
              boardingQueue: Provider.of<BoardingQueueProvider?>(
                context,
                listen: false,
              ),
            ),
            builder: (context, viewModel) =>
                AccountDeletionPage(viewModel: viewModel),
          ),
        ),
      ),
      // E-posta/telefon değişince sunucu önce bu kodu bekliyor; `bool` sonucu
      // çağıranın sıradaki doğrulamaya geçip geçmeyeceğini belirler.
      GoRoute(
        path: verification,
        pageBuilder: (context, state) {
          final verification = state.extra as PendingVerification;
          return page(
            state,
            ViewModelHost(
              create: (context) => VerificationCodeViewModel(
                verification: verification,
                users: context.read<UserProvider>(),
              ),
              builder: (context, viewModel) =>
                  VerificationCodePage(viewModel: viewModel),
            ),
          );
        },
      ),
    ];
  }
}
