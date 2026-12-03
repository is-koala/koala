import 'package:koala/business/features/transport/presentation/viewmodels/b_shuttle_boardings_viewmodel.dart';
import 'package:koala/business/features/transport/presentation/viewmodels/b_shuttle_scan_viewmodel.dart';
import 'package:koala/business/features/home/presentation/providers/b_talent_pool_provider.dart';
import 'package:koala/business/features/home/presentation/providers/b_job_templates_provider.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_payment_result_viewmodel.dart';
import 'package:koala/product/viewmodels/map_first_address_viewmodel.dart';
import 'package:koala/product/features/transport/presentation/viewmodels/boarding_link_viewmodel.dart';
import 'package:koala/business/features/home/presentation/providers/b_company_provider.dart';
import 'package:koala/business/features/home/presentation/providers/b_jobs_provider.dart';
import 'package:koala/employee/features/auth/presentation/viewmodels/creating_password_viewmodel.dart';
import 'package:koala/employee/features/auth/presentation/viewmodels/register_viewmodel.dart';
import 'package:koala/employee/features/home/presentation/providers/page_provider.dart';
import 'package:koala/product/services/maps_availability.dart';
import 'package:koala/employee/features/settings/presentation/viewmodels/identity_documents_viewmodel.dart';
import 'package:koala/employee/features/settings/presentation/providers/identity_review_provider.dart';
import 'package:koala/employee/features/settings/presentation/viewmodels/identity_verification_viewmodel.dart';
import 'package:koala/employee/features/settings/presentation/viewmodels/employee_settings_viewmodel.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_settings_viewmodel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/business/core/b_shell_page.dart';
import 'package:koala/business/features/home/presentation/pages/b_create_page.dart';
import 'package:koala/business/features/home/presentation/pages/b_home_page.dart';
import 'package:koala/business/features/home/presentation/pages/b_posts_page.dart';
import 'package:koala/business/features/home/presentation/pages/b_profile_page.dart';
import 'package:koala/business/features/home/presentation/pages/b_settings_page.dart';
import 'package:koala/business/features/home/presentation/pages/b_applications_page.dart';
import 'package:koala/business/features/home/presentation/pages/b_company_gallery_page.dart';
import 'package:koala/business/features/home/presentation/pages/b_company_address_page.dart';
import 'package:koala/business/features/home/presentation/pages/b_company_info_page.dart';
import 'package:koala/business/features/home/presentation/pages/b_company_contacts_page.dart';
import 'package:koala/business/features/home/presentation/pages/b_job_detail_page.dart';
import 'package:koala/business/features/home/presentation/pages/b_job_templates_page.dart';
import 'package:koala/business/features/home/presentation/pages/b_talent_pool_page.dart';
import 'package:koala/business/features/home/presentation/pages/b_user_profile_page.dart';
import 'package:koala/business/features/home/presentation/pages/b_notifications_page.dart';
import 'package:koala/business/features/home/presentation/pages/b_payment_result_page.dart';
import 'package:koala/employee/features/home/presentation/pages/shared_job_page.dart';
import 'package:koala/employee/features/home/presentation/viewmodels/shared_job_viewmodel.dart';
import 'package:koala/employee/features/notifications/presentation/pages/notifications_page.dart';
import 'package:koala/employee/features/notifications/presentation/pages/company_invitation_page.dart';
import 'package:koala/employee/features/profile/presentation/pages/followed_companies_page.dart';
import 'package:koala/business/features/chat/presentation/pages/b_chat_list_page.dart';
import 'package:koala/business/features/chat/presentation/pages/b_chat_page.dart';
import 'package:koala/business/features/transport/presentation/pages/b_shuttle_editor_page.dart';
import 'package:koala/business/features/transport/presentation/pages/b_stop_editor_page.dart';
import 'package:koala/business/features/transport/presentation/pages/b_transport_plan_page.dart';
import 'package:koala/business/features/transport/presentation/pages/b_shuttle_boardings_page.dart';
import 'package:koala/business/features/transport/presentation/pages/b_shuttle_qr_page.dart';
import 'package:koala/business/features/transport/presentation/pages/b_shuttle_scan_page.dart';
import 'package:koala/employee/features/jobs/presentation/pages/worker_boarding_qr_page.dart';
import 'package:koala/employee/features/jobs/presentation/pages/worker_boarding_scan_page.dart';
import 'package:koala/product/features/transport/models/boarding.dart';
import 'package:koala/product/features/transport/models/transport_plan.dart';
import 'package:koala/product/features/transport/presentation/pages/boarding_link_page.dart';
import 'package:koala/employee/features/auth/presentation/pages/splash_page.dart';
import 'package:koala/employee/features/auth/presentation/pages/auth_page.dart';
import 'package:koala/employee/features/auth/presentation/pages/company_informations_page.dart';
import 'package:koala/employee/features/auth/presentation/pages/creating_password_page.dart';
import 'package:koala/employee/features/auth/presentation/pages/onboarding_page.dart';
import 'package:koala/employee/features/auth/presentation/pages/register_type_page.dart';
import 'package:koala/employee/features/jobs/presentation/pages/job_alerts_page.dart';
import 'package:koala/employee/features/jobs/presentation/pages/job_alert_form_page.dart';
import 'package:koala/employee/features/jobs/presentation/pages/earnings_page.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/earnings_viewmodel.dart';
import 'package:koala/employee/features/jobs/models/job_alert.dart';
import 'package:koala/employee/features/jobs/presentation/pages/review_page.dart';
import 'package:koala/employee/features/jobs/presentation/pages/work_detail_page.dart';
import 'package:koala/employee/features/jobs/models/review.dart'
    show ReviewSubject;
