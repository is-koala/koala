import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/home/models/job.dart';
import 'package:koala/employee/features/jobs/repositories/saved_jobs_repository.dart';
import 'package:koala/product/utils/result.dart';

/// Kaydedilen işler. Liste oturum boyunca [SavedJobsRepository]'de; ilan
/// kartlarındaki kaydet düğmesi de aynı listeye yazıyor.
class SavedJobsViewModel extends ChangeNotifier {
  SavedJobsViewModel({required this._savedJobs}) {
    _savedJobs.addListener(notifyListeners);
  }

  final SavedJobsRepository _savedJobs;

  bool _disposed = false;

  List<Job> get savedJobs => _savedJobs.savedJobs;

  bool get isLoading => _isLoading;
  bool _isLoading = false;

  /// Son yüklemenin hatası.
  String? get errorMessage => _errorMessage;
  String? _errorMessage;

  Future<void> load() => _load();

  Future<void> refresh() => _load(force: true);

  Future<void> _load({bool force = false}) async {
    if (_isLoading) return;
    _set(() {
      _isLoading = true;
      _errorMessage = null;
    });
    final result = await _savedJobs.load(force: force);
    _set(() {
      _isLoading = false;
      _errorMessage = result.errorOrNull?.message;
    });
  }

  Future<Result<void>> remove(Job job) => _savedJobs.removeJob(job.id);

  /// Kaldırmayı geri alır.
  Future<Result<void>> restore(Job job) => _savedJobs.toggleSave(job);

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _savedJobs.removeListener(notifyListeners);
    super.dispose();
  }
}
