import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/jobs/presentation/providers/boarding_queue_provider.dart';
import 'package:koala/employee/features/jobs/services/worker_boarding_submitter.dart';
import 'package:koala/product/features/transport/models/boarding.dart';
import 'package:koala/product/features/transport/models/transport_plan.dart';

/// Sunucuya gitmeden düşen okutma.
enum WorkerScanIssue {
  /// Okutulan QR beklenen servisin değil.
  wrongShuttle,

  /// Kayıt cihazda da saklanamadı.
  notSaved,
}

/// İşçinin servis QR'ını okutması. Ret sonrası kamera açık kalır ([rejected]);
/// kayıt ya da kuyruk ekranı kapatır ([finished]).
class WorkerBoardingScanViewModel extends ChangeNotifier {
  WorkerBoardingScanViewModel({
    required this._submitter,
    this.assignmentId,
    this.direction,
    this.expectedShuttleId,
  });

  final WorkerBoardingSubmitter _submitter;
  final String? assignmentId;
  final ShuttleDirection? direction;

  /// Biliniyorsa yanlış servis çevrimdışıyken de hemen söylenir; son söz
  /// sunucunun.
  final String? expectedShuttleId;

  bool _busy = false;
  BoardingSubmission? _rejected;
  WorkerScanIssue? _issue;
  BoardingSubmission? _finished;
  bool _disposed = false;

  bool get busy => _busy;

  /// Son okutmanın reddi; kamera açık.
  BoardingSubmission? get rejected => _rejected;

  WorkerScanIssue? get issue => _issue;

  /// Kaydedildi ya da kuyruğa alındı; kamera kapalı.
  BoardingSubmission? get finished => _finished;

  Future<void> onToken(BoardingToken token, DateTime capturedAt) async {
    if (_busy || _finished != null) return;

    final expected = expectedShuttleId?.toLowerCase();
    if (expected != null && expected != token.subjectId) {
      _set(() {
        _rejected = null;
        _issue = WorkerScanIssue.wrongShuttle;
      });
      return;
    }

    _set(() {
      _busy = true;
      _rejected = null;
      _issue = null;
    });
    try {
      final submission = await _submitter.submit(
        token: token,
        capturedAt: capturedAt,
        assignmentId: assignmentId,
        direction: direction,
      );
      _set(() {
        if (submission is BoardingRejected) {
          _rejected = submission;
        } else {
          _finished = submission;
        }
      });
    } catch (_) {
      // Hata metni token taşıyabilir; yazdırılmıyor.
      _set(() => _issue = WorkerScanIssue.notSaved);
    } finally {
      _set(() => _busy = false);
    }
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
