import 'package:flutter/foundation.dart';
import 'package:koala/business/features/home/models/b_job_post.dart';
import 'package:koala/business/features/home/presentation/providers/b_jobs_provider.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';

/// İlan menüsündeki bir eylemin sonucu ve gösterilecek cümle.
typedef PostActionOutcome = ({bool succeeded, String message});

/// İşverenin ilan sekmesi: aktif ve geçmiş ilanlar. İlanlar paylaşılan
/// [BJobsProvider]'da; model onu dinleyip ekrana aktarıyor.
class BPostsViewModel extends ChangeNotifier {
  BPostsViewModel({required this._users, required this._jobs}) {
    _users.addListener(notifyListeners);
    _jobs.addListener(notifyListeners);
  }

  final UserProvider _users;
  final BJobsProvider _jobs;

  List<BJobPost> get activePosts => _jobs.activePosts;

  List<BJobPost> get pastPosts => _jobs.pastPosts;

  bool get hasPosts => _jobs.allPosts.isNotEmpty;

  bool get isLoading => _jobs.isLoading;

  bool get hasLoaded => _jobs.hasLoaded;

  String? get errorMessage => _jobs.errorMessage;

  /// Birden çok şirket adına ilan açan kullanıcıda ilanın kimin adına olduğu
  /// görünmeli; diğerlerinde bilgi taşımaz.
  bool get showsCompanyName => (_users.user?.companies.length ?? 0) > 1;

  Future<void> load({bool force = false}) => _jobs.load(force: force);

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
    final closed = await _jobs.closePost(jobId);
    return closed
        ? (succeeded: true, message: 'İlan kapatıldı')
        : (
            succeeded: false,
            message: _jobs.errorMessage ?? 'İlan kapatılamadı',
          );
  }

  Future<PostActionOutcome> cancelPost(String jobId) async {
    final cancelled = await _jobs.cancelPost(jobId);
    return cancelled
        ? (succeeded: true, message: 'İlan iptal edildi')
        : (
            succeeded: false,
            message: _jobs.errorMessage ?? 'İlan iptal edilemedi',
          );
  }

  @override
  void dispose() {
    _users.removeListener(notifyListeners);
    _jobs.removeListener(notifyListeners);
    super.dispose();
  }
}
