import 'package:koala/product/network/api_exception.dart';

/// Bir işin sonucu: [Ok] ya da [Failure]. Repository'ler hatayı fırlatmak
/// yerine değer olarak döndürür; ViewModel `switch` ile iki durumu da ele
/// almak zorunda kalır, yakalanmamış istisna ekrana sızmaz.
///
/// Flutter'ın mimari rehberindeki `Result` deseni. Hata tarafının adı `Error`
/// değil [Failure]: `dart:core`'un `Error` sınıfını gölgeleyip `on Error`
/// yakalamalarını sessizce değiştirirdi. Hata tipi [ApiException], çünkü
/// servisler yalnız onu fırlatıyor ve ekranlar `errorCode`'a bakıyor.
sealed class Result<T> {
  const Result();

  const factory Result.ok(T value) = Ok<T>;

  const factory Result.failure(ApiException error) = Failure<T>;

  /// [action]'ı çalıştırır; [ApiException]'ı [Failure]'a çevirir. Başka bir
  /// istisna programlama hatasıdır, yutulmaz.
  static Future<Result<T>> guard<T>(Future<T> Function() action) async {
    try {
      return Result.ok(await action());
    } on ApiException catch (error) {
      return Result.failure(error);
    }
  }

  /// Başarıdaysa değer, değilse `null`.
  T? get valueOrNull => switch (this) {
    Ok<T>(:final value) => value,
    Failure<T>() => null,
  };

  /// Hatadaysa hata, değilse `null`.
  ApiException? get errorOrNull => switch (this) {
    Ok<T>() => null,
    Failure<T>(:final error) => error,
  };
}

final class Ok<T> extends Result<T> {
  const Ok(this.value);

  final T value;

  @override
  String toString() => 'Ok($value)';
}

final class Failure<T> extends Result<T> {
  const Failure(this.error);

  final ApiException error;

  @override
  String toString() => 'Failure($error)';
}
