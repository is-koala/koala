import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/employee/features/jobs/models/job_alert.dart';
import 'package:koala/employee/features/jobs/repositories/job_alerts_repository.dart';
import 'package:koala/employee/features/jobs/services/job_alert_service.dart';

import '../../../../support/fake_api.dart';

Map<String, dynamic> alertJson(int index, {bool active = true}) => {
  'id': 'alert-$index',
  'alertName': 'Alarm $index',
  'cityName': 'Ankara',
  'active': active,
};

JobAlertsRepository providerWith(FakeApi api) =>
    JobAlertsRepository(service: JobAlertService.withClient(api.client));

/// `errorCode` hiç boş gelmiyor: alan hatalarının hepsi `VALIDATION_FAILED`,
/// onları `details` ayırıyor. `errorCategory` gerçeğe sadık kalsın diye var,
/// hiçbir iddia ona dayanmıyor.
FakeApiResponse errorResponse({
  required int statusCode,
  required String message,
  String? errorCode,
  List<Map<String, dynamic>>? details,
}) => FakeApiResponse(
  statusCode: statusCode,
  body: {
    'success': false,
    'message': message,
    'errorCode': errorCode,
    'errorCategory': statusCode == 404
        ? 'RESOURCE_NOT_FOUND'
        : 'VALIDATION_FAILED',
    'details': ?details,
  },
);

/// Yerel ön koşulları geçen, sunucuya gerçekten çıkan bir taslak.
const validDraft = JobAlertDraft(name: 'Ankara garson', cityName: 'Ankara');

