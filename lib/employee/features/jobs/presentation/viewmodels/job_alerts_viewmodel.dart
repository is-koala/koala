import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/jobs/models/job_alert.dart';
import 'package:koala/employee/features/jobs/presentation/providers/job_alerts_provider.dart';
import 'package:koala/product/extensions/num_extensions.dart';

/// İş alarmları listesi. Liste oturum boyunca [JobAlertsProvider]'da; form da
/// aynı listeye yazıyor.
class JobAlertsViewModel extends ChangeNotifier {
  JobAlertsViewModel({required this._alerts}) {
    _alerts.addListener(notifyListeners);
  }

  final JobAlertsProvider _alerts;

  List<JobAlert> get alerts => _alerts.alerts;

  bool get isLoading => _alerts.isLoading;

  String? get errorMessage => _alerts.errorMessage;

  bool get canCreate => _alerts.canCreate;

  Future<void> load() => _alerts.load();

  Future<void> refresh() => _alerts.load(force: true);

  /// Başarıda `null`, değilse ekrana gösterilecek hata.
  Future<String?> toggle(JobAlert alert) async {
    final ok = await _alerts.update(
      alert.id,
      JobAlertDraft(
        name: alert.name,
        category: alert.category,
        cityName: alert.cityName,
        districtName: alert.districtName,
        minimumSalary: alert.minimumSalary,
        type: alert.type,
        isActive: !alert.isActive,
      ),
    );
    return ok ? null : _alerts.errorMessage ?? 'Alarm güncellenemedi.';
  }

  /// Başarıda `null`, değilse ekrana gösterilecek hata.
  Future<String?> delete(JobAlert alert) async {
    final ok = await _alerts.delete(alert.id);
    return ok ? null : _alerts.errorMessage ?? 'Alarm silinemedi.';
  }

  /// Ölçütlerin tek satırlık özeti.
  static String criteriaOf(JobAlert alert) {
    final values = <String>[
      if (alert.category != null) alert.category!.name,
      if (alert.cityName != null) alert.cityName!,
      if (alert.districtName != null) alert.districtName!,
      if (alert.minimumSalary != null)
        'En az ${alert.minimumSalary!.asExactPrice} ₺',
      if (alert.type != null) alert.type!.displayName,
    ];
    return values.join(' · ');
  }

  @override
  void dispose() {
    _alerts.removeListener(notifyListeners);
    super.dispose();
  }
}
