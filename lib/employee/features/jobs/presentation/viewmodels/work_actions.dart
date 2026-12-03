import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/chat/models/conversation.dart';
import 'package:koala/employee/features/chat/models/messaging_availability.dart';
import 'package:koala/employee/features/chat/services/chat_service.dart';
import 'package:koala/employee/features/jobs/models/cancellation.dart';
import 'package:koala/employee/features/jobs/models/my_job.dart';
import 'package:koala/employee/features/jobs/models/timesheet_event.dart';
import 'package:koala/employee/features/jobs/presentation/providers/apply_provider.dart';
import 'package:koala/employee/features/jobs/presentation/providers/timesheet_queue_provider.dart';
import 'package:koala/employee/features/jobs/services/assignment_service.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// Konum alınamazsa `null`; sunucu konumsuz mesai kaydını kabul ediyor.
typedef PositionReader = Future<Position?> Function();

/// İş satırındaki eylemler; İşlerim ve iş detayı aynı kurallarla sunsun diye
/// (#177) iki ViewModel de bunu taşır. İskelet: satırı kilitle, isteği at,
/// başarıda [refreshWork] ile tazele; `409`'da da tazele, kayıt bayattır.
///
/// Diyaloglar ve toast'lar ekranda (`WorkActionsView`); burada yalnız istek,
/// kilit ve sonuç var.
class WorkActions extends ChangeNotifier {
  WorkActions({
    required this._assignments,
    required this._chats,
    required this._users,
    required this._applications,
    required this._refreshWork,
    this._timesheetQueue,
    PositionReader? currentPosition,
  }) : _currentPosition = currentPosition ?? _devicePosition {
    _timesheetQueue?.addListener(_onTimesheetQueueChanged);
    _applications.addListener(_onApplicationsChanged);
    _withdrawing = _applications.withdrawingId != null;
  }

  final AssignmentService _assignments;
  final ChatService _chats;
  final UserProvider _users;
  final ApplyProvider _applications;
  final TimesheetQueueProvider? _timesheetQueue;
  final Future<void> Function() _refreshWork;
  final PositionReader _currentPosition;

  /// Bu sürede iptal edilemez hâle gelen iş; sunucu `409` yerine bayrak
  /// döndürüyor.
  static const ApiException notCancellableError = ApiException(
    message: 'Bu iş artık iptal edilemez',
    type: ApiErrorType.businessRule,
  );

  String? _timesheetBusyAssignmentId;
  String? _assignmentActionId;
  String? _respondingAssignmentId;
  String? _openingChatJobId;
  bool _withdrawing = false;
  int _timesheetDeliveryRevision = 0;
  int _timesheetDeliveries = 0;
  bool _disposed = false;

  String? get timesheetBusyAssignmentId => _timesheetBusyAssignmentId;

  /// İptal ya da uyuşmazlık süren atama.
  String? get assignmentActionId => _assignmentActionId;

  /// Kullanıcı aynı anda tek atamaya cevap veriyor; tek alan yeter.
  String? get respondingAssignmentId => _respondingAssignmentId;

  String? get openingChatJobId => _openingChatJobId;

  bool get withdrawing => _withdrawing;

  /// Kuyruktaki mesai kaydı sunucuya ulaştıkça artar; ekran bir öncekinden
  /// büyükse "gönderildi" der.
  int get timesheetDeliveries => _timesheetDeliveries;

  /// Kuyruğun bekleyen olayları; mesai düğmesi son olaya göre çizilir.
  List<TimesheetEvent> get queuedEvents =>
      _timesheetQueue?.events ?? const <TimesheetEvent>[];

  List<TimesheetEvent> queuedEventsFor(String assignmentId) =>
      _timesheetQueue?.eventsForAssignment(assignmentId) ??
      const <TimesheetEvent>[];

  Future<void> refreshWork() => _refreshWork();

  /// Çevrimdışı mesai kuyruğunu oturum sahibi için başlatır; başlatılamazsa
  /// `false`.
  Future<bool> startTimesheetQueue() async {
    final queue = _timesheetQueue;
    if (queue == null) return true;
    _announceTimesheetDelivery(queue);
    try {
      if (_users.user == null) await _users.load(silent: true);
      final userId = _users.user?.id;
      if (userId == null || queue.activeUserId == userId) return true;
      return await queue.tryStartForUser(userId);
    } catch (_) {
      return false;
    }
  }

  /// İlan üzerinden işverenle konuşmayı açar. Kapı kapalıysa satır bayattır,
  /// tazelenir.
  Future<Result<Conversation>?> openChat(MyJob job) async {
    final jobId = job.jobId;
    final currentUser = _users.user;
    if (jobId == null || currentUser == null || _openingChatJobId != null) {
      return null;
    }

    _set(() => _openingChatJobId = jobId);
    try {
      final result = await Result.guard(
        () => _chats.openConversationForJob(
          jobId: jobId,
          currentUserId: currentUser.id,
        ),
      );
      final error = result.errorOrNull;
      if (error != null &&
          MessagingAvailability.fromErrorCode(error.errorCode) != null) {
        await _refreshWork();
      }
      return result;
    } finally {
      _set(() => _openingChatJobId = null);
    }
  }

  /// Liste [ApplyProvider]'da güncellenir; `409`'da sağlayıcı listeyi çeker.
  Future<Result<void>?> withdraw(MyJob job) async {
    if (_withdrawing) return null;
    return _applications.withdraw(job.id);
  }

