import 'package:material_ui/material_ui.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/business/features/home/models/b_job_post.dart';
import 'package:koala/business/features/home/repositories/b_jobs_repository.dart';
import 'package:koala/employee/features/profile/repositories/user_repository.dart';

/// İlan menüsündeki bir eylemin sonucu ve gösterilecek cümle.
typedef PostActionOutcome = ({bool succeeded, String message});

/// İşverenin ilan sekmesi: aktif ve geçmiş ilanlar. İlanlar paylaşılan
/// [BJobsRepository]'da; model onu dinleyip ekrana aktarıyor.
class BPostsViewModel extends ChangeNotifier {
  BPostsViewModel({required this._users, required this._jobs}) {
    _users.addListener(notifyListeners);
    _jobs.addListener(notifyListeners);
  }

  final UserRepository _users;
  final BJobsRepository _jobs;

  List<BJobPost> get activePosts => _jobs.activePosts;

  List<BJobPost> get pastPosts => _jobs.pastPosts;

  bool get hasPosts => _jobs.allPosts.isNotEmpty;

  bool get isLoading => _isLoading;
  bool _isLoading = false;

  /// Hata da olsa `true`; tekrar denemek kullanıcının kararı.
  bool get hasLoaded => _jobs.hasLoaded || _errorMessage != null;

  String? get errorMessage => _errorMessage;
  String? _errorMessage;
  bool _disposed = false;

  /// Birden çok şirket adına ilan açan kullanıcıda ilanın kimin adına olduğu
  /// görünmeli; diğerlerinde bilgi taşımaz.
  bool get showsCompanyName => (_users.user?.companies.length ?? 0) > 1;

  Future<void> load({bool force = false}) async {
    if (_isLoading && !force) return;
    _set(() {
      _isLoading = true;
      _errorMessage = null;
    });
    final result = await _jobs.load(force: force);
    _set(() {
      _isLoading = false;
      _errorMessage = result.errorOrNull?.message;
    });
  }

  /// Geçmiş ilanın satırı işi alan kişiyi gösteriyor; başvurular yalnız ekrana
  /// giren satırlar için ve henüz denenmemişse çekiliyor.
  void ensureApplicantsFor(BJobPost post) {
    if (post.applicantsLoaded ||
        post.applicantsLoading ||
        post.applicantsError != null) {
      return;
    }
    _jobs.ensureApplicants(post.job.id);
  }

  Future<void> retryApplicants(String jobId) =>
      _jobs.ensureApplicants(jobId, force: true);

  Future<PostActionOutcome> closePost(String jobId) async {
    return _outcome(await _jobs.closePost(jobId), 'İlan kapatıldı');
  }

  Future<PostActionOutcome> cancelPost(String jobId) async {
    return _outcome(await _jobs.cancelPost(jobId), 'İlan iptal edildi');
  }

  static PostActionOutcome _outcome(Result<void> result, String success) {
    return switch (result) {
      Ok() => (succeeded: true, message: success),
      Failure(:final error) => (succeeded: false, message: error.message),
    };
  }

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _users.removeListener(notifyListeners);
    _jobs.removeListener(notifyListeners);
    super.dispose();
  }
}
