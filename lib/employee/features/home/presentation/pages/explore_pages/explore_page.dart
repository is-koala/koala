import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:koala/employee/features/home/presentation/providers/page_provider.dart';
import 'package:koala/employee/features/home/presentation/pages/explore_pages/map_explore_page.dart';
import 'package:koala/employee/features/home/presentation/pages/explore_pages/list_explore_page.dart';
import 'package:koala/employee/features/home/presentation/providers/job_category_provider.dart';
import 'package:koala/employee/features/home/presentation/providers/job_search_provider.dart';
import 'package:koala/employee/features/home/presentation/viewmodels/list_explore_viewmodel.dart';
import 'package:koala/employee/features/home/presentation/viewmodels/map_explore_viewmodel.dart';
import 'package:koala/product/widgets/view_model_host.dart';

class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key});

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage>
    with AutomaticKeepAliveClientMixin<ExplorePage> {
  late PageController _pageController;

  /// Bir kez kurulur; ViewModel'ler sekmeyle birlikte yaşar.
  final List<Widget> _pages = [
    ViewModelHost(
      create: (_) => MapExploreViewModel(),
      builder: (context, viewModel) => MapExplorePage(viewModel: viewModel),
    ),
    ViewModelHost(
      create: (context) => ListExploreViewModel(
        search: context.read<JobSearchProvider>(),
        categories: context.read<JobCategoryProvider>(),
      ),
      builder: (context, viewModel) => ListExplorePage(viewModel: viewModel),
    ),
  ];

  @override
  void initState() {
    super.initState();
    // Sağlayıcı listeyle başlıyorsa (harita yok) ilk kare de liste olsun.
    _pageController = PageController(
      initialPage:
          context.read<PageProvider>().exploreViewType == ExploreViewType.map
          ? 0
          : 1,
    );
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
              pageProvider.exploreViewType == ExploreViewType.map ? 0 : 1,
            );
          }
        });

        return PageView(
          controller: _pageController,
          physics: const NeverScrollableScrollPhysics(),
          children: _pages,
        );
      },
    );
  }

  @override
  bool get wantKeepAlive => true;
}
