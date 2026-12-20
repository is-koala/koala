# MVVM geçişi — ilerleme

Karar: [ADR-0008](../adr/0008-adopt-flutter-recommended-mvvm.md). Kurallar: CONTRIBUTING.md → *Mimari*. Dal `refactor/mvvm-foundation`, PR is-koala/koala#236.

Sıra: kabuktaki çalışan sekmeleri → detay akışları → işveren tarafı → hesap/ayarlar/kimlik/giriş → global sağlayıcıların repository'ye dönüşmesi.

Verisi ve eylemi olmayan, yalnız çizen ekran (ör. statik bilgi sayfası, yalnız yönlendiren kabuk) ViewModel almaz; tabloda `gerekmez` yazar.

Durum: `bitti` · `sırada` · `gerekmez`

| Ekran | Satır | Durum | Not |
| --- | --- | --- | --- |
| `b_shell_page.dart` | 106 | gerekmez | İşveren sekme kabuğu; durum sekmelerde |
| `b_chat_list_page.dart` | 271 | bitti | ChatListViewModel (çalışanla ortak) |
| `b_chat_page.dart` | 140 | bitti | ortak `ChatViewModel` + `ChatThreadView` karışımı |
| `b_applications_page.dart` | 283 | bitti | BApplicationsViewModel (eski BApplicationInboxProvider) |
| `b_company_address_page.dart` | 63 | gerekmez | MapFirstAddressViewModel'i şirket adresi kaydıyla kurar |
| `b_company_contacts_page.dart` | 164 | bitti | BCompanyContactsViewModel |
| `b_company_gallery_page.dart` | 197 | bitti | BCompanyGalleryViewModel |
| `b_company_info_page.dart` | 662 | bitti | BCompanyInfoViewModel |
| `b_create_page.dart` | 773 | bitti | BCreateViewModel |
| `b_home_page.dart` | 934 | bitti | BHomeViewModel |
| `b_job_detail_page.dart` | 1728 | bitti | BJobDetailViewModel |
| `b_job_templates_page.dart` | 193 | bitti | BJobTemplatesViewModel |
| `b_notifications_page.dart` | 22 | bitti | ortak `NotificationsViewModel` → `NotificationView` |
| `b_payment_result_page.dart` | 138 | bitti | BPaymentResultViewModel |
| `b_posts_page.dart` | 723 | bitti | BPostsViewModel |
| `b_profile_page.dart` | 570 | bitti | BProfileViewModel |
| `b_settings_page.dart` | 146 | bitti | SettingsViewModel (ortak) |
| `b_talent_pool_page.dart` | 198 | bitti | BTalentPoolViewModel |
| `b_user_profile_page.dart` | 450 | bitti | BUserProfileViewModel |
| `b_shuttle_boardings_page.dart` | 265 | bitti | BShuttleBoardingsViewModel |
| `b_shuttle_editor_page.dart` | 228 | bitti | BShuttleEditorViewModel |
| `b_shuttle_qr_page.dart` | 170 | bitti | `BShuttleQrViewModel`, QR'ı `BoardingQrViewModel` |
| `b_shuttle_scan_page.dart` | 156 | bitti | BShuttleScanViewModel |
| `b_stop_editor_page.dart` | 96 | bitti | BStopEditorViewModel |
| `b_transport_plan_page.dart` | 275 | bitti | BTransportPlanViewModel |
| `auth_page.dart` | 78 | gerekmez | Yalnız giriş/kayıt arasında yönlendirir |
| `company_informations_page.dart` | 241 | bitti | CompanyInformationsViewModel |
| `creating_password_page.dart` | 251 | bitti | CreatingPasswordViewModel |
| `email_verification_link_page.dart` | 54 | gerekmez | Statik bilgi ekranı |
| `email_verification_pending_page.dart` | 63 | gerekmez | Statik bilgi ekranı |
| `employer_type_page.dart` | 76 | gerekmez | Yalnız yönlendirir |
| `forgot_password_page.dart` | 62 | bitti | ForgotPasswordViewModel |
| `login_page.dart` | 121 | bitti | LoginViewModel |
| `onboarding_page.dart` | 264 | bitti | OnboardingViewModel |
| `register_page.dart` | 116 | bitti | RegisterViewModel |
| `register_type_page.dart` | 140 | bitti | RegisterTypeViewModel |
| `reset_password_page.dart` | 76 | bitti | ResetPasswordViewModel |
| `splash_page.dart` | 88 | bitti | SplashViewModel |
| `chat_list_page.dart` | 163 | bitti | ChatListViewModel |
| `chat_page.dart` | 139 | bitti | ortak `ChatViewModel` + `ChatThreadView` karışımı |
| `company_detail_page.dart` | 529 | bitti | `CompanyDetailViewModel`; ilanlar Future değil durum |
| `explore_page.dart` | 60 | gerekmez | Yalnız harita/liste arasında geçer; iki ViewModel'i kurar |
| `list_explore_page.dart` | 503 | bitti | ListExploreViewModel |
| `map_explore_page.dart` | 353 | bitti | MapExploreViewModel (eski MapExploreController); SearchProvider kalktı |
| `shared_job_page.dart` | 46 | bitti | `SharedJobViewModel` |
| `shell_page.dart` | 264 | gerekmez | Sekme kabuğu; durum `PageProvider`'da |
| `apply_page.dart` | 460 | bitti | ApplyViewModel |
| `earnings_page.dart` | 264 | bitti | `EarningsViewModel` |
| `job_alert_form_page.dart` | 188 | bitti | `JobAlertFormViewModel`; metin alanları ekranda |
| `job_alerts_page.dart` | 171 | bitti | `JobAlertsViewModel` |
| `jobs_page.dart` | 55 | gerekmez | Yalnız İşlerim/kaydedilenler arasında geçer |
| `my_jobs_page.dart` | 1141 | bitti | MyJobsViewModel + WorkActions |
| `review_page.dart` | 431 | bitti | `ReviewViewModel` |
| `saved_jobs_page.dart` | 200 | bitti | `SavedJobsViewModel` |
| `work_detail_page.dart` | 838 | bitti | WorkDetailViewModel + WorkActions |
| `worker_boarding_qr_page.dart` | 167 | bitti | ortak `BoardingQrViewModel` (eski `BoardingQrController`) |
| `worker_boarding_scan_page.dart` | 155 | bitti | `WorkerBoardingScanViewModel` |
| `company_invitation_page.dart` | 136 | bitti | `CompanyInvitationViewModel` |
| `notifications_page.dart` | 21 | bitti | ortak `NotificationsViewModel` → `NotificationView` |
| `availability_page.dart` | 248 | bitti | `AvailabilityViewModel` |
| `followed_companies_page.dart` | 217 | bitti | `FollowedCompaniesViewModel` |
| `profile_page.dart` | 581 | bitti | ProfileViewModel |
| `public_profile_page.dart` | 285 | bitti | `PublicProfileViewModel`; rota argümanı `PublicProfileArgs.fromRoute` |
| `identity_chip_page.dart` | 355 | bitti | IdentityChipViewModel |
| `identity_documents_page.dart` | 291 | bitti | IdentityDocumentsViewModel |
| `identity_verification_page.dart` | 192 | bitti | IdentityVerificationViewModel |
| `settings_page.dart` | 133 | bitti | SettingsViewModel (ortak) |
| `account_deletion_page.dart` | 39 | bitti | `AccountDeletionViewModel` → `AccountDeletionView` |
| `account_info_page.dart` | 305 | bitti | AccountInfoViewModel |
| `address_page.dart` | 52 | gerekmez | MapFirstAddressViewModel'i kullanıcı adresi kaydıyla kurar |
| `blocked_users_page.dart` | 21 | bitti | `BlockedUsersViewModel` → `BlockedUsersView` |
| `change_password_page.dart` | 92 | bitti | `ChangePasswordViewModel`; istemci doğrulaması `Failure(validation)` |
| `notification_preferences_page.dart` | 153 | bitti | `NotificationPreferencesViewModel` |
| `reports_page.dart` | 19 | bitti | `ReportsViewModel` → `ReportView` |
| `session_detail_page.dart` | 289 | bitti | `SessionDetailViewModel` |
| `sessions_page.dart` | 25 | bitti | `SessionsViewModel` → `SessionView` |
| `verification_code_page.dart` | 137 | bitti | `VerificationCodeViewModel`; sayaçlar ViewModel'de |
| `dispute_page.dart` | 149 | bitti | DisputeViewModel (eski sayfa sağlayıcısı) |
| `boarding_link_page.dart` | 125 | bitti | BoardingLinkViewModel |
| `map_first_address_page.dart` | 703 | bitti | MapFirstAddressViewModel (eski MapFirstAddressController) |

