import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/core/directions_links.dart';
import 'package:koala/employee/features/chat/services/chat_service.dart';
import 'package:koala/employee/features/home/models/job.dart';
import 'package:koala/employee/features/home/models/job_detail.dart';
import 'package:koala/employee/features/home/services/job_service.dart';
import 'package:koala/employee/features/jobs/models/cancellation.dart';
import 'package:koala/employee/features/jobs/models/dispute.dart';
import 'package:koala/employee/features/jobs/models/my_job.dart';
import 'package:koala/employee/features/jobs/models/pending_boarding.dart';
import 'package:koala/employee/features/jobs/models/review.dart';
import 'package:koala/employee/features/jobs/models/work_session.dart';
import 'package:koala/employee/features/jobs/presentation/providers/apply_provider.dart';
import 'package:koala/employee/features/jobs/presentation/providers/boarding_queue_provider.dart';
import 'package:koala/employee/features/jobs/presentation/providers/review_provider.dart';
import 'package:koala/employee/features/jobs/presentation/providers/timesheet_queue_provider.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/work_actions.dart';
import 'package:koala/employee/features/jobs/services/assignment_service.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/product/features/transport/models/transport_error_codes.dart';
import 'package:koala/product/features/transport/models/transport_plan.dart';
import 'package:koala/product/features/transport/services/transport_service.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// Başvurunun ya da atamanın detay ekranının durumu (#177). Eylemden sonra
/// yalnız bu kayıt tazelenir, liste değil.
class WorkDetailViewModel extends ChangeNotifier {
  WorkDetailViewModel({
    required MyJob job,
    required this._applications,
    required this._reviews,
    required this._users,
    this._boardingQueue,
    TimesheetQueueProvider? timesheetQueue,
    AssignmentService? assignmentService,
    ChatService? chatService,
    JobService? jobService,
    TransportService? transportService,
  }) : _job = job,
       _assignmentService = assignmentService ?? AssignmentService(),
       _jobService = jobService ?? JobService(),
       _transportService = transportService ?? TransportService() {
    _transport = job.assignment?.transport;
    actions = WorkActions(
      assignments: _assignmentService,
      chats: chatService ?? ChatService(),
      users: _users,
      applications: _applications,
      timesheetQueue: timesheetQueue,
      refreshWork: refreshWork,
    );
    actions.addListener(notifyListeners);
    _reviews.addListener(notifyListeners);
    _boardingRevision = _boardingQueue?.deliveryRevision ?? 0;
    _boardingQueue?.addListener(_onBoardingQueueChanged);
  }

  final ApplyProvider _applications;
  final ReviewProvider _reviews;
  final UserProvider _users;
  final BoardingQueueProvider? _boardingQueue;
  final AssignmentService _assignmentService;
  final JobService _jobService;
  final TransportService _transportService;

  late final WorkActions actions;

  MyJob _job;
  JobDetail? _detail;
  String? _detailError;
  List<WorkSession> _sessions = const [];
  Cancellation? _cancellation;
  List<Dispute> _disputes = const [];
  bool _refreshing = false;
  AssignmentTransport? _transport;
  ShuttleDirection? _seatBusyDirection;
  Set<ShuttleDirection> _droppedSeatDirections = const {};
  int _boardingRevision = 0;
  Timer? _elapsedTicker;
  bool _disposed = false;

  /// Eylemden sonra sunucudan yeniden okunup yerine konur.
  MyJob get job => _job;

  /// İlanın tam hâli; özet içermiyor. Gelemezse adres ilçe/il'e, işveren özete
  /// düşer ve [detailError] şerit çizer.
  JobDetail? get detail => _detail;

  String? get detailError => _detailError;

  List<WorkSession> get sessions => _sessions;

  WorkSession? get openSession =>
      _sessions.where((session) => session.isOpen).firstOrNull;

  /// Çekilemezse atamadaki özet kullanılır.
  Cancellation? get cancellation => _cancellation;

  /// En yeni önde (#215); çekilemezse özet kartı çizilmez.
  List<Dispute> get disputes => _disputes;

  bool get refreshing => _refreshing;