import 'package:koala/employee/features/chat/presentation/pages/chat_page.dart';
import 'package:koala/employee/features/chat/models/conversation.dart';
import 'package:koala/employee/features/profile/presentation/pages/public_profile_page.dart';
import 'package:koala/employee/features/profile/presentation/pages/availability_page.dart';
import 'package:koala/employee/features/home/presentation/pages/shell_page.dart';
import 'package:koala/employee/features/company_detail/presentation/pages/company_detail_page.dart';
import 'package:koala/employee/features/company_detail/presentation/viewmodels/company_detail_viewmodel.dart';
import 'package:koala/employee/features/settings/presentation/pages/settings_page.dart';
import 'package:koala/employee/features/auth/presentation/pages/login_page.dart';
import 'package:koala/employee/features/auth/presentation/pages/register_page.dart';
import 'package:koala/employee/features/auth/presentation/pages/reset_password_page.dart';
import 'package:koala/employee/features/auth/presentation/pages/email_verification_pending_page.dart';
import 'package:koala/employee/features/auth/presentation/pages/email_verification_link_page.dart';
import 'package:koala/employee/features/auth/presentation/pages/employer_type_page.dart';
import 'package:koala/employee/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:koala/employee/features/auth/presentation/registration_routes.dart';
import 'package:koala/employee/features/jobs/presentation/pages/apply_page.dart';
import 'package:koala/employee/features/jobs/presentation/providers/apply_provider.dart';
import 'package:koala/employee/features/jobs/presentation/providers/boarding_queue_provider.dart';
import 'package:koala/employee/features/jobs/presentation/providers/review_provider.dart';
import 'package:koala/employee/features/jobs/presentation/providers/timesheet_queue_provider.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/work_detail_viewmodel.dart';
import 'package:koala/employee/features/chat/presentation/viewmodels/chat_list_viewmodel.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/apply_viewmodel.dart';
import 'package:koala/employee/features/profile/presentation/providers/availability_provider.dart';
import 'package:koala/employee/features/profile/repositories/user_repository.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/job_alerts_viewmodel.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/job_alert_form_viewmodel.dart';
import 'package:koala/employee/features/profile/presentation/viewmodels/followed_companies_viewmodel.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/review_viewmodel.dart';
import 'package:koala/employee/features/profile/presentation/viewmodels/availability_viewmodel.dart';
import 'package:koala/employee/features/profile/presentation/viewmodels/public_profile_viewmodel.dart';
import 'package:koala/employee/features/profile/models/public_profile_args.dart';
import 'package:koala/product/features/transport/presentation/viewmodels/boarding_qr_viewmodel.dart';
import 'package:koala/product/features/transport/services/transport_service.dart';
import 'package:koala/business/features/transport/presentation/viewmodels/b_shuttle_qr_viewmodel.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/worker_boarding_scan_viewmodel.dart';
import 'package:koala/employee/features/jobs/services/worker_boarding_submitter.dart';
import 'package:koala/employee/features/notifications/presentation/viewmodels/company_invitation_viewmodel.dart';
import 'package:koala/employee/features/chat/presentation/viewmodels/chat_viewmodel.dart';
import 'package:koala/product/viewmodels/notifications_viewmodel.dart';
import 'package:koala/product/providers/notification_provider.dart';
import 'package:koala/employee/features/settings/presentation/viewmodels/identity_chip_viewmodel.dart';
import 'package:koala/employee/features/auth/presentation/viewmodels/register_type_viewmodel.dart';
import 'package:koala/employee/features/auth/presentation/viewmodels/onboarding_viewmodel.dart';
import 'package:koala/employee/features/auth/presentation/viewmodels/splash_viewmodel.dart';
import 'package:koala/employee/features/auth/presentation/viewmodels/forgot_password_viewmodel.dart';
import 'package:koala/employee/features/auth/presentation/viewmodels/reset_password_viewmodel.dart';
import 'package:koala/employee/features/auth/presentation/viewmodels/login_viewmodel.dart';
import 'package:koala/employee/features/auth/presentation/viewmodels/company_informations_viewmodel.dart';
import 'package:koala/business/features/transport/presentation/viewmodels/b_stop_editor_viewmodel.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_job_templates_viewmodel.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_talent_pool_viewmodel.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_company_contacts_viewmodel.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_company_gallery_viewmodel.dart';
import 'package:koala/business/features/transport/presentation/viewmodels/b_shuttle_editor_viewmodel.dart';
import 'package:koala/product/widgets/view_model_host.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_job_detail_viewmodel.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_create_viewmodel.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_home_viewmodel.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_posts_viewmodel.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_company_info_viewmodel.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_user_profile_viewmodel.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_profile_viewmodel.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_applications_viewmodel.dart';
import 'package:koala/employee/features/jobs/presentation/providers/job_alerts_provider.dart';
import 'package:koala/employee/features/home/presentation/providers/job_category_provider.dart';
import 'package:provider/provider.dart';
import 'package:koala/employee/features/home/models/job.dart';
import 'package:koala/employee/features/settings/presentation/pages/identity_chip_page.dart';
import 'package:koala/employee/features/settings/presentation/pages/identity_documents_page.dart';
import 'package:koala/employee/features/settings/presentation/pages/identity_verification_page.dart';
import 'package:koala/product/features/account/account_routes.dart';
import 'package:koala/product/features/dispute/dispute_routes.dart';
import 'package:koala/product/models/confirmed_address.dart';
import 'package:koala/product/network/session_manager.dart';
import 'package:koala/product/router/business_routes.dart';
import 'package:koala/product/router/employee_routes.dart';
import 'package:koala/product/widgets/current_user_gate.dart';
import 'package:koala/product/widgets/map_first_address_page.dart';

