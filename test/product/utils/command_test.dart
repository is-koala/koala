import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/command.dart';
import 'package:koala/product/utils/result.dart';

const _failure = ApiException(message: 'Olmadı', type: ApiErrorType.server);

void main() {
  group('Command', () {
    test('çalışırken running, bitince sonucu taşır', () async {
      final gate = Completer<Result<int>>();
      final command = Command0<int>(() => gate.future);
      final states = <bool>[];
      command.addListener(() => states.add(command.running));

      final run = command.execute();
      expect(command.running, isTrue);
      expect(command.result, isNull);

      gate.complete(const Result.ok(3));
      await run;

      expect(command.running, isFalse);
      expect(command.completed, isTrue);
      expect(command.result?.valueOrNull, 3);
      expect(states, [true, false]);
    });

    test('hata error olarak kalır, clearResult tüketir', () async {
      final command = Command0<int>(() async => const Result.failure(_failure));

      await command.execute();
      expect(command.error, isTrue);
      expect(command.result?.errorOrNull, _failure);

      command.clearResult();
      expect(command.error, isFalse);
      expect(command.result, isNull);
    });

    // Çift dokunma iki istek atmamalı.
    test('sürerken ikinci çağrı yok sayılır', () async {
      var calls = 0;
      final gate = Completer<Result<void>>();
      final command = Command1<void, String>((_) {
        calls++;
        return gate.future;
      });

      final first = command.execute('a');
      await command.execute('b');
      gate.complete(const Result.ok(null));
      await first;

      expect(calls, 1);
    });

    test('yeni çalıştırma önceki sonucu temizler', () async {
      var fail = true;
      final command = Command0<int>(
        () async => fail ? const Result.failure(_failure) : const Result.ok(1),
      );

      await command.execute();
      expect(command.error, isTrue);

      fail = false;
      final run = command.execute();
      expect(command.result, isNull);
      await run;
      expect(command.completed, isTrue);
    });

    // Ekran kapanırken süren istek bitince kapanmış nesneye bildirim gitmemeli.
    test('dispose sonrası biten eylem hata fırlatmaz', () async {
      final gate = Completer<Result<int>>();
      final command = Command0<int>(() => gate.future);

      final run = command.execute();
      command.dispose();
      gate.complete(const Result.ok(1));

      await expectLater(run, completes);
    });
  });

  group('Result.guard', () {
    test('ApiException hataya çevrilir', () async {
      final result = await Result.guard<int>(() async => throw _failure);
      expect(result, isA<Failure<int>>());
      expect(result.errorOrNull, _failure);
    });

    // Programlama hatası yutulursa ekranda "bir şey olmadı" gibi görünür.
    test('başka istisna yutulmaz', () async {
      await expectLater(
        Result.guard<int>(() async => throw StateError('hata')),
        throwsStateError,
      );
    });
  });
}
