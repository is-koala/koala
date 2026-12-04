import 'package:material_ui/material_ui.dart';
import 'package:koala/business/features/home/models/b_job_post.dart';
import 'package:koala/business/features/home/models/create_job_request.dart';
import 'package:koala/employee/features/home/models/job.dart';
import 'package:koala/employee/features/home/models/job_detail.dart';
import 'package:koala/business/features/home/services/employer_job_service.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// İşverenin ilanları ve başvuruları.
///
/// İlan özeti (sayı dâhil) `GET /users/me/jobs`'tan; başvuranlar ilan ilan
/// [ensureApplicants] ile, gerektiğinde. Liste bu isteği hiç atmıyor.
///
/// **Liste ile yönetilen ilan aynı küme değil:** liste yalnız kullanıcının
/// açtığı ilk sayfayı getiriyor, sunucu ise şirket ilanının başvurularını her
/// yetkiliye açıyor. İlan detayı bunları [adoptJob] ile benimsiyor; benimsenen
/// ilan liste ve sayaçlarda görünmez.
///
/// Yükleniyor/hata durumu ekranındır; ilan başına başvuran durumu [BJobPost]'ta.
class BJobsRepository extends ChangeNotifier {
  BJobsRepository({EmployerJobService? service})
    : _service = service ?? EmployerJobService();

  final EmployerJobService _service;

  List<BJobPost> _jobPosts = const [];

  /// Benimsenen ilanlar; ayrı, çünkü [load] listeyi baştan kurup bunları
  /// düşürürdü.
  final Map<String, BJobPost> _adoptedPosts = {};
  bool _hasLoaded = false;
  Future<Result<void>>? _loading;
  int _nextLoadRequestId = 0;
  int? _latestLoadRequestId;

  /// Çıkıştan sonra dönen istekler yeni oturuma yazmasın.
  int _generation = 0;

  List<BJobPost> get allPosts => List.unmodifiable(_jobPosts);

  List<BJobPost> get activePosts =>
      _jobPosts.where((post) => post.isActive).toList();

  List<BJobPost> get pastPosts =>
      _jobPosts.where((post) => !post.isActive).toList();

  /// Liste sunucudan en az bir kez alındı.
  bool get hasLoaded => _hasLoaded;

  /// Aktif ilanlara gelen toplam; yanıtlanmışlar dâhil.
  int get totalApplicantCount =>
      activePosts.fold<int>(0, (sum, post) => sum + post.job.applicationCount);

  /// İlan listesini çeker; daha önce çekildiyse [force] olmadan ağa çıkmaz.
  /// [force] süren yüklemeyi beklemez, yenisini atar; en son atılanın yanıtı
  /// yazılır.
  Future<Result<void>> load({bool force = false}) {
    if (_hasLoaded && !force) return Future.value(const Result.ok(null));
    final pending = _loading;
    if (pending != null && !force) return pending;

    late final Future<Result<void>> loading;
    loading = _fetch().whenComplete(() {
      if (identical(_loading, loading)) _loading = null;
    });
    return _loading = loading;
  }

  Future<Result<void>> _fetch() async {
    final generation = _generation;
    final requestId = ++_nextLoadRequestId;
    _latestLoadRequestId = requestId;

    final result = await Result.guard(_service.fetchMyJobs);
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    // Daha yeni bir yükleme atıldı; listeyi o yazar.
    if (_latestLoadRequestId != requestId) return const Result.ok(null);

    switch (result) {
      case Ok(value: final page):
        // Başvuran isteği listeden sonra bitmiş olabilir; yanıt anındaki durum
        // birleştirilir.
        final currentPosts = {
          ..._adoptedPosts,
          for (final post in _jobPosts) post.job.id: post,
        };
        _jobPosts = [
          for (final job in page.jobs)
            currentPosts[job.id]?.withJob(job) ?? BJobPost(job: job),
        ];
        // Liste ilanı kendisi getiriyorsa benimsenmiş kopya ikinci kayıt
        // kalmasın.
        final listedJobIds = {for (final post in _jobPosts) post.job.id};
        _adoptedPosts.removeWhere((jobId, _) => listedJobIds.contains(jobId));
        final retainedJobIds = {...listedJobIds, ..._adoptedPosts.keys};
        _pendingApplicantRequests.removeWhere(
          (jobId, _) => !retainedJobIds.contains(jobId),
        );
        _hasLoaded = true;
        notifyListeners();
        return const Result.ok(null);
      case Failure(:final error):
        return Result.failure(error);
    }
  }

  /// Eski yanıt yeni denemenin sonucunu ezmesin diye istek kimliği.
  final Map<String, int> _pendingApplicantRequests = {};
  int _nextApplicantRequestId = 0;

  String? applicantErrorFor(String jobId) =>
      getPostByJobId(jobId)?.applicantsError;

