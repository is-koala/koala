import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/jobs/presentation/providers/apply_provider.dart';
import 'package:koala/employee/features/jobs/presentation/providers/job_alerts_provider.dart';
import 'package:koala/employee/features/jobs/presentation/providers/review_provider.dart';
import 'package:koala/employee/features/jobs/presentation/providers/saved_jobs_provider.dart';
import 'package:koala/employee/features/jobs/presentation/providers/timesheet_queue_provider.dart';
import 'package:koala/employee/features/profile/presentation/providers/availability_provider.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/employee/features/settings/presentation/providers/identity_review_provider.dart';
import 'package:koala/product/providers/notification_provider.dart';
import 'package:koala/product/theme/theme_provider.dart';
import 'package:koala/product/viewmodels/settings_viewmodel.dart';
import 'package:provider/provider.dart';

/// Çalışan ayarlarının modeli; çıkışta çalışan tarafının sağlayıcılarını
/// temizler. [signOut] testte çıkışı ağ olmadan sürmek için.
SettingsViewModel employeeSettingsViewModel(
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
      context.read<ApplyProvider>().clear,
      context.read<SavedJobsProvider>().clear,
      context.read<JobAlertsProvider>().clear,
      context.read<ReviewProvider>().clear,
    ],
  );
}
