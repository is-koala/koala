import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:koala/product/features/transport/models/boarding.dart';
import 'package:koala/product/features/transport/models/boarding_failure.dart';
import 'package:koala/product/features/transport/services/transport_service.dart';
import 'package:koala/product/network/api_exception.dart';

class BoardingStopGroup {
  BoardingStopGroup({
    required this.stopId,
    required this.stopName,
    required this.scheduledAt,
  });

  final String stopId;
  final String stopName;
  final DateTime scheduledAt;
  final List<ShuttleBoardingRow> rows = [];

  int get boardedCount => rows.where((row) => row.boarded).length;
}

/// Elle işaretlemenin sonucu; ekran mesajı bildirime çevirir.
typedef BoardingMarkResult = ({bool succeeded, String message});

/// Servisin biniş listesi (#217): durak ve saate göre koltuklar, durum ve
/// bayraklar. İşveren elle işaretleyebilir.
class BShuttleBoardingsViewModel extends ChangeNotifier {
  BShuttleBoardingsViewModel({
    required this.shuttleId,
    this.shuttleName,
    TransportService? transportService,
  }) : _service = transportService ?? TransportService() {
    unawaited(load());
  }

  final String shuttleId;
  final String? shuttleName;
  final TransportService _service;
  bool _disposed = false;

  /// İlk yükleme bitene kadar `null`.
  List<ShuttleBoardingRow>? _rows;
  List<ShuttleBoardingRow>? get rows => _rows;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  /// İşareti sunucuda olan koltuk; düğmeleri kilitli.
  String? _busySeatId;
  String? get busySeatId => _busySeatId;

  int _generation = 0;

  String get title {
    final name = shuttleName?.trim();
    return name == null || name.isEmpty ? 'Biniş listesi' : name;
  }

  List<BoardingStopGroup> get groupedRows {
    final groups = <String, BoardingStopGroup>{};
    for (final row in _rows ?? const <ShuttleBoardingRow>[]) {
      final key = '${row.stopId}|${row.scheduledAt.toIso8601String()}';
      groups
          .putIfAbsent(
            key,
            () => BoardingStopGroup(
              stopId: row.stopId,
              stopName: row.stopName,
              scheduledAt: row.scheduledAt,
            ),
          )
          .rows
          .add(row);
    }
    final sorted = groups.values.toList()
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    for (final group in sorted) {
      group.rows.sort((a, b) => a.displayName.compareTo(b.displayName));
    }
    return sorted;
  }

  /// Liste zaten görünürken düşerse hata satırı yerine bildirim için metin
  /// döner; aksi hâlde `null`.
  Future<String?> load() async {
    final generation = ++_generation;
    _set(() => _errorMessage = null);
    try {
      final loaded = await _service.fetchShuttleBoardings(shuttleId);
      if (_disposed || generation != _generation) return null;
      _set(() => _rows = loaded);
      return null;
    } on ApiException catch (error) {
      if (_disposed || generation != _generation) return null;
      final message = error.type == ApiErrorType.notFound
          ? 'Servis bulunamadı ya da bu servisi yönetme yetkiniz yok.'
          : BoardingFailure.classify(error)
                .message(BoardingActor.employer, serverMessage: error.message);
      if (_rows != null) return message;
      _set(() => _errorMessage = message);
      return null;
    }
  }

  /// Listeden işaret; token yok, kaynak `EMPLOYER_MARKED`. Başka işaret
  /// sürüyorsa `null`.
  Future<BoardingMarkResult?> mark(
    ShuttleBoardingRow row,
    BoardingKind kind,
  ) async {
    if (_busySeatId != null) return null;
    _set(() => _busySeatId = row.seatAssignmentId);
    try {
      final event = await _service.markSeatBoarding(
        row.seatAssignmentId,
        clientEventId: newBoardingClientEventId(),
        kind: kind,
      );
      _set(() => _replaceRow(row.seatAssignmentId, event));
      return (
        succeeded: true,
        message: kind == BoardingKind.boarded
            ? '${row.displayName} bindi olarak işaretlendi.'
            : '${row.displayName} binmedi olarak işaretlendi.',
      );
    } on ApiException catch (error) {
      final failure = BoardingFailure.classify(error);
      if (failure.staleView || failure == BoardingFailure.invalidQr) {
        unawaited(load());
      }
      return (
        succeeded: false,
        message: failure.message(
          BoardingActor.employer,
          serverMessage: error.message,
        ),
      );
    } finally {
      _set(() => _busySeatId = null);
    }
  }

  void _replaceRow(String seatAssignmentId, BoardingEvent event) {
    final current = _rows;
    if (current == null) return;
    _rows = [
      for (final row in current)
        row.seatAssignmentId == seatAssignmentId ? row.withEvent(event) : row,
    ];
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