void main() {
  test('alarmlar yüklenir ve yeni alarm listenin başına eklenir', () async {
    final api = FakeApi(
      handler: (request) => request.method == 'GET'
          ? FakeApiResponse(
              statusCode: 200,
              body: {
                'success': true,
                'data': [alertJson(1)],
              },
            )
          : FakeApiResponse(
              statusCode: 201,
              body: {'success': true, 'data': alertJson(2)},
            ),
    );
    final provider = providerWith(api);

    await provider.load();
    final saved = await provider.create(
      const JobAlertDraft(name: 'Alarm 2', cityName: 'Ankara'),
    );

    expect(saved, isA<Ok<JobAlert>>());
    expect(provider.alerts.map((alert) => alert.id), ['alert-2', 'alert-1']);
    expect(provider.hasLoaded, isTrue);
  });

  test('on alarma ulaşıldığında yeni istek gönderilmez', () async {
    final api = FakeApi(
      handler: (_) => FakeApiResponse(
        statusCode: 200,
        body: {'success': true, 'data': List.generate(10, alertJson)},
      ),
    );
    final provider = providerWith(api);
    await provider.load();

    final saved = await provider.create(
      const JobAlertDraft(name: 'On birinci', cityName: 'Ankara'),
    );

    expect(saved, isA<Failure<JobAlert>>());
    expect(api.requests, hasLength(1));
    expect(
      saved.errorOrNull?.message,
      'En fazla 10 iş alarmı oluşturabilirsiniz.',
    );
  });

  // Kaynağa göre bu uçlar çakışma üretmiyor; yine de biri gelirse uydurulmuş
  // bir kota cümlesi değil sunucunun kendi metni gösterilmeli.
  test('çakışma gelirse sunucunun kendi metni gösterilir', () async {
    final api = FakeApi(
      handler: (request) => request.method == 'GET'
          ? const FakeApiResponse(
              statusCode: 200,
              body: {'success': true, 'data': []},
            )
          : const FakeApiResponse(
              statusCode: 409,
              body: {
                'success': false,
                'message': 'Bu alarm başka bir işlemde kilitli.',
                'errorCode': 'JOB_ALERT_LOCKED',
                'errorCategory': 'BUSINESS_RULE_VIOLATION',
              },
            ),
    );
    final provider = providerWith(api);
    await provider.load();

    final saved = await provider.create(
      const JobAlertDraft(name: 'Alarm', cityName: 'Ankara'),
    );

    expect(saved.errorOrNull?.message, 'Bu alarm başka bir işlemde kilitli.');
  });

  test('yalnızca ilçe seçiliyse istek gönderilmez', () async {
    final api = FakeApi(
      handler: (_) => throw StateError('İstek gönderilmemeliydi'),
    );
    final provider = providerWith(api);

    final saved = await provider.create(
      const JobAlertDraft(name: 'Yakınımdaki işler', districtName: 'Çankaya'),
    );

    expect(saved, isA<Failure<JobAlert>>());
    expect(api.requests, isEmpty);
    expect(
      saved.errorOrNull?.message,
      'İlçe tek başına yeterli değil; kategori, il, tür ya da asgari '
      'ücretten birini de seçin.',
    );
  });

  test('aktiflik güncellenir ve silinen alarm listeden kalkar', () async {
    final api = FakeApi(
      handler: (request) {
        if (request.method == 'GET') {
          return FakeApiResponse(
            statusCode: 200,
            body: {
              'success': true,
              'data': [alertJson(1)],
            },
          );
        }
        if (request.method == 'PUT') {
          return FakeApiResponse(
            statusCode: 200,
            body: {'success': true, 'data': alertJson(1, active: false)},
          );
        }
        return const FakeApiResponse(statusCode: 200, body: {'success': true});
      },
    );
    final provider = providerWith(api);
    await provider.load();

    final updated = await provider.update(
      'alert-1',
      const JobAlertDraft(name: 'Alarm 1', cityName: 'Ankara', isActive: false),
    );
    final removed = await provider.delete('alert-1');

    expect(updated, isA<Ok<JobAlert>>());
    expect(removed, isA<Ok<void>>());
    expect(provider.alerts, isEmpty);
    expect(api.requests.map((request) => request.method), [
      'GET',
      'PUT',
      'DELETE',
    ]);
  });

  test('silme reddedilirse alarm eski yerinde kalır', () async {
    final api = FakeApi(
      handler: (request) => request.method == 'GET'
          ? FakeApiResponse(
              statusCode: 200,
              body: {
                'success': true,
                'data': [alertJson(1)],
              },
            )
          : const FakeApiResponse(
              statusCode: 500,
              body: {'success': false, 'message': 'Alarm silinemedi.'},
            ),
    );
    final provider = providerWith(api);
    await provider.load();

    final removed = await provider.delete('alert-1');

    expect(removed, isA<Failure<void>>());
    expect(provider.alerts.single.id, 'alert-1');
    expect(removed.errorOrNull?.message, 'Alarm silinemedi.');
  });

  test('çıkış temizliği önceki kullanıcının alarmlarını düşürür', () async {
    final api = FakeApi(
      handler: (_) => FakeApiResponse(
        statusCode: 200,
        body: {
          'success': true,
          'data': [alertJson(1)],
        },
      ),
    );
    final provider = providerWith(api);
    await provider.load();

    provider.clear();

    expect(provider.alerts, isEmpty);
    expect(provider.hasLoaded, isFalse);
  });

  test('çıkıştan sonra tamamlanan eski istek listeyi geri doldurmaz', () async {
    final response = Completer<FakeApiResponse>();
    final api = FakeApi(handler: (_) => response.future);
    final provider = providerWith(api);

    final load = provider.load();
    await Future<void>.delayed(Duration.zero);
    provider.clear();
    response.complete(
      FakeApiResponse(
        statusCode: 200,
        body: {
          'success': true,
          'data': [alertJson(1)],
        },
      ),
    );
    await load;

    expect(provider.alerts, isEmpty);
    expect(provider.hasLoaded, isFalse);
  });

  // `_messageFor`'un yönlendirmesini sabitliyor: karar `errorCode`'dan,
  // metinden değil.
  group('sunucu hatası doğru mesaja yönleniyor', () {
    test('kota aşımı ölçüt mesajını değil kendi mesajını gösterir', () async {
      // Sunucu kotayı `ValidationException` ile döndürüyor
      // (`JobAlertManager:57`): HTTP **400**, 409 değil. Yani durum kodu ve
      // `ApiErrorType` bunu ölçüt hatasından ayıramıyor; ayıran `errorCode`.
      final api = FakeApi(
        handler: (request) => errorResponse(
          statusCode: 400,
          message: 'Daha fazla iş alarmı oluşturamazsınız.',
          errorCode: 'JOB_ALERT_TOO_MANY',
        ),
      );
      final provider = providerWith(api);

      // Yerel kota koruması listeyi sayıyor; liste boşken istek gerçekten
      // çıkıyor ve kotayı sunucu söylüyor (başka cihazda alarm açılmış olabilir).
      expect(provider.canCreate, isTrue);
      final failed = await provider.create(validDraft);
      expect(failed, isA<Failure<Object?>>());

      expect(
        failed.errorOrNull?.message,
        'En fazla ${JobAlertsRepository.maximumAlertCount} iş alarmı oluşturabilirsiniz.',
      );
    });

    test('ölçüt eksikliği sunucunun kendi alan metnini gösterir', () async {
      // Alan doğrulamalarının hepsi `VALIDATION_FAILED` koduna düşüyor
      // (`ErrorResult:20` boş kodu kategori adıyla dolduruyor), o yüzden kod
      // bunları ayıramaz; ayıran `details`.
      final api = FakeApi(
        handler: (request) => errorResponse(
          statusCode: 400,
          message: 'Gönderdiğiniz bilgilerde hata var.',
          errorCode: 'VALIDATION_FAILED',
          details: [
            // Alan adını Hibernate Validator türetiyor: `has` öneki düşüyor,
            // `hasAtLeastOneCriterion()` → `atLeastOneCriterion`.
            {
              'field': 'atLeastOneCriterion',
              'message': 'En az bir kriter belirtilmelidir.',
            },
          ],
        ),
      );
      final provider = providerWith(api);

      final failed = await provider.create(validDraft);
      expect(failed, isA<Failure<Object?>>());

      expect(failed.errorOrNull?.message, 'En az bir kriter belirtilmelidir.');
    });

    test('boş ad hatası ölçüt mesajına düşmez', () async {
      // `SaveJobAlertDto:23` `@NotBlank`. Ölçüt hatasıyla aynı durum kodunu ve
      // aynı `errorCode`'u taşıyor; yalnız `details` farklı.
      final api = FakeApi(
        handler: (request) => errorResponse(
          statusCode: 400,
          message: 'Gönderdiğiniz bilgilerde hata var.',
          errorCode: 'VALIDATION_FAILED',
          details: [
            {'field': 'alertName', 'message': 'Alarm adı gereklidir.'},
          ],
        ),
      );
      final provider = providerWith(api);

      final failed = await provider.create(validDraft);
      expect(failed, isA<Failure<Object?>>());

      expect(failed.errorOrNull?.message, 'Alarm adı gereklidir.');
    });

    test(
      'ölçütle ilgisi olmayan alan hatası da kendi metnini gösterir',
      () async {
        // Ölçüt metnini yedek yapan eski hâl `cityName` gibi bambaşka bir alan
        // hatasında da "en az bir geçerli ölçüt seçin" yazıyordu.
        final api = FakeApi(
          handler: (request) => errorResponse(
            statusCode: 400,
            message: 'Gönderdiğiniz bilgilerde hata var.',
            errorCode: 'VALIDATION_FAILED',
            details: [
              {
                'field': 'cityName',
                'message': 'Şehir adı en fazla 255 karakter olabilir.',
              },
            ],
          ),
        );
        final provider = providerWith(api);

        final failed = await provider.create(validDraft);
        expect(failed, isA<Failure<Object?>>());

        expect(
          failed.errorOrNull?.message,
          'Şehir adı en fazla 255 karakter olabilir.',
        );
      },
    );

    test('silinmiş alarm, sunucunun kendi 404 metnine düşmüyor', () async {
      // `JobAlertManager:160`. Bu dal eski `ApiErrorType.notFound` dalının
      // yerini aldı; sabiti yanlış yazmak testlerden kaçmamalı.
      final api = FakeApi(
        handler: (request) => request.method == 'GET'
            ? FakeApiResponse(
                statusCode: 200,
                body: {
                  'success': true,
                  'data': [alertJson(1)],
                },
              )
            : errorResponse(
                statusCode: 404,
                message: 'İş alarmı bulunamadı.',
                errorCode: 'JOB_ALERT_NOT_FOUND',
              ),
      );
      final provider = providerWith(api);
      await provider.load();

      final failed = await provider.delete('alert-1');
      expect(failed, isA<Failure<Object?>>());

      // Sunucunun kendi metni yalnız "İş alarmı bulunamadı." — ne yapılacağını
      // söylemiyor. Yedeğe düşülseydi bu görünürdü.
      expect(
        failed.errorOrNull?.message,
        'İş alarmı bulunamadı. Listeyi yenileyip tekrar deneyin.',
      );
      expect(provider.alerts.single.id, 'alert-1');
    });

    test('kategori bulunamadı, alarm bulunamadı sanılmıyor', () async {
      // `JobAlertManager:177` kategoriyi `JobCategoryManager:59` ile çözüyor:
      // aynı 404, ama kullanıcıya "listeyi yenile" demek yanlış yönlendirme.
      final api = FakeApi(
        handler: (request) => errorResponse(
          statusCode: 404,
          message: 'Kategori bulunamadı.',
          errorCode: 'JOB_ALERT_CATEGORY_NOT_FOUND',
        ),
      );
      final provider = providerWith(api);

      final failed = await provider.create(validDraft);
      expect(failed, isA<Failure<Object?>>());

      expect(
        failed.errorOrNull?.message,
        'Seçtiğiniz kategori artık yok. Ölçütleri güncelleyip tekrar deneyin.',
      );
    });
  });
}
