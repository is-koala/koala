import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:koala/business/core/load_result.dart';
import 'package:koala/business/features/home/models/b_candidate_profile.dart';
import 'package:koala/business/features/home/models/job_applicant.dart';
import 'package:koala/business/features/home/services/b_candidate_profile_service.dart';
import 'package:koala/employee/features/auth/models/public_profile.dart';
import 'package:koala/employee/features/auth/models/user_badge.dart';
import 'package:koala/employee/features/home/models/job_detail.dart';
import 'package:koala/employee/features/jobs/models/rating_summary.dart';
import 'package:koala/employee/features/jobs/models/review.dart';
import 'package:koala/employee/features/jobs/services/review_service.dart';
import 'package:koala/product/models/availability.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/services/availability_service.dart';

/// Adayın profili. [applicant] başvurudan gelir ve hemen çizilir; meslek, konum
/// ve özgeçmiş `GET /users/{userId}`'den, müsaitlik ayrı uçtan arkadan dolar.
/// Havuzdan açılışta [applicant] boş, başvuruya bağlı bölümler çizilmez. Puan,
/// yorum ve rozetin kendi uçları var.
class BUserProfileViewModel extends ChangeNotifier {
  BUserProfileViewModel({
    this.applicant,
    this.userId,
    BCandidateProfileService? profileService,
    AvailabilityService? availabilityService,
    ReviewService? reviewService,
  }) : assert(
         applicant != null || userId != null,
         'applicant veya userId gerekli',
       ),
       _profileService = profileService ?? BCandidateProfileService(),
       _availabilityService = availabilityService ?? AvailabilityService(),
       _reviewService = reviewService ?? ReviewService() {
    unawaited(loadProfile());
    unawaited(loadAvailability());
    unawaited(loadReputation());
  }

  factory BUserProfileViewModel.fromExtra(Object? extra) {
    final target = targetOf(extra);
    return BUserProfileViewModel(
      applicant: target.applicant,
      userId: target.userId,
    );
  }

  /// Rotanın `extra`'sı: başvurudan [JobApplicant], havuzdan kullanıcı kimliği.
  static ({JobApplicant? applicant, String? userId}) targetOf(Object? extra) {
    if (extra is JobApplicant) return (applicant: extra, userId: null);
    if (extra is String) return (applicant: null, userId: extra);
    throw ArgumentError.value(
      extra,
      'extra',
      'JobApplicant veya kullanıcı kimliği bekleniyor',
    );
  }

  /// Profil değerlendirme sayfası değil.
  static const int visibleReviewCount = 3;

  final JobApplicant? applicant;
  final String? userId;

  final BCandidateProfileService _profileService;
  final AvailabilityService _availabilityService;
  final ReviewService _reviewService;

  bool _disposed = false;

  PublicProfile? get profile => _profile;
  PublicProfile? _profile;

  /// Sunucu göndermiyorsa boş; asıl kaynak ayrı uçlar.
  BCandidateProfile? _candidate;

  bool get isLoading => _isLoading;
  bool _isLoading = true;

  String? get errorMessage => _errorMessage;
  String? _errorMessage;

  /// İtibar uçlarının ham sonuçları; biri düşünce diğerleri çizilir. Görünen
  /// değerler bunlardan **türetiliyor** ki profil sonradan gelse de yedek kopya
  /// devreye girsin.
  LoadResult<RatingSummary?>? _ratingSummaryResult;
  LoadResult<ReviewPage>? _reviewsResult;
  LoadResult<List<UserBadge>>? _badgesResult;

  bool get isReputationLoading => _isReputationLoading;
  bool _isReputationLoading = true;

  Availability? get availability => _availability;
  Availability? _availability;

  bool get isAvailabilityLoading => _isAvailabilityLoading;
  bool _isAvailabilityLoading = true;

  String? get availabilityErrorMessage => _availabilityErrorMessage;
  String? _availabilityErrorMessage;

