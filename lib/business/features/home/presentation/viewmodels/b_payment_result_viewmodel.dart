import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/jobs/models/assignment.dart';
import 'package:koala/employee/features/jobs/services/assignment_service.dart';
import 'package:koala/product/network/api_exception.dart';

/// Iyzico dönüşünün sonucu. Sonuç her zaman atama ucundan yeniden okunur;
/// yönlendirme URL'sindeki durum finansal kanıt değil. Tahsilat beklerken
/// sonlu bir sırayla yeniden sorar; uygulama arka plandayken sormaz.
class BPaymentResultViewModel extends ChangeNotifier
    with WidgetsBindingObserver {
  BPaymentResultViewModel({
    required this._assignmentId,
    AssignmentService? service,
    DateTime Function()? now,
    Future<void> Function(Duration)? delay,
  }) : _service = service ?? AssignmentService(),
       _clock = now ?? DateTime.now,
       _wait = delay ?? Future<void>.delayed {
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadInitially());
  }

  /// Web'deki mutabakat penceresiyle aynı, sonlu sıra.
  static const _pollDelays = [
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 4),
  ];

  bool _isLoading = true;
  bool _isRefreshing = false;
  bool _isPolling = false;
  bool _automaticPollingFinished = false;
  bool _isAppActive = true;
  String? _error;
  Assignment? _assignment;
  Future<bool>? _requestInFlight;
  int _nextPollIndex = 0;
  int _pollGeneration = 0;

  final String _assignmentId;
  final AssignmentService _service;
  final DateTime Function() _clock;
  final Future<void> Function(Duration) _wait;
  bool _disposed = false;

  DateTime get _now => _clock();

  Future<void> _delay(Duration duration) => _wait(duration);

  bool get isLoading => _isLoading;
  bool get isRefreshing => _isRefreshing;
  bool get isPolling => _isPolling;
  bool get automaticPollingFinished => _automaticPollingFinished;
  String? get error => _error;
  Assignment? get assignment => _assignment;

  bool get _isPending =>
      _assignment?.paymentStatus == PaymentStatus.pendingCollection;

  @override
  void dispose() {
    _disposed = true;
    _isAppActive = false;
    _pollGeneration++;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_isAppActive) return;
      _isAppActive = true;
      _cancelWaitingPoll();
      unawaited(_refreshAfterResume());
      return;
    }

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _isAppActive = false;
      _cancelWaitingPoll();
    }
  }

  Future<void> _loadInitially() async {
    final succeeded = await _refresh(initial: true);
    if (_disposed || !_isAppActive || !succeeded || !_isPending) return;
    _startPolling(resetBudget: true);
  }

  Future<void> _refreshAfterResume() async {
    final succeeded = await _refresh();
    if (_disposed || !_isAppActive || !succeeded || !_isPending) return;
    _startPolling();
  }

  Future<void> retry() async {
    if (_requestInFlight != null) return;
    _cancelWaitingPoll();
    final succeeded = await _refresh();
    if (_disposed || !_isAppActive || !succeeded || !_isPending) return;
    _startPolling();
  }

  /// Aynı anda tek sorgu; aynı turda buluşan tetikler aynı Future'ı paylaşır,
  /// eski yanıt yeni durumu ezemez.
  Future<bool> _refresh({bool initial = false}) {
    final current = _requestInFlight;
    if (current != null) return current;

    late final Future<bool> operation;
    operation = _performRefresh(initial: initial).whenComplete(() {
      if (identical(_requestInFlight, operation)) {
        _requestInFlight = null;
      }
    });
    _requestInFlight = operation;
    return operation;
  }

  Future<bool> _performRefresh({required bool initial}) async {
    if (_disposed) return false;
    _set(() {
      if (initial && _assignment == null) {
        _isLoading = true;
      } else {
        _isRefreshing = true;
      }
      _error = null;
    });

    try {
      final assignment = await _service.fetchAssignment(_assignmentId);
      if (_disposed) return false;
      _set(() {
        _assignment = assignment;
        _isLoading = false;
        _isRefreshing = false;
      });
      return true;
    } on ApiException catch (error) {
      if (_disposed) return false;
      _set(() {
        _error = error.message;
        _isLoading = false;
        _isRefreshing = false;
      });
      return false;
    }
  }

  void _startPolling({bool resetBudget = false}) {
    if (resetBudget) {
      _nextPollIndex = 0;
      _automaticPollingFinished = false;
    }
    if (_disposed || !_isAppActive || !_isPending || _isPolling) return;
    if (_nextPollIndex >= _pollDelays.length) {
      _finishPolling(exhausted: true);
      return;
    }

    final generation = ++_pollGeneration;
    _set(() {
      _isPolling = true;
      _automaticPollingFinished = false;
    });
    unawaited(_runPolling(generation));
  }

  Future<void> _runPolling(int generation) async {
    while (!_disposed &&
        _isAppActive &&
        generation == _pollGeneration &&
        _isPending &&
        _nextPollIndex < _pollDelays.length) {
      final duration = _pollDelays[_nextPollIndex++];
      final dueAt = _now.add(duration);
      await _delay(duration);
      if (_disposed ||
          !_isAppActive ||
          generation != _pollGeneration ||
          !_isPending) {
        return;
      }

      // Bekleme erken dönerse sıkı döngüye girmek yerine pencere kapanır.
      if (_now.isBefore(dueAt)) {
        _finishPolling(exhausted: true, generation: generation);
        return;
      }

      await _refresh();
      if (_disposed ||
          !_isAppActive ||
          generation != _pollGeneration ||
          !_isPending) {
        if (!_disposed && generation == _pollGeneration) {
          _finishPolling(generation: generation);
        }
        return;
      }
    }

    if (!_disposed && generation == _pollGeneration) {
      _finishPolling(
        exhausted: _isPending && _nextPollIndex >= _pollDelays.length,
        generation: generation,
      );
    }
  }

  void _cancelWaitingPoll() {
    _pollGeneration++;
    if (_disposed || !_isPolling) return;
    _set(() => _isPolling = false);
  }

  void _finishPolling({bool exhausted = false, int? generation}) {
    if (_disposed || (generation != null && generation != _pollGeneration)) {
      return;
    }
    _set(() {
      _isPolling = false;
      if (exhausted) _automaticPollingFinished = true;
    });
  }

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }
}