## Sağlayıcılar → repository

| Sağlayıcı | Durum | Not |
| --- | --- | --- |
| `JobGalleryProvider` | bitti | gerekmez: tek bölümün durumu; `JobGalleryViewModel` (`product/viewmodels/`), global değil |
| `BJobsProvider` | bitti | `BJobsRepository` (`business/features/home/repositories/`); `load` ve değişiklikler `Result` döndürür; ilan başına başvuran durumu `BJobPost`'ta |
| `BCompanyProvider` | bitti | `BCompanyRepository` (`business/features/home/repositories/`); `load` şirket ve istatistik hatasını ayrı döndürür, yazmalar `Result` |
| `BTalentPoolProvider` | bitti | `BTalentPoolRepository` (`business/features/home/repositories/`); `ensureMembership` ve değişiklikler `Result` döndürür |
| `BJobTemplatesProvider` | bitti | `BJobTemplatesRepository` (`business/features/home/repositories/`); `load`/`createFromJob`/`delete` `Result` döndürür |
| `NotificationProvider` | bitti | `NotificationRepository` (`product/repositories/`); gösterge ve hata `NotificationsViewModel`'de |
| `ApplyProvider` | bitti | `ApplyRepository` (`jobs/repositories/`); `load`, `applyToJob`, `withdraw` `Result` döndürür |
| `AvailabilityProvider` | bitti | `AvailabilityRepository` (`profile/repositories/`); kayıt ve taslak depoda, kaydetme/hata ViewModel'lerde |
| `ReviewProvider` | bitti | `ReviewRepository` (`jobs/repositories/`); `submitReview` `Result` döndürür, gönderme göstergesi `ReviewViewModel`'de |
| `JobSearchProvider` | bitti | gerekmez: tek ekranın durumu; `JobSearch` (`home/presentation/viewmodels/`) `ListExploreViewModel`'in, global değil |
| `JobAlertsProvider` | bitti | `JobAlertsRepository` (`jobs/repositories/`); kaydet/sil `Result` döndürür, hata metni sonuçta |
| `UserProvider` | bitti | `UserRepository` (`profile/repositories/`); bayrak yok, her çağrı `Result`, `ensure()` eldekini verir |
| `JobCategoryProvider` | bitti | `JobCategoryRepository` (`home/repositories/`); `load` `Result` döndürür, `hasLoaded` yalnız başarıda |
| `IdentityReviewProvider` | bitti | `IdentityReviewRepository` (`settings/repositories/`); `load` `Result` döndürür |
| `SavedJobsProvider` | bitti | `SavedJobsRepository` (`jobs/repositories/`); `load`/`toggleSave` `Result` döndürür |
| `ThemeProvider` | gerekmez | uygulama ayarı; ekran durumu taşımıyor |
| `PageProvider` | gerekmez | çalışan kabuğunun sekme ve harita/liste seçimi |
| `BPageProvider` | gerekmez | işveren kabuğunun sekmesi |
| `MapsAvailability` | gerekmez | yerel tarafın harita anahtarı cevabı; bir kez çözülür |
| `TimesheetQueueProvider` | gerekmez | çevrimdışı mesai kuyruğu; açılışta boşalır, ekran bayrağı yok |
| `BoardingQueueProvider` | gerekmez | çevrimdışı biniş kuyruğu; aynı gerekçe |