  /// Puan, yorum ve rozet paralel. Düşen için profil yanıtındaki kopya yedek; o
  /// da yoksa şerit. Yorumların yedeği yok.
  Future<void> loadReputation() async {
    _set(() => _isReputationLoading = true);

    final userId = profileUserId;
    final (summaryResult, reviewsResult, badgesResult) = await (
      LoadResult.capture(_reviewService.fetchRatingSummary(userId)),
      LoadResult.capture(
        _reviewService.fetchReviewsAbout(userId, size: visibleReviewCount),
      ),
      LoadResult.capture(_profileService.fetchBadges(userId)),
    ).wait;

    _set(() {
      _ratingSummaryResult = summaryResult;
      _reviewsResult = reviewsResult;
      _badgesResult = badgesResult;
      _isReputationLoading = false;
    });
  }

  /// Uç başarılıysa onun değeri (boş olabilir), düştüyse profildeki kopya.
  RatingSummary? get effectiveRatingSummary {
    final result = _ratingSummaryResult;
    if (result == null || result.failed) return _candidate?.ratingSummary;
    return result.value;
  }

  /// İkisi de yoksa `null` (bilinmiyor).
  List<UserBadge>? get effectiveBadges =>
      _badgesResult?.value ?? _candidate?.badges;

  int? get completedJobCount => _candidate?.completedJobCount;

  List<Review> get reviews => _reviewsResult?.value?.reviews ?? const [];

  bool get ratingSummaryFailed =>
      _ratingSummaryResult?.failed == true && _candidate?.ratingSummary == null;

  bool get badgesFailed =>
      _badgesResult?.failed == true && effectiveBadges == null;

  /// Yedeği olan hata şerit üretmez.
  String? get reputationErrorMessage {
    final reviewsError = _reviewsResult?.error?.message;
    if (reviewsError != null) return reviewsError;
    if (ratingSummaryFailed) return _ratingSummaryResult?.error?.message;
    if (badgesFailed) return _badgesResult?.error?.message;
    return null;
  }

  Future<void> loadAvailability() async {
    _set(() {
      _isAvailabilityLoading = true;
      _availabilityErrorMessage = null;
    });

    try {
      final availability = await _availabilityService.fetchForUser(
        profileUserId,
      );
      _set(() {
        _availability = availability;
        _isAvailabilityLoading = false;
      });
    } on ApiException catch (error) {
      _set(() {
        _availabilityErrorMessage = error.message;
        _isAvailabilityLoading = false;
      });
    }
  }

  Future<void> loadProfile() async {
    _set(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final candidate = await _profileService.fetchProfile(profileUserId);
      _set(() {
        _candidate = candidate;
        _profile = candidate.profile;
        _isLoading = false;
      });
    } on ApiException catch (error) {
      _set(() {
        _errorMessage = error.message;
        _isLoading = false;
      });
    }
  }

  /// Başvurudaki adres hemen elde; havuzdan açılışta yalnız profildeki.
  String? get cvUrl {
    final fromApplication = applicant?.cvUrl;
    if (fromApplication != null && fromApplication.isNotEmpty) {
      return fromApplication;
    }
    return _profile?.cvUrl;
  }

  String? get jobTitle => _profile?.jobTitle ?? applicant?.jobTitle;

  bool get isFromApplication => applicant != null;

  String get profileUserId => applicant?.user.id ?? userId ?? '';

  String get displayName => _profile?.fullName ?? applicant?.fullName ?? '';

  String? get photoUrl =>
      _profile?.profilePictureUrl ?? applicant?.profilePictureUrl;

  bool get showsCvSection => isFromApplication || (cvUrl?.isNotEmpty ?? false);

  JobCreator? get poolWorker {
    final applicant = this.applicant;
    if (applicant != null) return applicant.user;
    final userId = this.userId;
    if (userId == null || userId.isEmpty) return null;
    final profile = _profile;
    if (profile == null) {
      return JobCreator(id: userId, firstName: '', lastName: '');
    }
    return JobCreator(
      id: profile.id,
      firstName: profile.firstName,
      lastName: profile.lastName,
      username: profile.username,
      profilePictureUrl: profile.profilePictureUrl,
    );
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
