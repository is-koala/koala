import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:koala/business/features/transport/models/transport_plan_draft.dart';
import 'package:koala/product/features/transport/models/transport_error_codes.dart';
import 'package:koala/product/features/transport/models/transport_plan.dart';
import 'package:koala/product/features/transport/services/transport_service.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// Yol parası ve not alanları; ekranın kontrolcülerinden okunur.
typedef TransportPlanForm = ({
  String allowanceAmount,
  String allowanceNote,
  String notes,
});

/// Ulaşım planı düzenleyicisi (#197).
///
/// [jobId] doluysa plan sunucudan okunur (`404` → boş taslak) ve *Kaydet*
/// `PUT` atar; boşsa ilan oluşturma taslağıdır, sunucuya gidilmez.
class BTransportPlanViewModel extends ChangeNotifier {
  BTransportPlanViewModel({
    this.jobId,
    TransportPlanDraft? initial,
    this._original,
    TransportService? service,
  }) : _service = service ?? TransportService(),
       // Kopya ki geri çıkınca çağıranın taslağı değişmesin.
       _draft = (initial ?? TransportPlanDraft()).copy() {
    if (jobId != null && initial == null) unawaited(loadPlan());
  }

  final TransportService _service;

  final String? jobId;

  TransportPlanDraft _draft;
  TransportPlanDraft get draft => _draft;

  TransportPlan? _original;

  /// Sunucudan okunan plan taslağın yerine geçtikçe artar; ekran metin
  /// alanlarını buna bakarak yeniden doldurur.
  int get draftRevision => _draftRevision;
  int _draftRevision = 0;

  bool get isLoading => _isLoading;
  bool _isLoading = false;

  String? get loadError => _loadError;
  String? _loadError;

  bool get isSaving => _isSaving;
  bool _isSaving = false;

  bool _disposed = false;

  /// Sunucunun mesajı doğru ama ekranda yön alanı yok; ne yapılacağını
  /// söylemiyor.
  static const String directionLockedText =
      'Kayıtlı bir servisin yönü değiştirilemez; diğer yön için yeni servis '
      'ekleyin.';

  static String allowanceText(double? amount) {
    if (amount == null) return '';
    if (amount == amount.roundToDouble()) return amount.toStringAsFixed(0);
    return '$amount';
  }

  static String messageFor(ApiException error) {
    if (error.errorCode == TransportErrorCodes.directionLocked) {
      return directionLockedText;
    }
    final field = error.fieldErrors.firstOrNull;
    if (field != null && field.message.isNotEmpty) return field.message;
    return error.message;
  }

  /// `404` "henüz plan yok", boş taslak açılır. Başka hata şerit çizer.
  Future<void> loadPlan() async {
    final jobId = this.jobId;
    if (jobId == null) return;

    _set(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final plan = await _service.fetchPlan(jobId);
      _set(() {
        _original = plan;
        _draft = TransportPlanDraft.fromPlan(plan);
        _draftRevision++;
      });
    } on ApiException catch (error) {
      final noPlan =
          error.type == ApiErrorType.notFound &&
          (error.errorCode == null ||
              error.errorCode == TransportErrorCodes.planNotFound);
      if (!noPlan) _set(() => _loadError = error.message);
    } finally {
      _set(() => _isLoading = false);
    }
  }

  void setMethod(ShuttleDirection direction, TransportMethod method) =>
      _set(() => _draft.setMethod(direction, method));

  /// `null` dizinde yeni servis eklenir.
  void putShuttle(int? index, ShuttleDraft shuttle) {
    _set(() {
      if (index == null) {
        _draft.shuttles.add(shuttle);
      } else {
        _draft.shuttles[index] = shuttle;
      }
    });
  }

  void removeShuttle(int index) => _set(() => _draft.shuttles.removeAt(index));

  /// Alanları taslağa yazar ve doğrular; eksik varsa gösterilecek cümle.
  String? apply(TransportPlanForm form) {
    final amountText = form.allowanceAmount.trim().replaceAll(',', '.');
    _draft
      ..allowanceAmount = amountText.isEmpty
          ? null
          : double.tryParse(amountText)
      ..allowanceNote = form.allowanceNote
      ..notes = form.notes;
    return _draft.validate();
  }

  /// Kaydetmenin düşüreceği koltuk sayısı; ekran önce onay ister.
  int get droppedSeats => _draft.droppedSeats(_original);

  /// Planı yazar; meşgulse `null`. Plan bayatsa (kimlik yok ya da kapasite
  /// koltukların altında) yeniden okunur, yoksa her deneme aynı hataya çarpar.
  Future<Result<TransportPlan>?> save() async {
    final jobId = this.jobId;
    if (jobId == null || _isSaving) return null;

    _set(() => _isSaving = true);
    final result = await Result.guard(
      () => _service.savePlan(jobId, _draft.toWrite()),
    );
    _set(() => _isSaving = false);
    final error = result.errorOrNull;
    if (error != null) {
      final stale =
          TransportErrorCodes.staleReferences.contains(error.errorCode) ||
          error.errorCode == TransportErrorCodes.capacityBelowSeats;
      if (stale && !_disposed) unawaited(loadPlan());
    }
    return result;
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
