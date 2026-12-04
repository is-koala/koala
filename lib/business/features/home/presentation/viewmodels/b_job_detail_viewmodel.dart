import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/business/core/load_result.dart';
import 'package:koala/business/features/home/models/b_job_post.dart';
import 'package:koala/business/features/home/models/b_payment_attempt.dart';
import 'package:koala/business/features/home/models/job_applicant.dart';
import 'package:koala/business/features/home/models/worker_identity.dart';
import 'package:koala/business/features/home/models/worker_identity_error_codes.dart';
import 'package:koala/business/features/home/repositories/b_company_repository.dart';
import 'package:koala/business/features/home/repositories/b_job_templates_repository.dart';
import 'package:koala/business/features/home/repositories/b_jobs_repository.dart';
import 'package:koala/business/features/home/services/b_payment_browser.dart';
import 'package:koala/business/features/home/services/b_payment_service.dart';
import 'package:koala/business/features/home/services/employer_job_service.dart';
import 'package:koala/employee/features/chat/models/conversation.dart';
import 'package:koala/employee/features/chat/models/messaging_availability.dart';
import 'package:koala/employee/features/chat/services/chat_service.dart';
import 'package:koala/employee/features/home/models/job_detail.dart';
import 'package:koala/employee/features/home/services/job_service.dart';
import 'package:koala/employee/features/jobs/models/assignment.dart';
import 'package:koala/employee/features/jobs/models/cancellation.dart';
import 'package:koala/employee/features/jobs/models/dispute.dart';
import 'package:koala/employee/features/jobs/models/review.dart';
import 'package:koala/employee/features/jobs/models/work_session.dart';
import 'package:koala/employee/features/jobs/repositories/review_repository.dart';
import 'package:koala/employee/features/jobs/services/assignment_service.dart';
import 'package:koala/employee/features/profile/repositories/user_repository.dart';
import 'package:koala/product/features/transport/models/transport_error_codes.dart';
import 'package:koala/product/features/transport/models/transport_plan.dart';
import 'package:koala/product/features/transport/services/transport_service.dart';
import 'package:koala/product/models/gallery_image.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:provider/provider.dart';

/// Bir eylemin sonucu ve gösterilecek cümle.
typedef JobDetailOutcome = ({bool succeeded, String message});

/// Ekranda söylenecek bir not; [isError] değilse bilgi.
typedef JobDetailNotice = ({String message, bool isError});

/// Rotadaki [BJobDetailViewModel]; paylaşılan sağlayıcılar üstteki ağaçtan.
BJobDetailViewModel bJobDetailViewModel(
  BuildContext context, {
  required String jobId,
}) {
  return BJobDetailViewModel(
    jobId: jobId,
    jobs: context.read<BJobsRepository>(),
    companies: context.read<BCompanyRepository>(),
    users: context.read<UserRepository>(),
    templates: context.read<BJobTemplatesRepository>(),
    reviews: context.read<ReviewRepository>(),
  );
}

/// İşverenin ilan detayı: ilan `GET /jobs/{id}`'den, başvurular
/// [BJobsRepository]'dan; seçili atama, mesai, uyuşmazlık, ödeme denemeleri,
/// ulaşım planı ve sigorta için açılan kimlik burada.
///
/// Diyaloglar, gezinme ve toast'lar ekranda; ekran her diyalogdan sonra
/// [isStillCurrent] ile atamanın değişmediğini sorar.
class BJobDetailViewModel extends ChangeNotifier with WidgetsBindingObserver {
  BJobDetailViewModel({
    required this.jobId,
    required this._jobs,
    required this._companies,
    required this._users,
    required this._templates,
    required this._reviews,
    JobService? jobService,
    EmployerJobService? employerJobService,
    AssignmentService? assignmentService,
    BPaymentService? paymentService,
    BPaymentBrowser? paymentBrowser,
    ChatService? chatService,
    TransportService? transportService,
  }) : _jobService = jobService ?? JobService(),
       _employerJobService = employerJobService ?? EmployerJobService(),
       _assignmentService = assignmentService ?? AssignmentService(),
       _paymentService = paymentService ?? BPaymentService(),
       _paymentBrowser = paymentBrowser ?? BPaymentBrowser(),
       _chatService = chatService ?? ChatService(),
       _transportService = transportService ?? TransportService() {
    WidgetsBinding.instance.addObserver(this);
    _jobs.addListener(notifyListeners);
    _companies.addListener(notifyListeners);
    _reviews.addListener(notifyListeners);
    unawaited(loadDetail());
    unawaited(loadTransportPlan());
  }

