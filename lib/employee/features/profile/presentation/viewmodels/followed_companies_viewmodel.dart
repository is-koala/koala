import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/company_detail/services/company_service.dart';
import 'package:koala/employee/features/profile/models/followed_company.dart';
import 'package:koala/product/network/api_exception.dart';

/// Takip edilen şirketler, sayfa sayfa.
class FollowedCompaniesViewModel extends ChangeNotifier {
  FollowedCompaniesViewModel({CompanyService? service})
    : _service = service ?? CompanyService();

  final CompanyService _service;

  final List<FollowedCompany> _companies = [];
  int _page = 0;
  bool _isLast = true;
  bool _isLoading = true;
  bool _isLoadingMore = false;
  String? _errorMessage;
  bool _disposed = false;

  List<FollowedCompany> get companies => List.unmodifiable(_companies);

  bool get isLast => _isLast;

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  Future<void> load({bool silent = false}) async {
    if (!silent) _set(() => _isLoading = true);

    try {
      final page = await _service.fetchFollowedCompanies();
      _companies
        ..clear()
        ..addAll(page.companies);
      _page = page.page;
      _isLast = page.last;
      _errorMessage = null;
    } on ApiException catch (error) {
      _errorMessage = error.message;
    } finally {
      _set(() => _isLoading = false);
    }
  }

  Future<void> refresh() => load(silent: true);

  Future<void> loadMore() async {
    if (_isLoadingMore || _isLoading || _isLast) return;
    _set(() => _isLoadingMore = true);

    try {
      final page = await _service.fetchFollowedCompanies(page: _page + 1);
      _companies.addAll(page.companies);
      _page = page.page;
      _isLast = page.last;
    } on ApiException catch (error) {
      // Eldeki liste kalır, okumaya devam edilsin.
      _errorMessage = error.message;
    } finally {
      _set(() => _isLoadingMore = false);
    }
  }

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