  /// Ulaşım görünümü (#197); aktif atamada tazelenir, koltuk seçimi sunucunun
  /// döndürdüğünü koyar.
  AssignmentTransport? get transport => _transport;

  ShuttleDirection? get seatBusyDirection => _seatBusyDirection;

  /// Son bilinende koltuğu olup taze görünümde kalmayan yönler; sunucu "düştü"
  /// bayrağı taşımıyor.
  Set<ShuttleDirection> get droppedSeatDirections => _droppedSeatDirections;

  bool get hasBoardingQueue => _boardingQueue != null;

  Review? get ownReview => _reviews.ownReviewFor(_job.assignment);

  bool get hasReviewed => _reviews.hasReviewed(_job.assignment);

  /// Sunucu yalnız `PENDING_CONFIRMATION` / `CONFIRMED` / `IN_PROGRESS`'te
  /// kabul ediyor.
  bool get canSelectSeat =>
      _job.assignmentId != null &&
      switch (_job.status) {
        MyJobStatus.awaitingApproval ||
        MyJobStatus.approved ||
        MyJobStatus.inProgress => true,
        MyJobStatus.pending ||
        MyJobStatus.completed ||
        MyJobStatus.past ||
        MyJobStatus.rejected ||
        MyJobStatus.applicationRejected ||
        MyJobStatus.cancelled ||
        MyJobStatus.withdrawn ||
        MyJobStatus.unknown => false,
      };

  /// Sunucu `CONFIRMED` / `IN_PROGRESS` / `COMPLETED`'de kabul ediyor; iş
  /// bitince okutacak servis kalmadığı için düğme onaylı ve süren işte.
  bool get canBoard =>
      _job.assignmentId != null &&
      (_job.status == MyJobStatus.approved ||
          _job.status == MyJobStatus.inProgress);

  /// O yön için kuyrukta bekleyen okutmalar. Kamerayla açılan kayıt atamayı
  /// bilmiyor; koltuğun servisiyle eşleşir.
  Map<ShuttleDirection, List<PendingBoarding>> pendingBoardings(
    AssignmentTransport transport,
  ) {
    final queue = _boardingQueue;
    final assignmentId = _job.assignmentId;
    if (queue == null || assignmentId == null) return const {};
    return {
      for (final direction in ShuttleDirection.values)
        direction: queue.entriesFor(
          assignmentId,
          direction,
          shuttleId: transport.seatFor(direction)?.shuttleId,
        ),
    };
  }

  Job? get summaryJob => _job.assignment?.job ?? _job.application?.job;

  /// Detay karar verir, yoksa özet, o da yoksa yaklaşık (ADR-0003).
  AddressPrecision get addressPrecision =>
      _detail?.addressPrecision ??
      summaryJob?.addressPrecision ??
      AddressPrecision.approximate;

  /// Yalnız **kesin** konumda. Özetin koordinatı yalnız özet de `EXACT`
  /// diyorsa: yuvarlanmış koordinat olmayan kapıya götürür (#188).
  DirectionsTarget? get directionsTarget {
    if (addressPrecision.isApproximate) return null;
    final position = _detail?.address?.position;
    final summary = summaryJob;
    final double latitude;
    final double longitude;
    if (position != null) {
      latitude = position.latitude;
      longitude = position.longitude;
    } else if (summary != null &&
        summary.hasLocation &&
        !summary.addressPrecision.isApproximate) {
      latitude = summary.latitude!;
      longitude = summary.longitude!;
    } else {
      return null;
    }
    return DirectionsTarget(
      latitude: latitude,
      longitude: longitude,
      arrival: _detail?.startDateTime ?? summary?.startDateTime,
    );
  }

  String? get companyId => _job.companyId ?? _detail?.company?.id;

  /// Atamanın `employer`'ı, yoksa ilan detayının `creator`'ı. Kartın adı ve
  /// profil bağlantısı aynı kişiyi buradan okuyor ki ayrışmasın.
  JobCreator? get individualEmployer =>
      _job.assignment?.employer ?? _detail?.creator;

