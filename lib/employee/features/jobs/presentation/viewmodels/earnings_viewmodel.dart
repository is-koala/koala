import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/jobs/models/assignment.dart';
import 'package:koala/employee/features/jobs/models/payout.dart';
import 'package:koala/employee/features/jobs/services/assignment_service.dart';
import 'package:koala/employee/features/jobs/services/payout_service.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// Kazançlarım: ödeme çıkışları ve özet toplamlar.
class EarningsViewModel extends ChangeNotifier {
  EarningsViewModel({
    PayoutService? service,
    AssignmentService? assignmentService,
  }) : _service = service ?? PayoutService(),
       _assignmentService = assignmentService ?? AssignmentService();

  final PayoutService _service;
  final AssignmentService _assignmentService;

  List<Payout> _payouts = const [];
  Map<String, Assignment> _assignments = const {};
  bool _isLoading = true;
  String? _errorMessage;
  String? _openingPayoutId;
  bool _disposed = false;

  List<Payout> get payouts => _payouts;

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  /// Atama çekilen ödeme; satırları kilitliyor.
  String? get openingPayoutId => _openingPayoutId;

  Assignment? assignmentOf(Payout payout) =>
      _assignments[payout.jobAssignmentId];

  /// Ödemeleri yükler; atama başlıkları ikinci istek ve listeyi bekletmez.
  Future<void> load() async {
    _isLoading = _payouts.isEmpty;
    _errorMessage = null;
    _notify();

    try {
      _payouts = await _service.fetchMyPayouts();
      if (_disposed) return;
      unawaited(_loadAssignments());
    } on ApiException catch (error) {
      _errorMessage = error.message;
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  Future<void> _loadAssignments() async {
    try {
      final page = await _assignmentService.fetchMyAssignments();
      _assignments = {
        for (final assignment in page.assignments) assignment.id: assignment,
      };
      _notify();
    } on ApiException {
      // Atama etiketi yardımcı bilgi; listeyi kapatmaz.
    }
  }

  /// Ödemenin atamasını verir; listede yoksa kimliğiyle çeker. Başka satır
  /// açılırken `null`.
  Future<Result<Assignment>?> resolveAssignment(Payout payout) async {
    if (_openingPayoutId != null) return null;
    final known = assignmentOf(payout);
    if (known != null) return Result.ok(known);

    _openingPayoutId = payout.id;
    _notify();
    final result = await Result.guard(
      () => _assignmentService.fetchAssignment(payout.jobAssignmentId),
    );
    if (result case Ok(:final value)) {
      _assignments = {..._assignments, value.id: value};
    }
    _openingPayoutId = null;
    _notify();
    return result;
  }

  List<CurrencyTotal> totalsFor(Set<PayoutStatus> statuses) {
    final grouped = <String, List<String>>{};
    for (final payout in _payouts.where(
      (payout) => statuses.contains(payout.status),
    )) {
      grouped.putIfAbsent(payout.currency, () => []).add(payout.amount);
    }

    if (grouped.isEmpty) {
      final fallbackCurrency = _payouts.firstOrNull?.currency ?? 'TRY';
      return [CurrencyTotal(currency: fallbackCurrency, amount: '0')];
    }

    return [
      for (final entry in grouped.entries)
        CurrencyTotal(
          currency: entry.key,
          amount: _sumDecimalStrings(entry.value),
        ),
    ];
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Ondalıkları kayan noktaya çevirmeden toplar; yalnız özet, komisyon
  /// hesaplamaz.
  static String _sumDecimalStrings(Iterable<String> values) {
    final decimals = values.map(_FixedDecimal.parse).toList();
    if (decimals.isEmpty) return '0';

    final scale = decimals.fold<int>(
      0,
      (maximum, decimal) => decimal.scale > maximum ? decimal.scale : maximum,
    );
    final total = decimals.fold<BigInt>(BigInt.zero, (sum, decimal) {
      return sum + decimal.unscaled * _powerOfTen(scale - decimal.scale);
    });

    return _FixedDecimal(unscaled: total, scale: scale).toPlainString();
  }

  static BigInt _powerOfTen(int exponent) => BigInt.from(10).pow(exponent);
}

/// Tek para birimindeki toplam; ondalık metin olarak.
class CurrencyTotal {
  const CurrencyTotal({required this.currency, required this.amount});

  final String currency;
  final String amount;
}

class _FixedDecimal {
  const _FixedDecimal({required this.unscaled, required this.scale});

  final BigInt unscaled;
  final int scale;

  factory _FixedDecimal.parse(String value) {
    final match = RegExp(r'^([+-]?)(\d+)(?:\.(\d+))?$').firstMatch(value);
    if (match == null) throw FormatException('Geçersiz ondalık tutar: $value');

    final sign = match.group(1) == '-' ? -1 : 1;
    final whole = match.group(2)!;
    final fraction = match.group(3) ?? '';
    return _FixedDecimal(
      unscaled: BigInt.parse('$whole$fraction') * BigInt.from(sign),
      scale: fraction.length,
    );
  }

  String toPlainString() {
    final negative = unscaled.isNegative;
    final digits = unscaled.abs().toString().padLeft(scale + 1, '0');
    final sign = negative ? '-' : '';
    if (scale == 0) return '$sign$digits';

    final split = digits.length - scale;
    return '$sign${digits.substring(0, split)}.${digits.substring(split)}';
  }
}
