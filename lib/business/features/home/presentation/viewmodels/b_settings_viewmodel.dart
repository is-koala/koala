import 'package:material_ui/material_ui.dart';
import 'package:koala/business/features/home/presentation/providers/b_company_provider.dart';
import 'package:koala/business/features/home/presentation/providers/b_job_templates_provider.dart';
import 'package:koala/business/features/home/presentation/providers/b_jobs_provider.dart';
import 'package:koala/business/features/home/presentation/providers/b_talent_pool_provider.dart';
import 'package:koala/employee/features/jobs/presentation/providers/review_provider.dart';
import 'package:koala/employee/features/jobs/presentation/providers/timesheet_queue_provider.dart';
import 'package:koala/employee/features/profile/presentation/providers/availability_provider.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/employee/features/settings/presentation/providers/identity_review_provider.dart';
import 'package:koala/product/providers/notification_provider.dart';
import 'package:koala/product/theme/theme_provider.dart';
import 'package:koala/product/viewmodels/settings_viewmodel.dart';
import 'package:provider/provider.dart';

/// İşveren ayarlarının modeli; çıkışta işveren tarafının sağlayıcılarını
/// temizler. İşveren de değerlendirme bıraktığı için `ReviewProvider` da
/// siliniyor. [signOut] testte çıkışı ağ olmadan sürmek için.
SettingsViewModel bSettingsViewModel(
  BuildContext context, {
  Future<void> Function()? signOut,
}) {
  return SettingsViewModel(
    theme: context.read<ThemeProvider>(),
    notifications: context.read<NotificationProvider>(),
    timesheetQueue: signOut == null
        ? context.read<TimesheetQueueProvider>()
        : null,
    signOut: signOut,
    sessionResets: [
      context.read<UserProvider>().clear,
      context.read<IdentityReviewProvider>().clear,
      context.read<AvailabilityProvider>().clear,
      context.read<BJobsProvider>().clear,
      context.read<BCompanyProvider>().clear,
      context.read<BJobTemplatesProvider>().clear,
      context.read<BTalentPoolProvider>().clear,
      context.read<ReviewProvider>().clear,
    ],
  );
}