  /// Detay, kayıtlar ve ulaşım ayrı ayrı ve yumuşakça yüklenir; biri düşerse
  /// sayfa kapanmaz.
  void load() {
    unawaited(_loadDetail());
    unawaited(_loadAssignmentRecords());
    unawaited(_loadTransport());
  }

  /// Önceki oturumda saklanan okutmalar gönderilsin.
  Future<void> startBoardingQueue() async {
    final queue = _boardingQueue;
    if (queue == null || !canBoard || queue.activeUserId != null) return;
    if (_users.user == null) await _users.load(silent: true);
    final userId = _users.user?.id;
    if (_disposed || userId == null) return;
    await queue.tryStartForUser(userId);
  }

  ApiException? _refreshFailure;

  /// Son tazelemenin hatasını bir kez verir; ekran toast'la söyler.
  ApiException? takeRefreshFailure() {
    final failure = _refreshFailure;
    _refreshFailure = null;
    return failure;
  }

  /// Yalnız bu kaydı tazeler. Başvuru için tek kayıt ucu yok, [ApplyProvider]
  /// listeyi çeker; kayıt atamaya dönüştüyse eldeki hâl kalır.
  Future<void> refreshWork() async {
    final assignmentId = _job.assignmentId;
    _set(() => _refreshing = true);
    try {
      if (assignmentId != null) {
        final assignment = await _assignmentService.fetchAssignment(
          assignmentId,
        );
        if (_disposed) return;
        _set(() {
          _job = MyJob.fromAssignment(assignment);
          if (assignment.transport != null) {
            _applyTransport(assignment.transport);
          }
        });
        await _loadAssignmentRecords();
        await _loadTransport();
        return;
      }

      await _applications.load(force: true);
      _rereadApplication();
    } on ApiException catch (error) {
      _refreshFailure = error;
    } finally {
      _set(() => _refreshing = false);
    }
  }

  /// [ApplyProvider.withdraw] satırı güncelliyor, `409`'da listeyi kendisi
  /// çekiyor; durum oradan okunur.
  void _rereadApplication() {
    final refreshed = _applications.appliedJobs
        .where((candidate) => candidate.id == _job.id)
        .firstOrNull;
    if (refreshed != null) _set(() => _job = refreshed);
  }

  /// Geri çekme başarılıysa satır sağlayıcıdan yeniden okunur.
  void onWithdrawn() => _rereadApplication();

  Future<void> _loadDetail() async {
    final jobId = _job.jobId;
    if (jobId == null) return;

    _set(() => _detailError = null);
    try {
      final loaded = await _jobService.getById(jobId);
      _set(() => _detail = loaded);
    } on ApiException catch (error) {
      _set(() => _detailError = error.message);
    }
  }

  Future<void> retryDetail() => _loadDetail();

  /// Oturum, iptal kaydı ve uyuşmazlıkları yalnız ilgili durumda çeker; hata
  /// sayfayı kapatmaz. Sayaç oturumlardan hemen sonra kurulur, diğer okumaları
  /// beklemez.
  Future<void> _loadAssignmentRecords() async {
    final assignmentId = _job.assignmentId;
    if (assignmentId == null) return;

    if (_mayHaveSessions) {
      try {
        final loaded = await _assignmentService.fetchWorkSessions(assignmentId);
        _set(() => _sessions = loaded);
      } on ApiException {
        // Çizelge oturumsuz çizilir.
      }
    }
    _syncElapsedTicker();

    await Future.wait([
      if (_job.status == MyJobStatus.cancelled) _loadCancellation(assignmentId),
      if (_mayHaveDispute) _loadDisputes(assignmentId),
    ]);
  }

  /// Uyuşmazlık ekranından dönünce özet tazelenir; karar verilmiş olabilir.
  Future<void> reloadRecords() => _loadAssignmentRecords();

  Future<void> _loadCancellation(String assignmentId) async {
    try {
      final loaded = await _assignmentService.fetchCancellation(assignmentId);
      _set(() => _cancellation = loaded);
    } on ApiException {
      // Atamadaki özet kullanılır.
    }
  }