  final String jobId;

  final BJobsRepository _jobs;
  final BCompanyRepository _companies;
  final UserRepository _users;
  final BJobTemplatesRepository _templates;
  final ReviewRepository _reviews;

  final JobService _jobService;
  final EmployerJobService _employerJobService;

  /// Mesai oturumlarını iki taraf da okuyor; tek servis iki uygulamaya.
  final AssignmentService _assignmentService;
  final BPaymentService _paymentService;
  final BPaymentBrowser _paymentBrowser;
  final ChatService _chatService;
  final TransportService _transportService;

  bool _disposed = false;

  /// Sigorta ekranına yazacak kadar uzun, açık unutulmayacak kadar kısa (#195).
  static const Duration identityRevealWindow = Duration(seconds: 60);

  // ------------------------------------------------------ Paylaşılan veri

  BJobPost? get post => _jobs.getPostByJobId(jobId);

  String? get jobsError => _jobsError;
  String? _jobsError;

  bool get jobsLoading => _jobsLoading;
  bool _jobsLoading = false;

  /// Hata da olsa `true`; panel hatayı gösterir.
  bool get jobsHaveLoaded => _jobs.hasLoaded || _jobsError != null;

  List<GalleryImage> get companyImages =>
      _companies.company?.images ?? const [];

  Review? ownReviewFor(Assignment assignment) =>
      _reviews.ownReviewFor(assignment);

  bool hasReviewed(Assignment assignment) => _reviews.hasReviewed(assignment);

  // ------------------------------------------------------------- Ulaşım

  /// İlanın ulaşım planı (#197). Plan yoksa `null` ve "plan ekle"; ucu
  /// tanımayan eski sunucuda bölüm hiç çizilmez ([transportUnavailable]).
  TransportPlan? get transportPlan => _transportPlan;
  TransportPlan? _transportPlan;

  bool get isTransportLoading => _isTransportLoading;
  bool _isTransportLoading = true;

  bool get transportUnavailable => _transportUnavailable;
  bool _transportUnavailable = false;

  String? get transportError => _transportError;
  String? _transportError;

  // -------------------------------------------------------------- İlan

  /// Liste ucu açıklama/görev/adres döndürmediği için ayrıca çekiliyor.
  JobDetail? get detail => _detail;
  JobDetail? _detail;

  bool get isLoading => _isLoading;
  bool _isLoading = true;

  String? get errorMessage => _errorMessage;
  String? _errorMessage;

  /// O kartın butonları kilitli, diğerleri çalışır.
  String? get respondingApplicationId => _respondingApplicationId;
  String? _respondingApplicationId;

  /// Aynı anda iki konuşma açılmasın.
  String? get openingChatUserId => _openingChatUserId;
  String? _openingChatUserId;

  // ------------------------------------------------------------ Atama

  List<Assignment> get assignments => _assignments;
  List<Assignment> _assignments = const [];

  Assignment? get assignment => _assignment;
  Assignment? _assignment;

  /// Atama listesinin son yenileme durumu. Boş yanıt gerçek "atama yok"; hata
  /// eski snapshot'ı korur ama para ve durum değiştiren eylemleri kapatır.
  bool get hasLoadedAssignments => _hasLoadedAssignments;
  bool _hasLoadedAssignments = false;

  bool get isAssignmentLoading => _isAssignmentLoading;
  bool _isAssignmentLoading = false;

  String? get assignmentLoadError => _assignmentLoadError;
  String? _assignmentLoadError;

  String? get workSessionsError => _workSessionsError;
  String? _workSessionsError;

  /// Her yükleme bir nesil alır; diyalog açıkken atama değiştiyse eylem
  /// yapılmaz.
  int get assignmentGeneration => _assignmentLoadGeneration;
  int _assignmentLoadGeneration = 0;

  String? _pendingAssignmentId;