class RouterManager {
  static String _homeFor(String? userType) =>
      userType == SessionManager.businessType ? '/business/home' : '/explore';

  /// Yönlendirme kararını veren saf fonksiyon; `null` "olduğun yerde kal".
  @visibleForTesting
  static String? resolveRedirect({
    required bool loggedIn,
    required String? userType,
    required String location,
    bool initialized = true,
    bool seenOnboarding = true,
  }) {
    // Oturum okunmadı: splash'ta beklenir. "Okunmadı" "giriş yapmamış"
    // değildir; karıştırmak açılışta giriş ekranını bir an gösterir.
    if (!initialized) {
      return location == splashLocation ? null : splashLocation;
    }

    // Splash'ı auth rotalarıyla aynı kümeye koymak giriş yapmamış kullanıcıyı
    // splash'ta kilitler.
    if (location == splashLocation) {
      return loggedIn
          ? _homeFor(userType)
          : (seenOnboarding ? '/auth' : '/onboarding');
    }

    final isAuthRoute =
        location.startsWith('/auth') || location.startsWith('/onboarding');
    final isPublicTokenRoute =
        location == '/reset-password' || location == '/email-verification';

    if (!loggedIn && !isAuthRoute && !isPublicTokenRoute) {
      return seenOnboarding ? '/auth' : '/onboarding';
    }

    if (loggedIn && isAuthRoute) {
      return _homeFor(userType);
    }

    final employeeRoutes = [
      '/explore',
      '/jobs',
      '/job-alerts',
      '/chat',
      EmployeeRoutes.ownProfile,
      '/availability',
      '/earnings',
      EmployeeRoutes.publicProfilePrefix,
      '/shared-job',
      // Biniş ekranları (#217); ortak `/boarding-link` iki listede de yok.
      EmployeeRoutes.boardingPrefix,
    ];
    final isEmployeeRoute = employeeRoutes.any(
      (route) => location.startsWith(route),
    );
    if (loggedIn && userType == 'business' && isEmployeeRoute) {
      return '/business/home';
    }

    final businessRoutes = ['/business'];
    final isBusinessRoute = businessRoutes.any(
      (route) => location.startsWith(route),
    );
    if (loggedIn && userType == 'employee' && isBusinessRoute) {
      return '/explore';
    }

    return null;
  }

  /// Shell dışındaki sayfanın `Page`'i. `builder:` ile go_router
  /// `NoTransitionPage`'e düşüyor; açıkça vermek platform geçişini geri
  /// getiriyor. Navbar sekmeleri kendi `pageBuilder`'larını kullanıyor.
  static Page<void> _page(GoRouterState state, Widget child) =>
      MaterialPage<void>(key: state.pageKey, child: child);

