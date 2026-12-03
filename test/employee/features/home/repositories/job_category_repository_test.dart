import 'package:flutter_test/flutter_test.dart';
import 'package:koala/employee/features/home/repositories/job_category_repository.dart';
import 'package:koala/employee/features/home/models/job.dart';
import 'package:koala/employee/features/home/services/job_category_service.dart';
import 'package:koala/product/utils/result.dart';

import '../../../../support/fake_api.dart';

FakeApiResponse okWith(List<Map<String, dynamic>> categories) {
  return FakeApiResponse(
    statusCode: 200,
    body: {'success': true, 'data': categories},
  );
}

const _waiter = {'id': 'cat-2', 'code': 'WAITER', 'name': 'Garsonluk'};

JobCategoryRepository buildRepository(FakeApi api) {
  return JobCategoryRepository(
    service: JobCategoryService.withClient(api.client),
  );
}

void main() {
  group('JobCategoryRepository.load', () {
    test('başlangıçta liste boş ve yükleme yapılmamış', () {
      final api = FakeApi(handler: (_) => okWith(const []));
      final categories = buildRepository(api);

      expect(categories.categories, isEmpty);
      expect(categories.hasLoaded, isFalse);
    });

    test('kategoriler dolar', () async {
      final api = FakeApi(handler: (_) => okWith(const [_waiter]));
      final categories = buildRepository(api);

      final result = await categories.load();

      expect(result.valueOrNull?.single.code, 'WAITER');
      expect(categories.categories.single.code, 'WAITER');
      expect(categories.hasLoaded, isTrue);
    });

    test('ikinci çağrı ağa çıkmaz', () async {
      final api = FakeApi(handler: (_) => okWith(const [_waiter]));
      final categories = buildRepository(api);

      await categories.load();
      await categories.load();

      expect(api.requests, hasLength(1));
    });

    test('force ile yeniden çekilir', () async {
      final api = FakeApi(handler: (_) => okWith(const [_waiter]));
      final categories = buildRepository(api);

      await categories.load();
      await categories.load(force: true);

      expect(api.requests, hasLength(2));
    });

    test('boş liste hata değil, yüklenmiş sayılır', () async {
      final api = FakeApi(handler: (_) => okWith(const []));
      final categories = buildRepository(api);

      final result = await categories.load();

      expect(result, isA<Ok<List<JobCategory>>>());
      expect(categories.hasLoaded, isTrue);
      expect(categories.categories, isEmpty);
    });

    test('hata sonrası tekrar denenebilir', () async {
      var shouldFail = true;
      final api = FakeApi(
        handler: (_) => shouldFail
            ? const FakeApiResponse(
                statusCode: 500,
                body: {'success': false, 'message': 'Sunucu hatası'},
              )
            : okWith(const [_waiter]),
      );
      final categories = buildRepository(api);

      final failed = await categories.load();
      expect(failed.errorOrNull?.message, 'Sunucu hatası');
      expect(
        categories.hasLoaded,
        isFalse,
        reason: 'hata boşlukla karışmamalı',
      );

      // Hatadan sonra force'suz çağrı da yeniden denemeli.
      shouldFail = false;
      await categories.load();

      expect(categories.categories, hasLength(1));
    });
  });

  group('JobCategoryRepository.byCode', () {
    test('kod eşleşirse kategori döner, eşleşmezse null', () async {
      final api = FakeApi(handler: (_) => okWith(const [_waiter]));
      final categories = buildRepository(api);
      await categories.load();

      expect(categories.byCode('WAITER')?.displayName, 'Garsonluk');
      expect(categories.byCode('PLUMBING'), isNull);
    });
  });
}
