import 'package:flutter/foundation.dart';
import 'package:koala/business/features/transport/models/transport_plan_draft.dart';
import 'package:koala/product/models/confirmed_address.dart';

/// Tek durağın düzenleyicisi (#197). Taslağın kopyası üzerinde çalışır; plan
/// ekranı kaydedilen kopyayı alır. Var olan durakta adres yeniden seçilmezse
/// gönderilmez, sunucu eskisini korur.
class BStopEditorViewModel extends ChangeNotifier {
  BStopEditorViewModel({required StopDraft stop, this.jobStart})
    : stop = stop.copy();

  static const Duration _defaultLeadBeforeJob = Duration(hours: 1);

  final StopDraft stop;

  /// Saat seçicinin varsayılanı.
  final DateTime? jobStart;

  DateTime? get initialTime =>
      stop.scheduledAt ?? jobStart?.subtract(_defaultLeadBeforeJob);

  void setTime(DateTime value) {
    stop.scheduledAt = value;
    notifyListeners();
  }

  void setAddress(ConfirmedAddress value) {
    stop.pickedAddress = value;
    notifyListeners();
  }

  /// Adı yazar ve doğrular; eksik varsa gösterilecek cümle, yoksa `null`.
  String? save(String label) {
    stop.label = label;
    final error = stop.validate();
    // Doğrulama metni küçük harfle başlıyor; burada tek başına yazılıyor.
    return error == null ? null : _capitalize(error);
  }

  static String _capitalize(String text) =>
      text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
}