  /// Telefon kamerasıyla okutulan biniş QR'ının indiği sayfa (#217).
  static const String boardingLinkPath = '/boarding-link';

  /// Oturum okunana kadar burada kalınır.
  static const String splashLocation = '/';

  static final GoRouter router = GoRouter(
    initialLocation: splashLocation,
    refreshListenable: SessionManager(),
    redirect: (context, state) {
      final session = SessionManager();
      return resolveRedirect(
        initialized: session.isInitialized,
        loggedIn: session.isLoggedIn,
        userType: session.userType,
        seenOnboarding: session.seenOnboarding,
        location: state.matchedLocation,
      );
    },
    routes: [
      GoRoute(
        path: '/auth',
        pageBuilder: (context, state) => _page(state, const AuthPage()),
        routes: [
          GoRoute(
            path: 'login',
            pageBuilder: (context, state) => _page(
              state,
              ViewModelHost(
                create: (context) => LoginViewModel(),
                builder: (context, viewModel) =>
                    LoginPage(viewModel: viewModel),
              ),
            ),
          ),
          GoRoute(
            path: 'forgot-password',
            pageBuilder: (context, state) => _page(
              state,
              ViewModelHost(
                create: (context) => ForgotPasswordViewModel(),
                builder: (context, viewModel) =>
                    ForgotPasswordPage(viewModel: viewModel),
              ),
            ),
          ),
          GoRoute(
            path: 'register-type',
            pageBuilder: (context, state) => _page(
              state,
              ViewModelHost(
                create: (context) => RegisterTypeViewModel(),
                builder: (context, viewModel) =>
                    RegisterTypePage(viewModel: viewModel),
              ),
            ),
            routes: [
              GoRoute(
                path: 'register',
                pageBuilder: (context, state) => _page(
                  state,
                  ViewModelHost(
                    create: (context) => RegisterViewModel(
                      isBusiness:
                          state.uri.queryParameters['isBusiness'] == 'true',
                    ),
                    builder: (context, viewModel) =>
                        RegisterPage(viewModel: viewModel),
                  ),
                ),
                routes: [
                  GoRoute(
                    path: 'email-verification-pending',
                    pageBuilder: (context, state) => _page(
                      state,
                      EmailVerificationPendingPage(
                        isBusiness:
                            state.uri.queryParameters['isBusiness'] == 'true',
                        email: state.uri.queryParameters['email'],
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'creating-password',
                    pageBuilder: (context, state) => _page(
                      state,
                      ViewModelHost(
                        create: (context) => CreatingPasswordViewModel(
                          token: state.uri.queryParameters['token'],
                        ),
                        builder: (context, viewModel) =>
                            CreatingPasswordPage(viewModel: viewModel),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),

      // Şirket bilgileri bilerek `/auth` altında değil: kayıt bitince oturum
      // açık olur ve muhafız auth rotalarından ana sayfaya atardı.
      GoRoute(
        path: '/reset-password',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => ResetPasswordViewModel(
              token: state.uri.queryParameters['token'] ?? '',
            ),
            builder: (context, viewModel) =>
                ResetPasswordPage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: '/email-verification',
        pageBuilder: (context, state) => _page(
          state,
          EmailVerificationLinkPage(
            token: state.uri.queryParameters['token'] ?? '',
          ),
        ),
      ),

      GoRoute(
        path: RegistrationRoutes.employerType,
        pageBuilder: (context, state) => _page(state, const EmployerTypePage()),
      ),

      GoRoute(
        path: RegistrationRoutes.companyInformations,
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => CompanyInformationsViewModel(
              users: context.read<UserRepository>(),
              companies: context.read<BCompanyProvider>(),
            ),
            builder: (context, viewModel) =>
                CompanyInformationsPage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: splashLocation,
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => SplashViewModel(
              maps: context.read<MapsAvailability>(),
              pages: context.read<PageProvider>(),
              identityReview: context.read<IdentityReviewProvider>(),
              notifications: context.read<NotificationProvider>(),
              users: context.read<UserRepository>(),
            ),
            builder: (context, viewModel) => SplashPage(viewModel: viewModel),
          ),
        ),
      ),
      GoRoute(
        path: '/onboarding',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => OnboardingViewModel(),
            builder: (context, viewModel) =>
                OnboardingPage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: '/chat-detail',
        pageBuilder: (context, state) {
          final chatData = state.extra as Conversation;
          return _page(
            state,
            ViewModelHost(
              create: (context) => ChatViewModel(
                chat: chatData,
                asEmployer: false,
                users: context.read<UserRepository>(),
              ),
              builder: (context, viewModel) => ChatPage(viewModel: viewModel),
            ),
          );
        },
      ),

      GoRoute(
        path: '/company-detail',
        pageBuilder: (context, state) {
          final companyId = state.extra as String;
          return _page(
            state,
            ViewModelHost(
              create: (_) => CompanyDetailViewModel(companyId: companyId),
              builder: (context, viewModel) =>
                  CompanyDetailPage(viewModel: viewModel),
            ),
          );
        },
      ),

      GoRoute(
        path: '/review',
        pageBuilder: (context, state) {
          final subject = state.extra as ReviewSubject;
          return _page(
            state,
            ViewModelHost(
              create: (context) => ReviewViewModel(
                subject: subject,
                reviews: context.read<ReviewProvider>(),
              ),
              builder: (context, viewModel) => ReviewPage(viewModel: viewModel),
            ),
          );
        },
      ),

      GoRoute(
        path: '/apply',
        pageBuilder: (context, state) {
          final job = state.extra as Job;
          return _page(
            state,
            ViewModelHost(
              create: (context) => ApplyViewModel(
                job: job,
                users: context.read<UserRepository>(),
                applications: context.read<ApplyProvider>(),
              ),
              builder: (context, viewModel) => ApplyPage(viewModel: viewModel),
            ),
          );
        },
      ),

      GoRoute(
        path: '/work-detail',
        pageBuilder: (context, state) {
          // `MyJob` ya da açılış bağlamını taşıyan `WorkDetailArgs`.
          final args = WorkDetailArgs.fromExtra(state.extra);
          return _page(
            state,
            ViewModelHost(
              create: (context) => WorkDetailViewModel(
                job: args.job,
                applications: context.read<ApplyProvider>(),
                reviews: context.read<ReviewProvider>(),
                users: context.read<UserRepository>(),
                boardingQueue: context.read<BoardingQueueProvider?>(),
                timesheetQueue: context.read<TimesheetQueueProvider?>(),
              ),
              builder: (context, viewModel) => WorkDetailPage(
                viewModel: viewModel,
                seatDropped: args.seatDropped,
              ),
            ),
          );
        },
      ),

      GoRoute(
        path: '/settings',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: employeeSettingsViewModel,
            builder: (context, viewModel) => SettingsPage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: '/job-alerts',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) =>
                JobAlertsViewModel(alerts: context.read<JobAlertsProvider>()),
            builder: (context, viewModel) =>
                JobAlertsPage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: '/job-alerts/form',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => JobAlertFormViewModel(
              alert: state.extra is JobAlert ? state.extra as JobAlert : null,
              alerts: context.read<JobAlertsProvider>(),
              categories: context.read<JobCategoryProvider>(),
            ),
            builder: (context, viewModel) =>
                JobAlertFormPage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: '/availability',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => AvailabilityViewModel(
              users: context.read<UserRepository>(),
              availability: context.read<AvailabilityProvider>(),
            ),
            builder: (context, viewModel) =>
                AvailabilityPage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: '/identity-verification',
        pageBuilder: (context, state) => _page(
          state,
          CurrentUserGate(
            title: IdentityVerificationPage.title,
            child: ViewModelHost(
              create: (context) => IdentityVerificationViewModel(
                users: context.read<UserRepository>(),
                identityReview: context.read<IdentityReviewProvider>(),
              ),
              builder: (context, viewModel) =>
                  IdentityVerificationPage(viewModel: viewModel),
            ),
          ),
        ),
      ),

      // Çip okuma: kanıt üretip kapanır; kanıtsız kapanması da meşru.
      GoRoute(
        path: '/identity-chip',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => IdentityChipViewModel(),
            builder: (context, viewModel) =>
                IdentityChipPage(viewModel: viewModel),
          ),
        ),
      ),

      // Fotoğraflı inceleme: dört kare + beyan, sonra personel onayı. `true`
      // ile yalnız onaylanmış incelemede kapanır.
      GoRoute(
        path: '/identity-documents',
        pageBuilder: (context, state) => _page(
          state,
          CurrentUserGate(
            title: IdentityDocumentsPage.title,
            child: ViewModelHost(
              create: (context) => IdentityDocumentsViewModel(
                users: context.read<UserRepository>(),
                identityReview: context.read<IdentityReviewProvider>(),
              ),
              builder: (context, viewModel) =>
                  IdentityDocumentsPage(viewModel: viewModel),
            ),
          ),
        ),
      ),

      // Harita-öncelikli adres seçici; `context.push<ConfirmedAddress>` ile
      // çağrılır, `extra` önceki adres olabilir.
      GoRoute(
        path: '/pick-address',
        pageBuilder: (context, state) {
          final initial = state.extra;
          return _page(
            state,
            ViewModelHost(
              create: (context) => MapFirstAddressViewModel(
                initialAddress: initial is ConfirmedAddress ? initial : null,
              ),
              builder: (context, viewModel) =>
                  MapFirstAddressPage(viewModel: viewModel),
            ),
          );
        },
      ),

      // Hesap kullanıcıya ait, tarafına değil: iki kabuk aynı rotalara gidiyor.
      ...AccountRoutes.routes(_page),

      // Uyuşmazlık (#215): iki taraf da açıyor, `/business/` öneki yok.
      ...DisputeRoutes.routes(_page),

      ShellRoute(
        builder: (context, state, child) => BShellPage(child: child),
        routes: [
          GoRoute(
            path: '/business/home',
            pageBuilder: (context, state) => CustomTransitionPage(
              key: state.pageKey,
              child: ViewModelHost(
                create: (context) => BHomeViewModel(
                  users: context.read<UserRepository>(),
                  jobs: context.read<BJobsProvider>(),
                ),
                builder: (context, viewModel) =>
                    BHomePage(viewModel: viewModel),
              ),
              transitionsBuilder: (
                context,
                animation,
                secondaryAnimation,
                child,
              ) => FadeTransition(opacity: animation, child: child),
              transitionDuration: const Duration(milliseconds: 200),
            ),
          ),
          GoRoute(
            path: '/business/posts',
            pageBuilder: (context, state) => CustomTransitionPage(
              key: state.pageKey,
              child: ViewModelHost(
                create: (context) => BPostsViewModel(
                  users: context.read<UserRepository>(),
                  jobs: context.read<BJobsProvider>(),
                ),
                builder: (context, viewModel) =>
                    BPostsPage(viewModel: viewModel),
              ),
              transitionsBuilder: (
                context,
                animation,
                secondaryAnimation,
                child,
              ) => FadeTransition(opacity: animation, child: child),
              transitionDuration: const Duration(milliseconds: 200),
            ),
          ),
          GoRoute(
            path: '/business/chat',
            pageBuilder: (context, state) => CustomTransitionPage(
              key: state.pageKey,
              child: ViewModelHost(
                create: (context) =>
                    ChatListViewModel(users: context.read<UserRepository>()),
                builder: (context, viewModel) =>
                    BChatListPage(viewModel: viewModel),
              ),
              transitionsBuilder: (
                context,
                animation,
                secondaryAnimation,
                child,
              ) => FadeTransition(opacity: animation, child: child),
              transitionDuration: const Duration(milliseconds: 200),
            ),
          ),
          GoRoute(
            path: '/business/profile',
            pageBuilder: (context, state) => CustomTransitionPage(
              key: state.pageKey,
              child: ViewModelHost(
                create: (context) => BProfileViewModel(
                  users: context.read<UserRepository>(),
                  companies: context.read<BCompanyProvider>(),
                  identityReview: context.read<IdentityReviewProvider>(),
                ),
                builder: (context, viewModel) =>
                    BProfilePage(viewModel: viewModel),
              ),
              transitionsBuilder: (
                context,
                animation,
                secondaryAnimation,
                child,
              ) => FadeTransition(opacity: animation, child: child),
              transitionDuration: const Duration(milliseconds: 200),
            ),
          ),
        ],
      ),

      GoRoute(
        path: '/payment-result',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => BPaymentResultViewModel(
              assignmentId: state.uri.queryParameters['assignmentId'] ?? '',
            ),
            builder: (context, viewModel) =>
                BPaymentResultPage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: '/business/create',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => bCreateViewModel(context),
            builder: (context, viewModel) => BCreatePage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: '/business/settings',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: bSettingsViewModel,
            builder: (context, viewModel) =>
                BSettingsPage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: '/business/company-info',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => BCompanyInfoViewModel(
              users: context.read<UserRepository>(),
              companies: context.read<BCompanyProvider>(),
            ),
            builder: (context, viewModel) =>
                BCompanyInfoPage(viewModel: viewModel),
          ),
        ),
      ),

      // Şirket adresi: harita ekranının `PATCH /companies/{id}`'e bağlı hâli.
      GoRoute(
        path: '/business/company-address',
        pageBuilder: (context, state) =>
            _page(state, const BCompanyAddressPage()),
      ),

      GoRoute(
        path: '/business/company-contacts',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => BCompanyContactsViewModel(
              users: context.read<UserRepository>(),
            ),
            builder: (context, viewModel) =>
                BCompanyContactsPage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: '/business/company-gallery',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => BCompanyGalleryViewModel(
              users: context.read<UserRepository>(),
              company: context.read<BCompanyProvider>(),
            ),
            builder: (context, viewModel) =>
                BCompanyGalleryPage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: '/business/job-templates',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => BJobTemplatesViewModel(
              templates: context.read<BJobTemplatesProvider>(),
            ),
            builder: (context, viewModel) =>
                BJobTemplatesPage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: '/business/talent-pool',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) =>
                BTalentPoolViewModel(pool: context.read<BTalentPoolProvider>()),
            builder: (context, viewModel) =>
                BTalentPoolPage(viewModel: viewModel),
          ),
        ),
      ),

      // Navbar'ın üstünü kapladığı için shell dışında.
      GoRoute(
        path: BusinessRoutes.applications,
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => BApplicationsViewModel(
              users: context.read<UserRepository>(),
              jobs: context.read<BJobsProvider>(),
            ),
            builder: (context, viewModel) =>
                BApplicationsPage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: '/business/job-detail',
        pageBuilder: (context, state) {
          final jobId = state.extra as String;
          return _page(
            state,
            ViewModelHost(
              create: (context) => bJobDetailViewModel(context, jobId: jobId),
              builder: (context, viewModel) =>
                  BJobDetailPage(viewModel: viewModel),
            ),
          );
        },
      ),

      // Ulaşım planı ve alt sayfaları (#197); kaydedince `pop` ile taslağı
      // döndürür.
      GoRoute(
        path: BusinessRoutes.transportPlan,
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) =>
                (state.extra as BTransportPlanArgs).createViewModel(),
            builder: (context, viewModel) => BTransportPlanPage(
              args: state.extra as BTransportPlanArgs,
              viewModel: viewModel,
            ),
          ),
        ),
      ),
      GoRoute(
        path: BusinessRoutes.transportShuttle,
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => BShuttleEditorViewModel(
              shuttle: (state.extra as BShuttleEditorArgs).shuttle,
              jobStart: (state.extra as BShuttleEditorArgs).jobStart,
            ),
            builder: (context, viewModel) =>
                BShuttleEditorPage(viewModel: viewModel),
          ),
        ),
      ),
      GoRoute(
        path: BusinessRoutes.transportStop,
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => BStopEditorViewModel(
              stop: (state.extra as BStopEditorArgs).stop,
              jobStart: (state.extra as BStopEditorArgs).jobStart,
            ),
            builder: (context, viewModel) =>
                BStopEditorPage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: BusinessRoutes.userProfile,
        pageBuilder: (context, state) {
          return _page(
            state,
            ViewModelHost(
              create: (context) => BUserProfileViewModel.fromExtra(state.extra),
              builder: (context, viewModel) =>
                  BUserProfilePage(viewModel: viewModel),
            ),
          );
        },
      ),

      // Başkasının profili (#182); navbar'ın üstünü kapladığı için shell
      // dışında.
      GoRoute(
        path: EmployeeRoutes.publicProfilePattern,
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => PublicProfileViewModel(
              args: PublicProfileArgs.fromRoute(
                userId: state.pathParameters['userId']!,
                extra: state.extra,
              ),
              currentUserId: context.read<UserRepository>().user?.id,
            ),
            builder: (context, viewModel) =>
                PublicProfilePage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: '/followed-companies',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => FollowedCompaniesViewModel(),
            builder: (context, viewModel) =>
                FollowedCompaniesPage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: '/earnings',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (_) => EarningsViewModel(),
            builder: (context, viewModel) => EarningsPage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: '/notifications',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => NotificationsViewModel(
              notifications: context.read<NotificationProvider>(),
            ),
            builder: (context, viewModel) =>
                NotificationsPage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: '/business/notifications',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => NotificationsViewModel(
              notifications: context.read<NotificationProvider>(),
            ),
            builder: (context, viewModel) =>
                BNotificationsPage(viewModel: viewModel),
          ),
        ),
      ),

      // Paylaşılan ilan; keşfette detay sheet'ini açar.
      GoRoute(
        path: '/shared-job',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (_) => SharedJobViewModel(
              jobId: state.uri.queryParameters['id'] ?? '',
            ),
            builder: (context, viewModel) =>
                SharedJobPage(viewModel: viewModel),
          ),
        ),
      ),

      // Biniş QR'ı bağlantısı (#217); iki tarafa da açık, yanlış taraf ne
      // yapacağını okur.
      GoRoute(
        path: boardingLinkPath,
        pageBuilder: (context, state) {
          final token = state.uri.queryParameters['t'] ?? '';
          final business =
              SessionManager().userType == SessionManager.businessType;
          return _page(
            state,
            ViewModelHost(
              create: (context) => BoardingLinkViewModel(
                token: token,
                acceptedKind: business
                    ? BoardingTokenKind.worker
                    : BoardingTokenKind.shuttle,
                // Sonuç tarafın tarama ekranının sağlayıcılarına yazılıyor;
                // bağlam rota sayfası açık kaldıkça geçerli.
                submit: (token, capturedAt) => business
                    ? BShuttleScanPage.submitFromLink(
                        context,
                        token,
                        capturedAt,
                      )
                    : WorkerBoardingScanPage.submitFromLink(
                        context,
                        token,
                        capturedAt,
                      ),
              ),
              builder: (context, viewModel) => BoardingLinkPage(
                viewModel: viewModel,
                homeRoute: business ? '/business/home' : '/jobs',
              ),
            ),
          );
        },
      ),

      GoRoute(
        path: EmployeeRoutes.boardingQr,
        pageBuilder: (context, state) {
          final query = state.uri.queryParameters;
          final direction =
              ShuttleDirection.fromCode(query['direction']) ??
              ShuttleDirection.outbound;
          return _page(
            state,
            ViewModelHost(
              create: (_) => BoardingQrViewModel(
                load: () => TransportService().fetchWorkerQr(
                  query['assignmentId'] ?? '',
                  direction: direction,
                ),
              ),
              builder: (context, viewModel) => WorkerBoardingQrPage(
                viewModel: viewModel,
                direction: direction,
              ),
            ),
          );
        },
      ),
      GoRoute(
        path: EmployeeRoutes.boardingScan,
        pageBuilder: (context, state) {
          final query = state.uri.queryParameters;
          return _page(
            state,
            ViewModelHost(
              create: (context) => WorkerBoardingScanViewModel(
                submitter: WorkerBoardingSubmitter(
                  queue: context.read<BoardingQueueProvider>(),
                  users: context.read<UserRepository>(),
                ),
                assignmentId: query['assignmentId'],
                direction: ShuttleDirection.fromCode(query['direction']),
                expectedShuttleId: query['shuttleId'],
              ),
              builder: (context, viewModel) =>
                  WorkerBoardingScanPage(viewModel: viewModel),
            ),
          );
        },
      ),
      GoRoute(
        path: BusinessRoutes.shuttleBoardings,
        pageBuilder: (context, state) {
          final query = state.uri.queryParameters;
          return _page(
            state,
            ViewModelHost(
              create: (context) => BShuttleBoardingsViewModel(
                shuttleId: query['shuttleId'] ?? '',
                shuttleName: query['name'],
              ),
              builder: (context, viewModel) =>
                  BShuttleBoardingsPage(viewModel: viewModel),
            ),
          );
        },
      ),
      GoRoute(
        path: BusinessRoutes.shuttleQr,
        pageBuilder: (context, state) {
          final query = state.uri.queryParameters;
          return _page(
            state,
            ViewModelHost(
              create: (_) => BShuttleQrViewModel(
                shuttleId: query['shuttleId'] ?? '',
                shuttleName: query['name'],
              ),
              builder: (context, viewModel) =>
                  BShuttleQrPage(viewModel: viewModel),
            ),
          );
        },
      ),
      GoRoute(
        path: BusinessRoutes.shuttleScan,
        pageBuilder: (context, state) {
          final query = state.uri.queryParameters;
          return _page(
            state,
            ViewModelHost(
              create: (context) => BShuttleScanViewModel(
                shuttleId: query['shuttleId'] ?? '',
                shuttleName: query['name'],
              ),
              builder: (context, viewModel) =>
                  BShuttleScanPage(viewModel: viewModel),
            ),
          );
        },
      ),

      GoRoute(
        path: '/company-invitation',
        pageBuilder: (context, state) => _page(
          state,
          ViewModelHost(
            create: (context) => CompanyInvitationViewModel(
              invitationId: state.uri.queryParameters['id'] ?? '',
              users: context.read<UserRepository>(),
            ),
            builder: (context, viewModel) =>
                CompanyInvitationPage(viewModel: viewModel),
          ),
        ),
      ),

      GoRoute(
        path: '/business/chat-detail',
        pageBuilder: (context, state) {
          final chat = state.extra as Conversation;
          return _page(
            state,
            ViewModelHost(
              create: (context) => ChatViewModel(
                chat: chat,
                asEmployer: true,
                users: context.read<UserRepository>(),
              ),
              builder: (context, viewModel) => BChatPage(viewModel: viewModel),
            ),
          );
        },
      ),

      // Çalışan kabuğu. Sekmeleri `ShellPage` kendi `PageView`'ında kuruyor;
      // rotalar yer tutucu çiziyor ve `child` görünmez yerleştiriliyor. Hiç
      // yerleştirilmezse kabuk navigator'ı kurulmaz ve Android geri hareketi
      // null hatasıyla patlar.
      ShellRoute(
        builder: (context, state, child) => ShellPage(child: child),
        routes: [
          for (final path in [
            '/explore',
            '/jobs',
            '/chat',
            EmployeeRoutes.ownProfile,
          ])
            GoRoute(
              path: path,
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: ShellPage.tabPlaceholder),
            ),
        ],
      ),
    ],
  );
}
