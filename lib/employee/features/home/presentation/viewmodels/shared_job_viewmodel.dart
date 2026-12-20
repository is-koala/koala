import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/home/models/job.dart';
import 'package:koala/employee/features/home/services/job_service.dart';
import 'package:koala/product/network/api_exception.dart';

/// Paylaşılan ilan bağlantısının ilanını yükler; açılamazsa nedenini tutar.
class SharedJobViewModel extends ChangeNotifier {
  SharedJobViewModel({required this.jobId, JobService? jobService})
    : _jobService = jobService ?? JobService();

  final String jobId;
  final JobService _jobService;

  String? _errorMessage;
  bool _disposed = false;

  String? get errorMessage => _errorMessage;

  /// İlan gelirse onu döndürür; gelmezse `null` ve [errorMessage] dolar.
  Future<Job?> load() async {
    try {
      return (await _jobService.getById(jobId)).toSummary();
    } on ApiException catch (error) {
      if (_disposed) return null;
      _errorMessage = error.type == ApiErrorType.notFound
          ? 'Bu ilan artık yayında değil ya da bağlantı hatalı.'
          : error.message;
      notifyListeners();
      return null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
