import 'package:material_ui/material_ui.dart';
import 'package:koala/product/models/report.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/services/report_service.dart';

/// Kullanıcının şikayetleri, sayfa sayfa.
class ReportsViewModel extends ChangeNotifier {
  ReportsViewModel({ReportService? service})
    : _service = service ?? ReportService();

  final ReportService _service;

  List<Report> _reports = const [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = false;
  int _page = 0;
  String? _errorMessage;
  bool _disposed = false;

  List<Report> get reports => _reports;

  bool get isLoading => _isLoading;

  bool get hasMore => _hasMore;

  String? get errorMessage => _errorMessage;

  Future<void> load({bool silent = false}) async {
    if (!silent) _set(() => _isLoading = true);

    try {
      final page = await _service.fetchMyReports();
      _set(() {
        _reports = page.reports;
        _page = page.page;
        _hasMore = !page.last;
        _errorMessage = null;
      });
    } on ApiException catch (error) {
      _set(() => _errorMessage = error.message);
    } finally {
      _set(() => _isLoading = false);
    }
  }

  /// Sonraki sayfayı ekler. Hatada liste kalır ve sayfalama durur: eldeki
  /// şikayetleri hata ekranıyla değiştirmek bilgiyi de alırdı. Hata ekrana
  /// döner; istek gitmediyse ya da başardıysa `null`.
  Future<String?> loadMore() async {
    if (_isLoading || _isLoadingMore || !_hasMore) return null;
    _set(() => _isLoadingMore = true);

    try {
      final page = await _service.fetchMyReports(page: _page + 1);
      _set(() {
        _reports = [..._reports, ...page.reports];
        _page = page.page;
        _hasMore = !page.last;
      });
      return null;
    } on ApiException catch (error) {
      _set(() => _hasMore = false);
      return error.message;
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
