import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/chat/presentation/pages/chat_list_page.dart';
import 'package:koala/employee/features/chat/presentation/viewmodels/chat_list_viewmodel.dart';
import 'package:koala/employee/features/home/presentation/pages/explore_pages/explore_page.dart';
import 'package:koala/employee/features/home/presentation/providers/page_provider.dart';
import 'package:koala/employee/features/jobs/presentation/pages/jobs_page.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/employee/features/profile/presentation/pages/profile_page.dart';
import 'package:koala/employee/features/profile/presentation/providers/availability_provider.dart';
import 'package:koala/employee/features/profile/presentation/viewmodels/profile_viewmodel.dart';
import 'package:koala/employee/features/settings/presentation/providers/identity_review_provider.dart';
import 'package:koala/product/constants/app_shadows.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/widgets/navbar_item.dart';
import 'package:koala/product/widgets/view_model_host.dart';
import 'package:provider/provider.dart';

class ShellPage extends StatefulWidget {
  final Widget child;

  const ShellPage({super.key, required this.child});

  /// Kabuk rotalarının boş sayfası; içerik [ShellPage]'in `PageView`'ında.
  static const Widget tabPlaceholder = SizedBox.shrink();

  @override
  State<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends State<ShellPage> {
  int _selectedIndex = 0;
  late PageController _pageController;

  /// Bir kez kurulur; `PageView` sekmeleri canlı tutar, ViewModel'ler de
  /// sekmeyle birlikte yaşar.
  final List<Widget> _pages = [
    const ExplorePage(),
    const JobsPage(),
    ViewModelHost(
      create: (context) =>
          ChatListViewModel(users: context.read<UserProvider>()),
      builder: (context, viewModel) => ChatListPage(viewModel: viewModel),
    ),
    ViewModelHost(
      create: (context) => ProfileViewModel(
        users: context.read<UserProvider>(),
        availability: context.read<AvailabilityProvider>(),
        identityReview: context.read<IdentityReviewProvider>(),
      ),
      builder: (context, viewModel) => ProfilePage(viewModel: viewModel),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    // Başvuru, profil ve sohbet `/users/me`'ye dayanıyor; kabuk açılınca
    // arkada yüklenir ki o ekranlar boş gösterge ile açılmasın.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final users = context.read<UserProvider?>();
      if (users != null && users.user == null) users.load(silent: true);
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onItemTapped(int index, String path) {
    if (index == 0) {
      final pageProvider = Provider.of<PageProvider>(context, listen: false);

      if (_selectedIndex != 0) {
        // Başka sekmeden gelince harita.
        pageProvider.setExploreViewToMap();
      } else {
        // Zaten buradaysa görünümü değiştir.
        pageProvider.toggleExploreView();
      }
    }

    if (index == 1) {
      final pageProvider = Provider.of<PageProvider>(context, listen: false);

      if (_selectedIndex != 1) {
        // Başka sekmeden gelince ana görünüm.
        pageProvider.setJobsViewType(JobsViewType.home);
      } else {
        // Zaten buradaysa görünümü değiştir.
        pageProvider.toggleJobsView();
      }
    }

    setState(() {
      _selectedIndex = index;
    });

    _pageController.jumpToPage(index);

    context.go(path);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final location = GoRouterState.of(context).matchedLocation;
    int newIndex = 0;
    switch (location) {
      case '/explore':
        newIndex = 0;
        break;
      case '/jobs':
        newIndex = 1;
        break;
      case '/chat':
        newIndex = 2;
        break;
      case '/profile':
        newIndex = 3;
        break;
    }

    if (_selectedIndex != newIndex) {
      setState(() {
        _selectedIndex = newIndex;
      });

      if (_pageController.hasClients) {
        _pageController.animateToPage(
          newIndex,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
    }
  }

  bool _showsMap(BuildContext context) =>
      _selectedIndex == 0 &&
      context.watch<PageProvider>().exploreViewType == ExploreViewType.map;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      extendBody: true,
      body: Stack(
        children: [
          PageView(
            controller: _pageController,
            physics: const NeverScrollableScrollPhysics(), // Sadece programmatik geçiş
            children: _pages,
          ),
          // Kabuk navigator'ı görünmez ama ağaçta; geri tuşu onu okuyor.
          Offstage(child: widget.child),
          // Haritada çizilmez: geçiş haritanın altını ve Google logosunu
          // örtüyordu.
          if (!_showsMap(context))
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                // Son satır navbar'ın altında sertçe kesilmesin; tam opak bant
                // çiziyordu.
                child: Container(
                  height: AppSizes.navBar,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        context.backgroundColor.withValues(alpha: 0.0),
                        context.backgroundColor.withValues(
                          alpha: AppSizes.navBarFadeMaxAlpha,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: Padding(
        padding: AppPadding.bottomNavBarPadding,
        child: Center(
          heightFactor: 1.0,
          child: SizedBox(
            width: AppSizes.navBarWidth,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: AppRadius.stadiumCircular,
                color: context.accentColor,
                boxShadow: AppShadows.floating,
              ),
              child: Padding(
                padding: AppPadding.navBarContent,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    NavItem(
                      index: 0,
                      unSelectedIcon: _selectedIndex == 0
                          ? (context.watch<PageProvider>().exploreViewType ==
                                    ExploreViewType.map
                                ? AppIcons.navigation
                                : AppIcons.menu)
                          : AppIcons.navigation,
                      selectedIcon: _selectedIndex == 0
                          ? (context.watch<PageProvider>().exploreViewType ==
                                    ExploreViewType.map
                                ? AppIcons.navigation
                                : AppIcons.menu)
                          : AppIcons.navigation,
                      isSelected: _selectedIndex == 0,
                      onTap: () => _onItemTapped(0, '/explore'),
                    ),
                    NavItem(
                      index: 1,
                      unSelectedIcon: _selectedIndex == 1
                          ? (context.watch<PageProvider>().jobsViewType ==
                                    JobsViewType.home
                                ? AppIcons.work
                                : AppIcons.bookmark)
                          : AppIcons.work,
                      selectedIcon: _selectedIndex == 1
                          ? (context.watch<PageProvider>().jobsViewType ==
                                    JobsViewType.home
                                ? AppIcons.work
                                : AppIcons.bookmark)
                          : AppIcons.work,
                      isSelected: _selectedIndex == 1,
                      onTap: () => _onItemTapped(1, '/jobs'),
                    ),
                    NavItem(
                      index: 2,
                      unSelectedIcon: AppIcons.chat,
                      selectedIcon: AppIcons.chat,
                      isSelected: _selectedIndex == 2,
                      onTap: () => _onItemTapped(2, '/chat'),
                    ),
                    NavItem(
                      index: 3,
                      unSelectedIcon: AppIcons.user,
                      selectedIcon: AppIcons.user,
                      isSelected: _selectedIndex == 3,
                      onTap: () => _onItemTapped(3, '/profile'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
