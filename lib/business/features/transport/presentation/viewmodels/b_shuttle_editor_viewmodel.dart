import 'package:flutter/foundation.dart';
import 'package:koala/business/features/transport/models/transport_plan_draft.dart';

/// Servis formundaki metinler; ekranın kontrolcülerinden okunur.
typedef ShuttleEditorForm = ({
  String name,
  String plate,
  String capacity,
  String driverName,
  String driverPhone,
});

/// Tek servisin düzenleyicisi (#197). Taslağın kopyası üzerinde çalışır; plan
/// ekranı kaydedilen kopyayı alır. Durak sırası `sortOrder` olur.
class BShuttleEditorViewModel extends ChangeNotifier {
  BShuttleEditorViewModel({required ShuttleDraft shuttle, this.jobStart})
    : shuttle = shuttle.copy();

  final ShuttleDraft shuttle;

  /// Durak saat seçicisinin varsayılanı.
  final DateTime? jobStart;

  /// `null` dizinde yeni durak eklenir.
  void putStop(int? index, StopDraft stop) {
    if (index == null) {
      shuttle.stops.add(stop);
    } else {
      shuttle.stops[index] = stop;
    }
    notifyListeners();
  }

  void removeStop(int index) {
    shuttle.stops.removeAt(index);
    notifyListeners();
  }

  /// Alanları yazar ve doğrular; eksik varsa gösterilecek cümle, yoksa `null`.
  String? save(ShuttleEditorForm form) {
    shuttle
      ..name = form.name
      ..plate = form.plate
      ..capacity = int.tryParse(form.capacity.trim())
      ..driverName = form.driverName
      ..driverPhone = form.driverPhone;
    return shuttle.validate();
  }
}
