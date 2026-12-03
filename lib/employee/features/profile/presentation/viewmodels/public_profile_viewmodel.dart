import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/auth/models/public_profile.dart';
import 'package:koala/employee/features/auth/services/user_service.dart';
import 'package:koala/employee/features/home/models/job.dart';
import 'package:koala/employee/features/home/models/job_detail.dart';
import 'package:koala/employee/features/home/services/job_service.dart';
import 'package:koala/employee/features/jobs/models/rating_summary.dart';
import 'package:koala/employee/features/profile/models/public_profile_args.dart';
import 'package:koala/product/network/api_exception.dart';

/// Başka bir kullanıcının herkese açık profili. Kapak [args] ile hemen
/// çizilir; profil `GET /users/{id}`'den gelir.
class PublicProfileViewModel extends ChangeNotifier {
  PublicProfileViewModel({
    required this.args,
    required String? currentUserId,
    UserService? userService,
    JobService? jobService,
  }) : isOwnProfile = args.userId == currentUserId,
       _userService = userService ?? UserService(),
       _jobService = jobService ?? JobService();

  final PublicProfileArgs args;

  /// Kendi kimliğiyle açıldı; ekran profil sekmesine yönlenir, istek atılmaz.
  final bool isOwnProfile;

  final UserService _userService;
  final JobService _jobService;

  PublicProfile? _profile;
  bool _isLoading = true;
  ApiException? _failure;
  JobCompany? _company;
  bool _disposed = false;

  PublicProfile? get profile => _profile;

  bool get isLoading => _isLoading;

  /// Ekranda yalnız *kesin mi, geçici mi* ayrımı kullanılıyor ([isRefused]).
  ApiException? get failure => _failure;

  JobCompany? get company => _company;

  /// `404` ya da (bugün üretilmiyor) `403`; tekrar denemek bir şey değiştirmez.
  bool get isRefused {
    final type = _failure?.type;
    return type == ApiErrorType.notFound || type == ApiErrorType.forbidden;
  }

  /// Yanıt `reviewCount` **ve** `averageRating` taşımıyorsa `null`, özet kendi
  /// ucundan gelir; yarım özet "0.0" çizdirirdi.
  RatingSummary? get ratingSummary {
    final loaded = _profile;
    final count = loaded?.reviewCount;
    final average = loaded?.averageRating;
    if (loaded == null || count == null || average == null) return null;
    return RatingSummary(
      userId: loaded.id,
      reviewCount: count,
      averageRating: average,
    );
  }

  String get displayName {
    final fromProfile = _profile?.fullName;
    if (fromProfile != null && fromProfile.isNotEmpty) return fromProfile;
    return args.name ?? '';
  }

  /// Profil geldiyse tek kaynak o: kaldırılan fotoğrafın eski bağlantısı geri
  /// gelmesin.
  String? get photoUrl {
    final loaded = _profile;
    return loaded == null ? args.imageUrl : loaded.profilePictureUrl;
  }

  Future<void> load() async {
    if (isOwnProfile) return;
    _isLoading = true;
    _failure = null;
    _notify();

    try {
      _profile = await _userService.fetchPublicProfile(args.userId);
      if (_disposed) return;
      unawaited(_loadCompany());
    } on ApiException catch (error) {
      _failure = error;
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  /// Kişi şirketi temsil edebiliyorsa şirketi sohbetin ilanından çözer; yalnız
  /// şirket ilanında. Sessiz başarısız olur: satır tamamlayıcı, ön koşul değil.
  Future<void> _loadCompany() async {
    final jobId = args.companyLookupJobId;
    if (jobId == null) return;

    try {
      final job = await _jobService.getById(jobId);
      final found = job.employerType == JobEmployerType.company
          ? job.company
          : null;
      if (found != null && found.name.isNotEmpty) {
        _company = found;
        _notify();
      }
    } on ApiException {
      // Satır yok; profilin geri kalanı yerinde.
    }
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
