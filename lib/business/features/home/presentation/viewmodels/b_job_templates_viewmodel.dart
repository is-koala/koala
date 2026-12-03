import 'package:flutter/foundation.dart';
import 'package:koala/business/features/home/models/job_template.dart';
import 'package:koala/business/features/home/presentation/providers/b_job_templates_provider.dart';

/// İlan şablonları. Liste oturum boyunca [BJobTemplatesProvider]'da; ilan
/// formu da aynı listeyi okuyor.
class BJobTemplatesViewModel extends ChangeNotifier {
  BJobTemplatesViewModel({required this._templates}) {
    _templates.addListener(notifyListeners);
  }

  final BJobTemplatesProvider _templates;

  List<JobTemplate> get templates => _templates.templates;

  bool get isLoading => _templates.isLoading;

  String? get errorMessage => _templates.errorMessage;

  Future<void> load({bool force = false}) => _templates.load(force: force);

  /// Kaldırma iyimser. Başarıda `null`, değilse gösterilecek hata.
  Future<String?> delete(JobTemplate template) async {
    final removed = await _templates.delete(template.id);
    return removed ? null : _templates.errorMessage ?? 'Şablon silinemedi.';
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
    _templates.removeListener(notifyListeners);
    super.dispose();
  }
}
