import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:koala/employee/features/home/presentation/providers/page_provider.dart';
import 'package:koala/employee/features/jobs/presentation/pages/my_jobs_page.dart';
import 'package:koala/employee/features/jobs/presentation/pages/saved_jobs_page.dart';
import 'package:koala/employee/features/jobs/presentation/providers/apply_provider.dart';
import 'package:koala/employee/features/jobs/presentation/providers/review_provider.dart';
import 'package:koala/employee/features/jobs/presentation/providers/saved_jobs_provider.dart';
import 'package:koala/employee/features/jobs/presentation/providers/timesheet_queue_provider.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/my_jobs_viewmodel.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/saved_jobs_viewmodel.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/product/widgets/view_model_host.dart';

class JobsPage extends StatefulWidget {
  const JobsPage({super.key});

  @override
  State<JobsPage> createState() => _JobsPageState();
}

class _JobsPageState extends State<JobsPage>
    with AutomaticKeepAliveClientMixin<JobsPage> {
  late PageController _pageController;

  /// Bir kez kurulur; İşlerim'in ViewModel'i sekmeyle birlikte yaşar.
  final List<Widget> _pages = [
    ViewModelHost(
      create: (context) => MyJobsViewModel(
        applications: context.read<ApplyProvider>(),
        reviews: context.read<ReviewProvider>(),
        users: context.read<UserProvider>(),
        timesheetQueue: context.read<TimesheetQueueProvider?>(),
      ),
      builder: (context, viewModel) => MyJobsPage(viewModel: viewModel),
    ),
    ViewModelHost(
      create: (context) =>
          SavedJobsViewModel(savedJobs: context.read<SavedJobsProvider>()),
      builder: (context, viewModel) => SavedJobsPage(viewModel: viewModel),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Consumer<PageProvider>(
      builder: (context, pageProvider, child) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_pageController.hasClients) {
            _pageController.jumpToPage(
              pageProvider.jobsViewType == JobsViewType.home ? 0 : 1,
            );
          }
        });

        return PageView(
          controller: _pageController,
          physics:
              const NeverScrollableScrollPhysics(), // Sadece programmatik geçiş
          children: _pages,
        );
      },
    );
  }

  @override
  bool get wantKeepAlive => true;
}