  String? get assignmentSnapshotError =>
      _assignmentLoadError ?? _workSessionsError;

  bool get isAssignmentListVerified =>
      _hasLoadedAssignments &&
      !_isAssignmentLoading &&
      _assignmentLoadError == null;

  bool get isAssignmentStateVerified =>
      isAssignmentListVerified && _workSessionsError == null;

  List<WorkSession> get workSessions => _workSessions;
  List<WorkSession> _workSessions = const [];

  bool get isCompleting => _isCompleting;
  bool _isCompleting = false;

  bool get isStartingPayment => _isStartingPayment;
  bool _isStartingPayment = false;

  /// Ayrı hata durumuna düşer; atamayı ve mesaiyi kapatmaz.
  List<BPaymentAttempt> get paymentAttempts => _paymentAttempts;
  List<BPaymentAttempt> _paymentAttempts = const [];

  bool get arePaymentAttemptsLoading => _arePaymentAttemptsLoading;
  bool _arePaymentAttemptsLoading = false;

  String? get paymentAttemptsError => _paymentAttemptsError;
  String? _paymentAttemptsError;

  bool get hasActivePaymentAttempt =>
      _paymentAttempts.any((attempt) => attempt.status.isActive);

  bool get hasOpenDispute => _disputes.any((dispute) => dispute.isOpen);

  bool get canStartPayment =>
      isAssignmentSnapshotVerified && !hasActivePaymentAttempt;

  List<Dispute> get disputes => _disputes;
  List<Dispute> _disputes = const [];

  bool get areDisputesLoading => _areDisputesLoading;
  bool _areDisputesLoading = true;

  String? get disputesError => _disputesError;
  String? _disputesError;

  bool get isDisputeStateVerified =>
      !_areDisputesLoading && _disputesError == null;

  bool get isPaymentAttemptStateVerified =>
      !_arePaymentAttemptsLoading && _paymentAttemptsError == null;

  bool get isAssignmentSnapshotVerified =>
      isAssignmentStateVerified &&
      isDisputeStateVerified &&
      isPaymentAttemptStateVerified;

  bool canCompleteAssignment(Assignment assignment) =>
      isAssignmentSnapshotVerified &&
      !hasOpenDispute &&
      (assignment.status == AssignmentStatus.confirmed ||
          assignment.status == AssignmentStatus.inProgress);

  /// Yalnız `COMPLETED` atamada; sunucu da `409 REVIEW_WORK_NOT_COMPLETED`.
  bool canReviewWorker(Assignment assignment) =>
      assignment.status == AssignmentStatus.completed;

  bool canOpenDisputeFor(Assignment assignment) =>
      isAssignmentSnapshotVerified &&
      assignment.paymentStatus == PaymentStatus.heldInEscrow &&
      !hasOpenDispute;

  bool get isRunningAssignmentAction => _isRunningAssignmentAction;
  bool _isRunningAssignmentAction = false;

  bool get isSavingTemplate => _isSavingTemplate;
  bool _isSavingTemplate = false;

  // ------------------------------------------------------ Kimlik bilgileri

  /// Sigorta için açılan kimlik; yalnız bellekte. Her okuma kayda geçip
  /// çalışana bildirildiği için [identityRevealWindow] boyunca tutulur, sonra
  /// silinir.
  WorkerIdentity? _workerIdentity;

  /// Başka atama seçilince kart yanlış çalışanın altında kalmasın.
  String? _workerIdentityAssignmentId;
  Timer? _workerIdentityTimer;

  bool get isRevealingIdentity => _isRevealingIdentity;
  bool _isRevealingIdentity = false;

  /// Sunucunun `404` dediği atamalar; düğme bir daha çizilmez.
  final Set<String> _identityUnavailableAssignmentIds = {};

  /// Yalnız işe alınmış atamada; sunucu da diğerlerini `404` ile kapatıyor.
  bool canRevealWorkerIdentity(Assignment assignment) =>
      !_identityUnavailableAssignmentIds.contains(assignment.id) &&
      switch (assignment.status) {
        AssignmentStatus.confirmed ||
        AssignmentStatus.inProgress ||
        AssignmentStatus.completed => true,
        AssignmentStatus.pendingConfirmation ||
        AssignmentStatus.rejected ||
        AssignmentStatus.cancelled => false,
      };