  /// İptalden önce kesintiyi sunucuya sorar. Önizleme alınamazsa `Ok(null)`:
  /// ekran kuralı kelimeyle anlatır, iptal hakkı kalkmaz.
  Future<Result<CancellationPreview?>?> previewCancellation(MyJob job) async {
    final assignmentId = job.assignmentId;
    if (assignmentId == null || _assignmentActionId != null) return null;

    _set(() => _assignmentActionId = assignmentId);
    CancellationPreview? preview;
    try {
      preview = await _assignments.fetchCancellationPreview(assignmentId);
    } on ApiException {
      preview = null;
    } finally {
      _set(() => _assignmentActionId = null);
    }

    if (preview != null && !preview.cancellableNow) {
      await _refreshWork();
      return const Result.failure(notCancellableError);
    }
    return Result.ok(preview);
  }

  /// Sonuç başarı mesajı.
  Future<Result<String>?> cancel(MyJob job, String reason) =>
      _runAssignmentAction(job, (id) async {
        final cancellation = await _assignments.cancel(
          assignmentId: id,
          reason: reason,
        );
        return cancellation.hasFee
            ? 'İş iptal edildi · %${cancellation.feePercent} kesinti uygulandı'
            : 'İş iptal edildi';
      });

  /// Ödemeyi ve otomatik tamamlamayı dondurur. Sonuç başarı mesajı.
  Future<Result<String>?> openDispute(MyJob job, String reason) =>
      _runAssignmentAction(job, (id) async {
        await _assignments.openDispute(assignmentId: id, reason: reason);
        return 'Sorun bildirildi, Koala inceleyecek';
      });

  Future<Result<String>?> _runAssignmentAction(
    MyJob job,
    Future<String> Function(String assignmentId) action,
  ) async {
    final assignmentId = job.assignmentId;
    if (assignmentId == null || _assignmentActionId != null) return null;

    _set(() => _assignmentActionId = assignmentId);
    try {
      final result = await Result.guard(() => action(assignmentId));
      switch (result) {
        case Ok():
          await _refreshWork();
        case Failure(:final error):
          if (error.type.serverStateMoved) await _refreshWork();
      }
      return result;
    } finally {
      _set(() => _assignmentActionId = null);
    }
  }

  /// Sonuç başarı mesajı. Atama başka cihazdan cevaplanmış ya da iptal
  /// edilmiş olabilir; `409`'da liste tazelenir.
  Future<Result<String>?> respond(MyJob job, {required bool accepted}) async {
    final assignmentId = job.assignmentId;
    if (assignmentId == null || _respondingAssignmentId != null) return null;

    _set(() => _respondingAssignmentId = assignmentId);
    try {
      final result = await Result.guard(
        () => _assignments.respond(
          assignmentId: assignmentId,
          accepted: accepted,
        ),
      );
      switch (result) {
        case Ok():
          await _refreshWork();
          return Result.ok(accepted ? 'İşi kabul ettiniz' : 'İşi reddettiniz');
        case Failure(:final error):
          if (error.type.serverStateMoved) await _refreshWork();
          return Result.failure(error);
      }
    } finally {
      _set(() => _respondingAssignmentId = null);
    }
  }

  /// `null`: kayıt cihazda saklanamadı (kuyruk ya da oturum yok).
  Future<TimesheetSubmission?> checkIn(MyJob job) => _runTimesheetAction(
    job,
    (queue, id, position) => queue.recordCheckIn(
      assignmentId: id,
      latitude: position?.latitude,
      longitude: position?.longitude,
    ),
  );

  Future<TimesheetSubmission?> checkOut(MyJob job) => _runTimesheetAction(
    job,
    (queue, id, position) => queue.recordCheckOut(
      assignmentId: id,
      latitude: position?.latitude,
      longitude: position?.longitude,
    ),
  );

  Future<TimesheetSubmission?> _runTimesheetAction(
    MyJob job,
    Future<TimesheetSubmission> Function(
      TimesheetQueueProvider queue,
      String id,
      Position? position,
    )
    action,
  ) async {
    final assignmentId = job.assignmentId;
    final queue = _timesheetQueue;
    if (assignmentId == null || _timesheetBusyAssignmentId != null) {
      return null;
    }

    _set(() => _timesheetBusyAssignmentId = assignmentId);
    try {
      if (queue == null) return null;
      if (queue.activeUserId == null) {
        if (_users.user == null) await _users.load(silent: true);
        final userId = _users.user?.id;
        if (userId == null) return null;
        await queue.startForUser(userId);
      }
      final submission = await action(
        queue,
        assignmentId,
        await _currentPosition(),
      );
      // Ekran kuyruğa henüz bağlanmadıysa teslimat burada sayılır.
      if (submission == TimesheetSubmission.sent) {
        _announceTimesheetDelivery(queue);
      }
      return submission;
    } catch (_) {
      return null;
    } finally {
      _set(() => _timesheetBusyAssignmentId = null);
    }
  }

  static Future<Position?> _devicePosition() async {
    try {
      return await Geolocator.getCurrentPosition();
    } catch (_) {
      return null;
    }
  }

  void _onTimesheetQueueChanged() {
    final queue = _timesheetQueue;
    if (queue == null || _disposed) return;
    _announceTimesheetDelivery(queue);
    notifyListeners();
  }

  void _announceTimesheetDelivery(TimesheetQueueProvider queue) {
    if (queue.deliveryRevision == _timesheetDeliveryRevision) return;
    _timesheetDeliveryRevision = queue.deliveryRevision;
    if (queue.takeDeliveryAcknowledgement() == null) return;
    _timesheetDeliveries++;
    unawaited(_refreshWork());
  }

  void _onApplicationsChanged() {
    final withdrawing = _applications.withdrawingId != null;
    if (withdrawing == _withdrawing) return;
    _set(() => _withdrawing = withdrawing);
  }

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timesheetQueue?.removeListener(_onTimesheetQueueChanged);
    _applications.removeListener(_onApplicationsChanged);
    super.dispose();
  }
}
