import 'package:material_ui/material_ui.dart';
import 'package:koala/product/utils/result.dart';

typedef CommandAction0<T> = Future<Result<T>> Function();
typedef CommandAction1<T, A> = Future<Result<T>> Function(A argument);

/// ViewModel'in bir eylemini sarar ve o eylemin kendi durumunu taşır:
/// [running], [error], [completed], [result]. Her eylemin ayrı bayrağı olur;
/// tek `isLoading` / `errorMessage` çifti iki eylemi birbirine karıştırıyor ve
/// her değişimde bütün ekranı yeniden kuruyordu.
///
/// Flutter'ın mimari rehberindeki Command deseni. Ekran yalnız ilgilendiği
/// komutu dinler (`ListenableBuilder(listenable: viewModel.submit)`).
/// Tek seferlik tepkiler (toast, diyalog) `addListener` ile alınır ve
/// [clearResult] ile tüketilir; yoksa her bildirimde tekrar çalışırlar.
sealed class Command<T> extends ChangeNotifier {
  bool _running = false;
  Result<T>? _result;
  bool _disposed = false;

  /// Eylem sürüyor. Sürerken gelen ikinci çağrı yok sayılır (çift dokunma).
  bool get running => _running;

  /// Son çalıştırma hatayla bitti.
  bool get error => _result is Failure<T>;

  /// Son çalıştırma başarıyla bitti.
  bool get completed => _result is Ok<T>;

  /// Son çalıştırmanın sonucu; sürerken ve hiç çalışmadıysa `null`.
  Result<T>? get result => _result;

  /// Sonucu tüketir: hata ekranda gösterildikten ya da başarı diyaloğu
  /// açıldıktan sonra çağrılır.
  void clearResult() {
    if (_result == null) return;
    _result = null;
    _notify();
  }

  Future<void> _execute(CommandAction0<T> action) async {
    if (_running) return;
    _running = true;
    _result = null;
    _notify();
    try {
      _result = await action();
    } finally {
      _running = false;
      _notify();
    }
  }

  /// Ekran kapanırken süren eylem bittiğinde bildirim atmaz; kapanmış
  /// ViewModel'e `notifyListeners` çağrısı hata fırlatır.
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Argümansız eylem.
final class Command0<T> extends Command<T> {
  Command0(this._action);

  final CommandAction0<T> _action;

  Future<void> execute() => _execute(_action);
}

/// Tek argümanlı eylem.
final class Command1<T, A> extends Command<T> {
  Command1(this._action);

  final CommandAction1<T, A> _action;

  Future<void> execute(A argument) => _execute(() => _action(argument));
}
