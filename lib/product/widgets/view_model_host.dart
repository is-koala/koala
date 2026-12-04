import 'package:material_ui/material_ui.dart';

/// Bir ekranın ViewModel'ini kurar, ekranla birlikte yaşatır ve ekran
/// kapanınca `dispose` eder. ViewModel ekrana kurucu parametresi olarak
/// geçer; ekran onu `context`'ten aramaz.
///
/// ViewModel rota kurucusunda doğrudan kurulamaz: go_router `pageBuilder`'ı
/// her yönlendirme değişiminde yeniden çağırır, ekranın durumu (yazılan ön
/// yazı, süren gönderim) sıfırlanır ve eski nesne hiç `dispose` edilmez.
class ViewModelHost<T extends ChangeNotifier> extends StatefulWidget {
  const ViewModelHost({super.key, required this.create, required this.builder});

  /// Yalnız bir kez, ilk kurulumda çağrılır. Bağımlılıklar burada
  /// `context.read` ile alınır.
  final T Function(BuildContext context) create;

  final Widget Function(BuildContext context, T viewModel) builder;

  @override
  State<ViewModelHost<T>> createState() => _ViewModelHostState<T>();
}

class _ViewModelHostState<T extends ChangeNotifier>
    extends State<ViewModelHost<T>> {
  late final T _viewModel = widget.create(context);

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _viewModel);
}
