import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/jobs/models/job_alert.dart';
import 'package:koala/employee/features/jobs/repositories/job_alerts_repository.dart';
import 'package:koala/product/extensions/num_extensions.dart';

/// İş alarmları listesi. Liste oturum boyunca [JobAlertsRepository]'de; form da
/// aynı listeye yazıyor.
class JobAlertsViewModel extends ChangeNotifier {
  JobAlertsViewModel({required this._alerts}) {
    _alerts.addListener(notifyListeners);
  }

  final JobAlertsRepository _alerts;

  List<JobAlert> get alerts => _alerts.alerts;

  bool _disposed = false;

  bool get isLoading => _isLoading;
  bool _isLoading = false;

  /// Son yüklemenin hatası.
  String? get errorMessage => _errorMessage;
  String? _errorMessage;

  bool get canCreate => _alerts.canCreate;

  Future<void> load() => _load();

  Future<void> refresh() => _load(force: true);

  Future<void> _load({bool force = false}) async {
    if (_isLoading) return;
    _set(() {
      _isLoading = true;
      _errorMessage = null;
    });
    final result = await _alerts.load(force: force);
    _set(() {
      _isLoading = false;
      _errorMessage = result.errorOrNull?.message;
    });
  }

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  /// Başarıda `null`, değilse ekrana gösterilecek hata.
  Future<String?> toggle(JobAlert alert) async {
    final result = await _alerts.update(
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
    return result.errorOrNull?.message;
  }

  /// Başarıda `null`, değilse ekrana gösterilecek hata.
  Future<String?> delete(JobAlert alert) async {
    final result = await _alerts.delete(alert.id);
    return result.errorOrNull?.message;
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
    _disposed = true;
    _alerts.removeListener(notifyListeners);
    super.dispose();
  }
}
