import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/company_detail/models/company.dart';
import 'package:koala/employee/features/company_detail/services/company_service.dart';
import 'package:koala/employee/features/home/models/job.dart';
import 'package:koala/employee/features/home/services/job_service.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// Şirket detayının durumu. Ekran kaydı kendisi çekiyor: ilan, iş ya da
/// sohbetten gelinebiliyor ve elde çoğu zaman yalnız kimlik var.
class CompanyDetailViewModel extends ChangeNotifier {
  CompanyDetailViewModel({
    required this.companyId,
    CompanyService? companyService,
    JobService? jobService,
  }) : _companyService = companyService ?? CompanyService(),
       _jobService = jobService ?? JobService();

  final String companyId;
  final CompanyService _companyService;
  final JobService _jobService;

  Company? _company;
  bool _isLoading = true;
  String? _errorMessage;
  bool _isTogglingFollow = false;
  bool _showAllJobs = false;
  List<Job>? _jobs;
  bool _jobsFailed = false;
  bool _disposed = false;

  Company? get company => _company;

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  bool get isTogglingFollow => _isTogglingFollow;

  bool get showAllJobs => _showAllJobs;

  /// `null`: ilanlar henüz gelmedi ya da alınamadı ([jobsFailed]).
  List<Job>? get jobs => _jobs;

  bool get jobsFailed => _jobsFailed;

  bool get jobsLoading => _jobs == null && !_jobsFailed;

  /// Galeri, takipçi ve takip durumu aynı yanıtta; ilanlar ayrı istek.
  Future<void> load() async {
    _isLoading = _company == null;
    _errorMessage = null;
    _notify();

    try {
      final fetched = await _companyService.fetchCompany(companyId);
      if (_disposed) return;
      _company = fetched;
      _notify();
      await _loadJobs(fetched.id);
    } on ApiException catch (error) {
      _errorMessage = error.message;
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  Future<void> _loadJobs(String id) async {
    _jobsFailed = false;
    try {
      _jobs = await _jobService.fetchByCompany(id);
    } on ApiException {
      _jobs = null;
      _jobsFailed = true;
    }
  }

  /// İyimser; uçlar idempotent. Başarısızsa eski hâle dönülür ve hata ekrana
  /// döner. Başarıda mesaj yok: buton ve sayı zaten değişiyor.
  Future<Result<void>?> toggleFollow() async {
    final current = _company;
    if (current == null || _isTogglingFollow) return null;

    final willFollow = !current.isFollowing;
    _isTogglingFollow = true;
    _company = current.copyWith(
      isFollowing: willFollow,
      followerCount: current.followerCount + (willFollow ? 1 : -1),
    );
    _notify();

    final result = await Result.guard<void>(
      () => willFollow
          ? _companyService.follow(current.id)
          : _companyService.unfollow(current.id),
    );
    if (result is Failure) _company = current;
    _isTogglingFollow = false;
    _notify();
    return result;
  }

  void toggleShowAllJobs() {
    _showAllJobs = !_showAllJobs;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
