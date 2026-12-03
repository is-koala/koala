import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/home/models/job.dart';
import 'package:koala/employee/features/jobs/presentation/providers/saved_jobs_provider.dart';

/// Kaydedilen işler. Liste oturum boyunca [SavedJobsProvider]'da; ilan
/// kartlarındaki kaydet düğmesi de aynı listeye yazıyor.
class SavedJobsViewModel extends ChangeNotifier {
  SavedJobsViewModel({required this._savedJobs}) {
    _savedJobs.addListener(notifyListeners);
  }

  final SavedJobsProvider _savedJobs;

  List<Job> get savedJobs => _savedJobs.savedJobs;

  bool get isLoading => _savedJobs.isLoading;

  String? get errorMessage => _savedJobs.errorMessage;

  Future<void> load() => _savedJobs.load();

  Future<void> refresh() => _savedJobs.load(force: true);

  Future<bool> remove(Job job) => _savedJobs.removeJob(job.id);

  /// Kaldırmayı geri alır.
  Future<bool> restore(Job job) => _savedJobs.toggleSave(job);

  @override
  void dispose() {
    _savedJobs.removeListener(notifyListeners);
    super.dispose();
  }
}
