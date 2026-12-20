import 'package:material_ui/material_ui.dart';
import 'package:koala/business/features/home/models/job_template.dart';
import 'package:koala/business/features/home/repositories/b_job_templates_repository.dart';

/// İlan şablonları. Liste oturum boyunca [BJobTemplatesRepository]'da; ilan
/// formu da aynı listeyi okuyor.
class BJobTemplatesViewModel extends ChangeNotifier {
  BJobTemplatesViewModel({required this._templates}) {
    _templates.addListener(notifyListeners);
  }

  final BJobTemplatesRepository _templates;

  List<JobTemplate> get templates => _templates.templates;

  bool get isLoading => _isLoading;
  bool _isLoading = false;

  String? get errorMessage => _errorMessage;
  String? _errorMessage;
  bool _disposed = false;

  Future<void> load({bool force = false}) async {
    if (_isLoading) return;
    _set(() {
      _isLoading = true;
      _errorMessage = null;
    });
    final result = await _templates.load(force: force);
    _set(() {
      _isLoading = false;
      _errorMessage = result.errorOrNull?.message;
    });
  }

  /// Kaldırma iyimser. Başarıda `null`, değilse gösterilecek hata.
  Future<String?> delete(JobTemplate template) async {
    final result = await _templates.delete(template.id);
    return result.errorOrNull?.message;
  }

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  /// Şablonun adı ile ilan başlığı farklı olabildiği için başlık da özete
  /// giriyor.
  static String summaryOf(JobTemplate template) {
    final values = <String>[
      if (template.category != null) template.category!.displayName,
      if (template.position != null && template.position!.isNotEmpty)
        template.position!,
      if (template.title != null && template.title!.isNotEmpty) template.title!,
      template.type.displayName,
    ];
    return values.join(' · ');
  }

  @override
  void dispose() {
    _disposed = true;
    _templates.removeListener(notifyListeners);
    super.dispose();
  }
}