  /// Başvuranları gerekiyorsa çeker; ikinci çağrı zararsız. Alınamazsa eldeki
  /// liste korunur, hata ilan bazında tutulur.
  Future<void> ensureApplicants(String jobId, {bool force = false}) async {
    final post = getPostByJobId(jobId);
    if (post == null) return;
    if (post.applicantsLoaded && !force) return;
    if (post.applicantsError != null && !force) return;
    if (_pendingApplicantRequests.containsKey(jobId) && !force) return;

    final generation = _generation;
    final requestId = ++_nextApplicantRequestId;
    _pendingApplicantRequests[jobId] = requestId;

    _updatePost(jobId, (post) => post.startApplicantLoad());
    notifyListeners();

    try {
      final applicants = await _service.fetchApplicants(jobId);
      if (generation != _generation ||
          _pendingApplicantRequests[jobId] != requestId) {
        return;
      }

      // Bu arada liste yenilenmiş olabilir.
      _updatePost(jobId, (post) => post.completeApplicantLoad(applicants));
    } on ApiException catch (error) {
      if (generation != _generation ||
          _pendingApplicantRequests[jobId] != requestId) {
        return;
      }
      _updatePost(jobId, (post) => post.failApplicantLoad(error.message));
    } finally {
      if (generation == _generation &&
          _pendingApplicantRequests[jobId] == requestId) {
        _pendingApplicantRequests.remove(jobId);
        notifyListeners();
      }
    }
  }

  void _updatePost(String jobId, BJobPost Function(BJobPost post) update) {
    final index = _jobPosts.indexWhere((post) => post.job.id == jobId);
    if (index != -1) {
      _jobPosts = [..._jobPosts];
      _jobPosts[index] = update(_jobPosts[index]);
      return;
    }

    final adopted = _adoptedPosts[jobId];
    if (adopted != null) _adoptedPosts[jobId] = update(adopted);
  }

  /// Listede olmayan ilanı benimser; benimsendiyse `true`. Şirket ilanıysa ya
  /// da ilanı [viewerId] açtıysa benimsenir; başkasının bireysel ilanının
  /// başvurularını sunucu zaten vermez. Yeniden benimsemede başvuranlar
  /// korunur.
  bool adoptJob(JobDetail detail, {required String? viewerId}) {
    if (_jobPosts.any((post) => post.job.id == detail.id)) return false;

    final isCompanyJob = detail.employerType == JobEmployerType.company;
    final openedByViewer = viewerId != null && detail.creator?.id == viewerId;
    if (!isCompanyJob && !openedByViewer) return false;

    final summary = detail.toSummary();
    _adoptedPosts[detail.id] =
        _adoptedPosts[detail.id]?.withJob(summary) ?? BJobPost(job: summary);
    notifyListeners();
    return true;
  }

  /// Başarıda açılan ilan döner; ulaşım planı ilanın kimliğiyle ayrı yazılıyor
  /// (#197).
  Future<Result<JobDetail>> createJobPost(
    CreateJobRequest request, {
    String? companyId,
  }) {
    return _mutate(() => _service.createJob(request, companyId: companyId));
  }

  Future<Result<void>> closePost(String jobId) {
    return _mutate(() => _service.closeJob(jobId));
  }

  /// Devam eden atama varsa sunucu reddeder; mesaj sonuçta.
  Future<Result<void>> cancelPost(String jobId) {
    return _mutate(() => _service.cancelJob(jobId));
  }

  /// Başarıdan sonra liste yenilenir; yenileme düşerse değişiklik yine
  /// yapılmıştır, sonuç başarılı kalır.
  Future<Result<T>> _mutate<T>(
    Future<T> Function() call, {
    String? refreshApplicantsOf,
  }) async {
    final generation = _generation;
    final result = await Result.guard(call);
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    if (result is Failure) return result;
    await load(force: true);
    if (refreshApplicantsOf != null && generation == _generation) {
      await ensureApplicants(refreshApplicantsOf, force: true);
    }
    if (generation != _generation) {
      return const Result.failure(ApiException.sessionChanged);
    }
    return result;
  }

  /// Kabul bir atama açar ve çalışanın onayını bekler; ilan kapanmaz. [jobId]
  /// yalnız başvuranları tazelemek için.
  Future<Result<void>> approveApplicant({
    required String jobId,
    required String applicationId,
  }) {
    return _mutate(
      () => _service.acceptApplication(applicationId),
      refreshApplicantsOf: jobId,
    );
  }

  /// [reason] çalışanın gördüğü gerekçe.
  Future<Result<void>> rejectApplicant({
    required String jobId,
    required String applicationId,
    String? reason,
  }) {
    return _mutate(
      () => _service.rejectApplication(applicationId, reason: reason),
      refreshApplicantsOf: jobId,
    );
  }

  /// Listedeki kayıt benimsenmiş kopyadan önce gelir.
  BJobPost? getPostByJobId(String jobId) {
    for (final post in _jobPosts) {
      if (post.job.id == jobId) return post;
    }
    return _adoptedPosts[jobId];
  }

  void clear() {
    _generation++;
    _jobPosts = const [];
    _adoptedPosts.clear();
    _latestLoadRequestId = null;
    _loading = null;
    _pendingApplicantRequests.clear();
    _hasLoaded = false;
    notifyListeners();
  }
}
