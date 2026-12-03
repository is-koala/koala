import 'package:flutter/foundation.dart';
import 'package:koala/business/features/home/models/b_job_post.dart';
import 'package:koala/business/features/home/models/job_applicant.dart';
import 'package:koala/business/features/home/presentation/providers/b_jobs_provider.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';

/// "Son Başvurular" satırı: başvuran ve başvurduğu ilan.
typedef RecentApplicant = ({JobApplicant applicant, BJobPost post});

/// İşverenin ana sekmesi: karşılama, sayaçlar, son başvurular ve aktif
/// ilanlar. Kullanıcı ve ilanlar paylaşılan sağlayıcılarda; model onları
/// dinleyip ekrana aktarıyor.
class BHomeViewModel extends ChangeNotifier {
  BHomeViewModel({required this._users, required this._jobs}) {
    _users.addListener(notifyListeners);
    _jobs.addListener(notifyListeners);
  }

  /// "Son Başvurular" penceresinin genişliği: ilan ve satır sayısı.
  static const int previewCount = 3;

  final UserProvider _users;
  final BJobsProvider _jobs;

  String get welcomeName {
    final user = _users.user;
    return user?.activeCompany?.companyName ?? user?.fullName ?? '';
  }

  List<BJobPost> get activePosts => _jobs.activePosts;

  List<BJobPost> get pastPosts => _jobs.pastPosts;

  int get totalApplicantCount => _jobs.totalApplicantCount;

  /// "Son Başvurular" bir **pencere**: yalnız ilk [previewCount] aktif ilanın
  /// bekleyenleri. Tamamı için *Tümünü Gör* gelen kutusunu açar (#213).
  List<BJobPost> get previewPosts =>
      _jobs.activePosts.take(previewCount).toList();

  List<BJobPost> get failedPreviewPosts => [
    for (final post in previewPosts)
      if (post.applicantsError != null) post,
  ];

  bool get isWaitingForApplicants => previewPosts.any(
    (post) => !post.applicantsLoaded && post.applicantsError == null,
  );

  List<RecentApplicant> get recentApplicants => [
    for (final post in previewPosts)
      for (final applicant in post.applicants)
        (applicant: applicant, post: post),
  ].take(previewCount).toList();

  Future<void> load() => Future.wait([
    _jobs.load(),
    if (_users.user == null) _users.load(silent: true),
  ]);

  /// Penceredeki ilanların başvuranlarını çeker; yüklenmiş, yükleniyor ya da
  /// düşmüş olanı tekrar istemez (düşeni *Tekrar Dene* ister).
  void ensurePreviewApplicants() {
    for (final post in previewPosts) {
      if (!post.applicantsLoaded &&
          !post.applicantsLoading &&
          post.applicantsError == null) {
        _jobs.ensureApplicants(post.job.id);
      }
    }
  }

  Future<void> retryFailedApplicants() => Future.wait([
    for (final post in failedPreviewPosts)
      _jobs.ensureApplicants(post.job.id, force: true),
  ]);

  @override
  void dispose() {
    _users.removeListener(notifyListeners);
    _jobs.removeListener(notifyListeners);
    super.dispose();
  }
}
