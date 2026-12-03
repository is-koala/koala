import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/chat/services/chat_service.dart';
import 'package:koala/employee/features/jobs/models/assignment.dart';
import 'package:koala/employee/features/jobs/models/my_job.dart';
import 'package:koala/employee/features/jobs/models/work_session.dart';
import 'package:koala/employee/features/jobs/presentation/providers/apply_provider.dart';
import 'package:koala/employee/features/jobs/presentation/providers/review_provider.dart';
import 'package:koala/employee/features/jobs/presentation/providers/timesheet_queue_provider.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/work_actions.dart';
import 'package:koala/employee/features/jobs/services/assignment_service.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/product/network/api_exception.dart';

/// İşlerim'in durumu: atamalar sunucudan, bekleyen başvurular
/// [ApplyProvider]'dan; backend ikisini ayrı tutuyor.
class MyJobsViewModel extends ChangeNotifier {
  MyJobsViewModel({
    required this._applications,
    required this._reviews,
    required UserProvider users,
    TimesheetQueueProvider? timesheetQueue,
    AssignmentService? assignmentService,
    ChatService? chatService,
  }) : _assignmentService = assignmentService ?? AssignmentService() {
    actions = WorkActions(
      assignments: _assignmentService,
      chats: chatService ?? ChatService(),
      users: users,
      applications: _applications,
      timesheetQueue: timesheetQueue,
      refreshWork: _loadJobs,
    );
    actions.addListener(notifyListeners);
    _applications.addListener(notifyListeners);
    _reviews.addListener(notifyListeners);
  }

  final ApplyProvider _applications;
  final ReviewProvider _reviews;
  final AssignmentService _assignmentService;

  /// Satır eylemleri; İşlerim bir eylemden sonra bütün listeyi tazeler, çünkü
  /// satır başka bölüme taşınıyor.
  late final WorkActions actions;

  static const int collapsedPastJobCount = 2;

  List<MyJob> _assignments = const [];
  bool _loading = true;
  String? _errorMessage;
  bool _showAllPastJobs = false;
  bool _disposed = false;

  /// Süren işlerin açık oturumları; aynı anda tek süren iş olduğu için N+1
  /// değil. `null` "okundu, açık yok".
  final Map<String, WorkSession?> _openSessions = {};

  /// Süre `now()` ile hesaplanıyor; çizilmezse donuk kalır. Dakikada bir yeter.
  Timer? _elapsedTicker;

  bool get loading => _loading;

  String? get errorMessage => _errorMessage;

  /// Atamalardan gelen satırlar.
  List<MyJob> get assignments => _assignments;

  List<MyJob> get appliedJobs => _applications.appliedJobs;

  bool get showAllPastJobs => _showAllPastJobs;

  WorkSession? openSessionOf(String? assignmentId) =>
      _openSessions[assignmentId];

  bool hasReviewed(Assignment? assignment) => _reviews.hasReviewed(assignment);

  /// Başvurular önce, atamalar sonra.
  List<MyJob> jobsByStatus(MyJobStatus status) => [
    ...appliedJobs.where((job) => job.status == status),
    ..._assignments.where((job) => job.status == status),
  ];

  /// Kapanmış her iş tek bölümde. Karar [MyJob.isClosed]'da; elle saymak yeni
  /// durumu derleyici uyarmadan düşürür. Atamalar önce.
  List<MyJob> get closedJobs => [
    ..._assignments.where((job) => job.isClosed),
    ...appliedJobs.where((job) => job.isClosed),
  ];

  void togglePastJobs() {
    _showAllPastJobs = !_showAllPastJobs;
    notifyListeners();
  }

  /// İlk açılış: atamalar ve başvurular.
  Future<void> load() async {
    unawaited(_applications.load());
    await _loadJobs();
  }

  Future<void> reload() async {
    await _loadJobs();
    await _applications.load(force: true);
  }

  Future<void> _loadJobs() async {
    _loading = _assignments.isEmpty;
    _errorMessage = null;
    _notify();

    try {
      final page = await _assignmentService.fetchMyAssignments();
      if (_disposed) return;
      _assignments = page.assignments
          .map(MyJob.fromAssignment)
          .toList(growable: false);
      await _loadOpenSessions();
    } on ApiException catch (error) {
      _errorMessage = error.message;
    } finally {
      _loading = false;
      _notify();
    }
  }

  /// Çekilemezse satır "Giriş Yap" gösterir, sunucu gerekirse `409` ile
  /// düzeltir.
  Future<void> _loadOpenSessions() async {
    final ids = _assignments
        .where((job) => job.status == MyJobStatus.inProgress)
        .map((job) => job.assignmentId)
        .whereType<String>()
        .toList(growable: false);

    _openSessions.removeWhere((id, _) => !ids.contains(id));

    for (final id in ids) {
      try {
        final sessions = await _assignmentService.fetchWorkSessions(id);
        if (_disposed) return;
        _openSessions[id] = sessions
            .where((session) => session.isOpen)
            .firstOrNull;
      } on ApiException {
        _openSessions.remove(id);
      }
    }
    _syncElapsedTicker();
  }

  void _syncElapsedTicker() {
    final hasOpenSession = _openSessions.values.any(
      (session) => session != null,
    );
    if (!hasOpenSession) {
      _elapsedTicker?.cancel();
      _elapsedTicker = null;
      return;
    }
    _elapsedTicker ??= Timer.periodic(
      const Duration(minutes: 1),
      (_) => _notify(),
    );
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _elapsedTicker?.cancel();
    actions.removeListener(notifyListeners);
    _applications.removeListener(notifyListeners);
    _reviews.removeListener(notifyListeners);
    actions.dispose();
    super.dispose();
  }
}