  /// Testler için: temizleme yolları ekrandan değil buradan doğrulanıyor; kart
  /// kaybolup değer kalmış olabilirdi.
  @visibleForTesting
  bool get holdsWorkerIdentity =>
      _workerIdentity != null ||
      _workerIdentityAssignmentId != null ||
      _workerIdentityTimer != null;

  WorkerIdentity? revealedIdentityFor(Assignment assignment) =>
      _workerIdentityAssignmentId == assignment.id ? _workerIdentity : null;

  // ------------------------------------------------------------ Yaşam

  /// Doğrudan bağlantıyla gelinmişse liste çekilmemiş olabilir; şirket,
  /// başvuranlar ve atama ondan sonra.
  Future<void> start() async {
    final user = _users.user;
    await _loadJobs();
    if (_disposed) return;
    if (user != null) await _companies.loadFor(user);
    if (_disposed) return;
    await _jobs.ensureApplicants(jobId);
    await loadAssignment();
  }

  /// Ödeme sayfasından dönünce mutabakatın son durumunu gösterir. Arka plana
  /// alınınca kimlik silinir: dönüşte sayfa TCKN'yle açılmamalı.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(loadAssignment());
    if (state == AppLifecycleState.paused && _workerIdentity != null) {
      clearWorkerIdentity();
    }
  }

  /// Diyalogdan sonra: atama hâlâ aynı, nesil değişmemiş ve eylem uygun mu.
  bool isStillCurrent(
    String assignmentId,
    int generation, [
    bool Function(Assignment assignment)? isEligible,
  ]) {
    final current = _assignment;
    return !_disposed &&
        generation == _assignmentLoadGeneration &&
        current != null &&
        current.id == assignmentId &&
        (isEligible == null || isEligible(current));
  }

  // ------------------------------------------------------------- Ulaşım

  /// `404` iki anlamlı, yalnız `errorCode` ayırıyor: `TRANSPORT_PLAN_NOT_FOUND`
  /// "henüz plan yok" → "plan ekle"; diğer `404` eski sunucu → bölüm gizli.
  /// Yoksa eski sunucuda "plan ekle" çıkar ve `PUT` de `404` alırdı.
  Future<void> loadTransportPlan() async {
    _set(() {
      _isTransportLoading = true;
      _transportUnavailable = false;
      _transportError = null;
    });
    try {
      final plan = await _transportService.fetchPlan(jobId);
      _set(() => _transportPlan = plan);
    } on ApiException catch (error) {
      if (error.type == ApiErrorType.notFound) {
        final noPlan = error.errorCode == TransportErrorCodes.planNotFound;
        _set(() {
          _transportPlan = null;
          _transportUnavailable = !noPlan;
        });
      } else {
        _set(() => _transportError = error.message);
      }
    } finally {
      _set(() => _isTransportLoading = false);
    }
  }

  void setTransportPlan(TransportPlan plan) =>
      _set(() => _transportPlan = plan);

  // -------------------------------------------------------------- İlan

  Future<void> loadDetail() async {
    _set(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final detail = await _jobService.getById(jobId);
      _set(() {
        _detail = detail;
        _isLoading = false;
      });
      if (!_disposed) unawaited(_adoptIfOutsideList(detail));
    } on ApiException catch (error) {
      _set(() {
        _errorMessage = error.message;
        _isLoading = false;
      });
    }
  }

  /// İlan listede olmayabilir (başka yetkilinin şirket ilanı ya da eski ilan);
  /// sunucu başvuruları yine açıyor. [BJobsRepository.adoptJob] ile benimsenir.
  Future<void> _adoptIfOutsideList(JobDetail detail) async {
    if (_jobs.adoptJob(detail, viewerId: _users.user?.id)) {
      await _jobs.ensureApplicants(detail.id);
    }
  }

  Future<void> _loadJobs({bool force = false}) async {
    _set(() {
      _jobsLoading = true;
      _jobsError = null;
    });
    final result = await _jobs.load(force: force);
    _set(() {
      _jobsLoading = false;
      _jobsError = result.errorOrNull?.message;
    });
  }

  /// Önce ilan özetini, sonra başvuranları yeniler.
  Future<void> retryApplicants() async {
    if (_jobs.getPostByJobId(jobId) == null) {
      await _loadJobs(force: true);
      if (_disposed || _jobs.getPostByJobId(jobId) == null) return;
    }
    await _jobs.ensureApplicants(jobId, force: true);
  }

  // ------------------------------------------------------------ Atama

  /// Atamayı ve bağlı kayıtları tek snapshot olarak yeniler. Hata eski
  /// snapshot'ı korur, boş yanıt temizler; yalnız en yeni istek yazar.
  Future<void> loadAssignment({String? selectedAssignmentId}) async {
    final generation = ++_assignmentLoadGeneration;
    _set(() {
      if (selectedAssignmentId != null) {
        _pendingAssignmentId = selectedAssignmentId;
      }
      _isAssignmentLoading = true;
      _assignmentLoadError = null;
    });

    bool isLatest() => !_disposed && generation == _assignmentLoadGeneration;

    try {
      final matches = await _employerJobService.fetchAssignmentsForJob(jobId);
      final selectedId =
          selectedAssignmentId ?? _pendingAssignmentId ?? _assignment?.id;
      final match = matches.isEmpty
          ? null
          : matches.firstWhere(
              (assignment) => assignment.id == selectedId,
              orElse: () => matches.first,
            );

      if (!isLatest()) return;
      if (match == null) {
        _set(() {
          _assignment = null;
          _assignments = const [];
          _workSessions = const [];
          _workSessionsError = null;
          _disputes = const [];
          _areDisputesLoading = false;
          _disputesError = null;
          _paymentAttempts = const [];
          _paymentAttemptsError = null;
          _arePaymentAttemptsLoading = false;
          _hasLoadedAssignments = true;
          _isAssignmentLoading = false;
          _assignmentLoadError = null;
          _pendingAssignmentId = null;
        });
        return;
      }

      final (
        workSessionsResult,
        disputesResult,
        paymentAttemptsResult,
      ) = await (
        LoadResult.capture(_assignmentService.fetchWorkSessions(match.id)),
        LoadResult.capture(_assignmentService.fetchDisputes(match.id)),
        LoadResult.capture(_paymentService.fetchAttempts(match.id)),
      ).wait;

      if (!isLatest()) return;
      final keepsRelatedSnapshot = _assignment?.id == match.id;
      _set(() {
        _assignments = matches;
        _assignment = match;
        _workSessions =
            workSessionsResult.value ??
            (keepsRelatedSnapshot ? _workSessions : const []);
        _workSessionsError = workSessionsResult.error?.message;
        _disputes =
            disputesResult.value ??
            (keepsRelatedSnapshot ? _disputes : const []);
        _areDisputesLoading = false;
        _disputesError = disputesResult.error?.message;
        _paymentAttempts =
            paymentAttemptsResult.value ??
            (keepsRelatedSnapshot ? _paymentAttempts : const []);
        _arePaymentAttemptsLoading = false;
        _paymentAttemptsError = paymentAttemptsResult.error?.message;
        _hasLoadedAssignments = true;
        _isAssignmentLoading = false;
        _assignmentLoadError = null;
        _pendingAssignmentId = null;
      });
    } on ApiException catch (error) {
      if (!isLatest()) return;
      _set(() {
        _isAssignmentLoading = false;
        _assignmentLoadError = error.message;
      });
    }
  }

  Future<void> selectAssignment(String assignmentId) async {
    final match = _assignments
        .where((item) => item.id == assignmentId)
        .firstOrNull;
    if (match == null ||
        match.id == _assignment?.id ||
        !isAssignmentListVerified) {
      return;
    }

    // Başka çalışana geçerken öncekinin kimliği bellekte kalmasın.
    if (_workerIdentity != null) clearWorkerIdentity();
    await loadAssignment(selectedAssignmentId: assignmentId);
  }

  Future<void> loadDisputes(String assignmentId) async {
    if (_isAssignmentLoading) return;
    final generation = _assignmentLoadGeneration;
    bool isCurrent() =>
        !_disposed &&
        generation == _assignmentLoadGeneration &&
        _assignment?.id == assignmentId;

    if (isCurrent()) {
      _set(() {
        _areDisputesLoading = true;
        _disputesError = null;
      });
    }

    try {
      final disputes = await _assignmentService.fetchDisputes(assignmentId);
      if (isCurrent()) {
        _set(() {
          _disputes = disputes;
          _disputesError = null;
        });
      }
    } on ApiException catch (error) {
      if (isCurrent()) _set(() => _disputesError = error.message);
    } finally {
      if (isCurrent()) _set(() => _areDisputesLoading = false);
    }
  }

  Future<void> loadPaymentAttempts([String? assignmentId]) async {
    if (_disposed || _isAssignmentLoading) return;
    final generation = _assignmentLoadGeneration;
    final id = assignmentId ?? _assignment?.id;
    if (id == null) return;
    bool isCurrent() =>
        !_disposed &&
        generation == _assignmentLoadGeneration &&
        _assignment?.id == id;

    _set(() {
      _arePaymentAttemptsLoading = true;
      _paymentAttemptsError = null;
    });

    try {
      final attempts = await _paymentService.fetchAttempts(id);
      if (isCurrent()) _set(() => _paymentAttempts = attempts);
    } on ApiException catch (error) {
      if (isCurrent()) _set(() => _paymentAttemptsError = error.message);
    } finally {
      if (isCurrent()) _set(() => _arePaymentAttemptsLoading = false);
    }
  }

  // ------------------------------------------------------------- Ödeme

  /// [body] süresince ödeme düğmesi meşgul; onay kutusu da bu süreye dahil.
  Future<void> whileStartingPayment(Future<void> Function() body) async {
    _set(() => _isStartingPayment = true);
    try {
      await body();
    } finally {
      _set(() => _isStartingPayment = false);
    }
  }

  /// Ödeme oturumunu açıp sayfayı tarayıcıda gösterir; açılamazsa
  /// [ApiException] fırlatır.
  Future<void> openPaymentPage(Assignment assignment) async {
    final session = await _employerJobService.createPaymentSession(
      assignment.id,
    );
    final opened = await _paymentBrowser.open(session.paymentPageUrl);
    if (!opened) {
      throw const ApiException(
        message: 'Ödeme sayfası açılamadı.',
        type: ApiErrorType.unknown,
      );
    }
  }

  // ------------------------------------------------- İptal ve uyuşmazlık

  /// Kesinti önizlemesi; alınamazsa `null` ve kutu kuralı kelimeyle anlatır.
  Future<CancellationPreview?> fetchCancellationPreview(
    Assignment assignment,
  ) async {
    _set(() => _isRunningAssignmentAction = true);
    try {
      return await _assignmentService.fetchCancellationPreview(assignment.id);
    } on ApiException {
      return null;
    } finally {
      _set(() => _isRunningAssignmentAction = false);
    }
  }

  Future<bool> cancelAssignment({
    required String assignmentId,
    required int generation,
    required String reason,
    required void Function(JobDetailOutcome outcome) onOutcome,
  }) {
    return _runAssignmentAction(
      (id) async {
        final cancellation = await _assignmentService.cancel(
          assignmentId: id,
          reason: reason,
        );
        return cancellation.hasFee
            ? 'İş iptal edildi · %${cancellation.feePercent} kesinti uygulandı'
            : 'İş iptal edildi, kesinti uygulanmadı';
      },
      expectedAssignmentId: assignmentId,
      expectedGeneration: generation,
      isEligible: canCompleteAssignment,
      onOutcome: onOutcome,
    );
  }

  /// Uyuşmazlık açar; yalnız para emanetteyken, parayı dondurur.
  Future<bool> openDispute({
    required String assignmentId,
    required int generation,
    required String reason,
    required void Function(JobDetailOutcome outcome) onOutcome,
  }) {
    return _runAssignmentAction(
      (id) async {
        await _assignmentService.openDispute(assignmentId: id, reason: reason);
        return 'Sorun bildirildi, Koala inceleyecek';
      },
      expectedAssignmentId: assignmentId,
      expectedGeneration: generation,
      isEligible: canOpenDisputeFor,
      onOutcome: onOutcome,
    );
  }

  /// İptal ve uyuşmazlığın ortak gövdesi; başarılıysa `true`. Sonuç yeniden
  /// yüklemeden önce [onOutcome] ile söylenir.
  Future<bool> _runAssignmentAction(
    Future<String> Function(String assignmentId) action, {
    required String expectedAssignmentId,
    required int expectedGeneration,
    required bool Function(Assignment assignment) isEligible,
    required void Function(JobDetailOutcome outcome) onOutcome,
  }) async {
    if (_isRunningAssignmentAction ||
        !isStillCurrent(expectedAssignmentId, expectedGeneration, isEligible)) {
      return false;
    }

    _set(() => _isRunningAssignmentAction = true);
    try {
      final message = await action(expectedAssignmentId);
      if (_disposed) return true;
      onOutcome((succeeded: true, message: message));
      await loadDetail();
      if (!_disposed) await loadAssignment();
      return true;
    } on ApiException catch (error) {
      if (_disposed) return false;
      onOutcome((succeeded: false, message: error.message));
      if (error.type.serverStateMoved) await loadAssignment();
      return false;
    } finally {
      _set(() => _isRunningAssignmentAction = false);
    }
  }

  /// Geri alınamaz: para çıkışa hazırlanır. Sonuç yeniden yüklemeden önce
  /// [onOutcome] ile söylenir.
  Future<void> completeAssignment({
    required String assignmentId,
    required int generation,
    required void Function(JobDetailOutcome outcome) onOutcome,
  }) async {
    if (_isCompleting ||
        !isStillCurrent(assignmentId, generation, canCompleteAssignment)) {
      return;
    }

    _set(() => _isCompleting = true);
    try {
      await _employerJobService.completeAssignment(assignmentId);
      if (_disposed) return;
      onOutcome((succeeded: true, message: 'İş tamamlandı olarak işaretlendi'));
      await loadDetail();
      if (!_disposed) await loadAssignment();
    } on ApiException catch (error) {
      if (_disposed) return;
      onOutcome((succeeded: false, message: error.message));
      if (error.type.serverStateMoved) await loadAssignment();
    } finally {
      _set(() => _isCompleting = false);
    }
  }

  // ------------------------------------------------------ Kimlik bilgileri

  /// Sigorta için kimliği açar; ekran önce onay ister. `409` doğrulama eksik,
  /// `429` bütçe dolu; `404` yetki ya da durum uymuyor ve düğme kalkar.
  /// Başarıda `null`, yoksa söylenecek not.
  Future<JobDetailNotice?> revealWorkerIdentity(Assignment assignment) async {
    if (_isRevealingIdentity) return null;

    _set(() => _isRevealingIdentity = true);
    try {
      final identity = await _employerJobService.fetchWorkerIdentity(
        assignment.id,
      );
      if (_disposed) return null;
      _workerIdentityTimer?.cancel();
      _set(() {
        _workerIdentity = identity;
        _workerIdentityAssignmentId = assignment.id;
      });
      _workerIdentityTimer = Timer(identityRevealWindow, clearWorkerIdentity);
      return null;
    } on ApiException catch (error) {
      if (error.errorCode == WorkerIdentityErrorCodes.workerNotVerified) {
        return (message: 'Çalışanın kimliği doğrulanmamış', isError: true);
      }
      if (error.errorCode == WorkerIdentityErrorCodes.tooManyRequests ||
          error.type == ApiErrorType.tooManyRequests) {
        return (
          message: 'Çok sık görüntülendi, biraz sonra deneyin',
          isError: true,
        );
      }
      if (error.type == ApiErrorType.notFound) {
        _set(() => _identityUnavailableAssignmentIds.add(assignment.id));
        return (
          message: 'Kimlik bilgileri bu atama için görüntülenemiyor',
          isError: false,
        );
      }
      return (message: error.message, isError: true);
    } finally {
      _set(() => _isRevealingIdentity = false);
    }
  }

  void clearWorkerIdentity() {
    _workerIdentityTimer?.cancel();
    _workerIdentityTimer = null;
    _workerIdentity = null;
    _workerIdentityAssignmentId = null;
    if (!_disposed) notifyListeners();
  }

  // ------------------------------------------------------------ Şablon

  /// İlanı şablon olarak kaydeder; yalnız ad ve kimlik gider. Meşgulse `null`.
  Future<JobDetailOutcome?> saveAsTemplate(String name) async {
    if (_isSavingTemplate) return null;
    _set(() => _isSavingTemplate = true);
    final result = await _templates.createFromJob(
      jobId: jobId,
      templateName: name,
    );
    _set(() => _isSavingTemplate = false);
    return switch (result) {
      Ok() => (succeeded: true, message: 'Şablon kaydedildi'),
      Failure(:final error) => (succeeded: false, message: error.message),
    };
  }

  // --------------------------------------------------------- Başvurular

  /// Adayın bu ilandaki ataması. Sunucu `assignmentId` gönderiyorsa o; yoksa
  /// çalışan kimliğiyle eşlenir ve sunucunun seçimiyle aynı şekilde en yeni
  /// atama alınır.
  Assignment? assignmentOf(JobApplicant applicant) {
    final byId = applicant.assignmentId == null
        ? null
        : _assignments
              .where((assignment) => assignment.id == applicant.assignmentId)
              .firstOrNull;
    if (byId != null) return byId;

    Assignment? latest;
    for (final assignment in _assignments) {
      if (assignment.worker?.id != applicant.user.id) continue;
      final current = latest;
      if (current == null || _isNewer(assignment, current)) latest = assignment;
    }
    return latest;
  }

  static bool _isNewer(Assignment candidate, Assignment current) {
    final candidateDate = candidate.assignmentDateTime;
    final currentDate = current.assignmentDateTime;
    if (candidateDate == null) return false;
    if (currentDate == null) return true;
    return candidateDate.isAfter(currentDate);
  }

  /// Adayla ilana bağlı sohbeti açar; sunucu mevcut konuşmayı döndürür ve
  /// ekran [present] ile gösterir. Kapı kapalıysa (`403`/`409`) aynı açıklama
  /// [onError] ile söylenir ve atama yeniden çekilir: düğme görünüyorsa eldeki
  /// atama bayattır.
  Future<void> openChat(
    JobApplicant applicant, {
    required Future<void> Function(Conversation conversation) present,
    required void Function(String message) onError,
  }) async {
    final currentUser = _users.user;
    if (currentUser == null || _openingChatUserId != null) return;

    _set(() => _openingChatUserId = applicant.user.id);
    try {
      final conversation = await _chatService.openConversationForJob(
        jobId: jobId,
        currentUserId: currentUser.id,
        workerId: applicant.user.id,
      );
      if (_disposed) return;
      await present(conversation);
    } on ApiException catch (error) {
      if (_disposed) return;
      final gate = MessagingAvailability.fromErrorCode(error.errorCode);
      if (gate == null) {
        onError(error.message);
        return;
      }
      onError(gate.noteFor(asEmployer: true) ?? error.message);
      await loadAssignment();
    } finally {
      _set(() => _openingChatUserId = null);
    }
  }

  /// Başvuruyu onaylar ya da reddeder; [reason] boşsa gerekçesiz. Kabul atama
  /// açtığı için başarıda ilan yeniden çekilir. Meşgulse `null`.
  Future<JobDetailOutcome?> respond(
    JobApplicant applicant, {
    required bool approve,
    String? reason,
  }) async {
    if (_respondingApplicationId != null) return null;
    _set(() => _respondingApplicationId = applicant.id);

    final result = approve
        ? await _jobs.approveApplicant(
            jobId: jobId,
            applicationId: applicant.id,
          )
        : await _jobs.rejectApplicant(
            jobId: jobId,
            applicationId: applicant.id,
            reason: reason == null || reason.isEmpty ? null : reason,
          );

    _set(() => _respondingApplicationId = null);
    if (result case Failure(:final error)) {
      return (succeeded: false, message: error.message);
    }
    await loadDetail();
    return (
      succeeded: true,
      message: approve
          ? '${applicant.fullName} onaylandı'
          : '${applicant.fullName} reddedildi',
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
    WidgetsBinding.instance.removeObserver(this);
    _workerIdentityTimer?.cancel();
    _workerIdentityTimer = null;
    _workerIdentity = null;
    _workerIdentityAssignmentId = null;
    _jobs.removeListener(notifyListeners);
    _companies.removeListener(notifyListeners);
    _reviews.removeListener(notifyListeners);
    super.dispose();
  }
}