  Future<void> _loadDisputes(String assignmentId) async {
    try {
      final loaded = await _assignmentService.fetchDisputes(assignmentId);
      _set(() => _disputes = Dispute.newestFirst(loaded));
    } on ApiException {
      // Özet kartı çizilmez.
    }
  }

  /// Yalnız emanette para olmuşsa; onay bekleyen ve reddedilmişte istek boşuna.
  bool get _mayHaveDispute => switch (_job.status) {
    MyJobStatus.awaitingApproval || MyJobStatus.rejected => false,
    _ => true,
  };

  bool get _mayHaveSessions => switch (_job.status) {
    MyJobStatus.approved ||
    MyJobStatus.inProgress ||
    MyJobStatus.completed ||
    MyJobStatus.past ||
    MyJobStatus.cancelled => true,
    MyJobStatus.pending ||
    MyJobStatus.awaitingApproval ||
    MyJobStatus.rejected ||
    MyJobStatus.applicationRejected ||
    MyJobStatus.withdrawn ||
    MyJobStatus.unknown => false,
  };

  /// Yalnız koltuk seçilebilen atamada. `404` plan yok demek, kart kalkar;
  /// başka hata eldeki görünümü korur.
  Future<void> _loadTransport() async {
    final assignmentId = _job.assignmentId;
    if (assignmentId == null || !canSelectSeat) return;

    try {
      final loaded = await _transportService.fetchAssignmentTransport(
        assignmentId,
      );
      _set(() => _applyTransport(loaded));
    } on ApiException catch (error) {
      if (error.type == ApiErrorType.notFound) {
        _set(() => _applyTransport(null));
      }
    }
  }

  /// Okutma ekranından dönünce biniş durumu yeniden okunur.
  Future<void> reloadTransport() => _loadTransport();

  static Set<ShuttleDirection> _seatedDirections(
    AssignmentTransport? transport,
  ) => {
    if (transport != null)
      for (final direction in ShuttleDirection.values)
        if (transport.selectedStop(direction) != null) direction,
  };

  void _applyTransport(AssignmentTransport? loaded) {
    final before = _seatedDirections(_transport);
    final after = _seatedDirections(loaded);
    _droppedSeatDirections = {
      ..._droppedSeatDirections,
      ...before.difference(after),
    }..removeAll(after);
    _transport = loaded;
  }

  /// `409` ve `404`'te görünüm yeniden okunur; doluluk bayat.
  Future<Result<void>?> selectSeat(
    ShuttleDirection direction, {
    required String shuttleId,
    required String stopId,
  }) async {
    final assignmentId = _job.assignmentId;
    if (assignmentId == null || _seatBusyDirection != null) return null;

    _set(() => _seatBusyDirection = direction);
    try {
      final updated = await _transportService.selectSeat(
        assignmentId,
        shuttleId: shuttleId,
        stopId: stopId,
      );
      _set(() => _applyTransport(updated));
      return const Result.ok(null);
    } on ApiException catch (error) {
      final stale =
          error.type.serverStateMoved ||
          error.type == ApiErrorType.notFound ||
          TransportErrorCodes.seatConflicts.contains(error.errorCode);
      if (stale) await _loadTransport();
      return Result.failure(error);
    } finally {
      _set(() => _seatBusyDirection = null);
    }
  }

  void dismissBoarding(String clientEventId) {
    unawaited(_boardingQueue?.dismiss(clientEventId));
  }

  void _onBoardingQueueChanged() {
    final queue = _boardingQueue;
    if (queue == null || _disposed) return;
    notifyListeners();
    if (queue.deliveryRevision == _boardingRevision) return;
    _boardingRevision = queue.deliveryRevision;
    unawaited(_loadTransport());
  }

  void _syncElapsedTicker() {
    if (openSession == null) {
      _elapsedTicker?.cancel();
      _elapsedTicker = null;
      return;
    }
    _elapsedTicker ??= Timer.periodic(
      const Duration(minutes: 1),
      (_) => _set(() {}),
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
    _elapsedTicker?.cancel();
    actions.removeListener(notifyListeners);
    _reviews.removeListener(notifyListeners);
    _boardingQueue?.removeListener(_onBoardingQueueChanged);
    actions.dispose();
    super.dispose();
  }
}
