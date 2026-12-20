import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:koala/product/models/gallery_image.dart';
import 'package:koala/product/viewmodels/job_gallery_viewmodel.dart';
import 'package:koala/product/services/job_gallery_service.dart';

import '../../support/fake_api.dart';

Map<String, dynamic> galleryBody(List<String> ids, {String? coverId}) => {
  'success': true,
  'data': [
    for (final (index, id) in ids.indexed)
      {
        'id': id,
        'url': 'https://cdn.local/$id.png',
        'sortOrder': index,
        'cover': id == coverId,
      },
  ],
};

void main() {
  test('yükleme boş galeriyi hata durumundan ayırıyor', () async {
    final api = FakeApi(
      handler: (_) =>
          FakeApiResponse(statusCode: 200, body: galleryBody(const [])),
    );
    final provider = JobGalleryViewModel(
      service: JobGalleryService.withClient(api.client),
    );

    await provider.load('job_1');

    expect(provider.isLoadedFor('job_1'), isTrue);
    expect(provider.isEmpty, isTrue);
    expect(provider.errorMessage, isNull);
  });

  test('yazma yanıtı yerel tahmin yerine tek doğru kaynak oluyor', () async {
    var writes = 0;
    final api = FakeApi(
      handler: (request) {
        if (request.method == 'GET') {
          return FakeApiResponse(
            statusCode: 200,
            body: galleryBody(['img_1', 'img_2'], coverId: 'img_1'),
          );
        }
        writes++;
        return FakeApiResponse(
          statusCode: 200,
          body: galleryBody(['img_2', 'img_1'], coverId: 'img_2'),
        );
      },
    );
    final provider = JobGalleryViewModel(
      service: JobGalleryService.withClient(api.client),
    );
    await provider.load('job_1');

    final saved = await provider.replaceGallery(
      provider.images.reversed.toList(),
    );

    expect(saved, isTrue);
    expect(writes, 1);
    expect(provider.images.map((image) => image.id), ['img_2', 'img_1']);
    expect(provider.images.singleWhere((image) => image.isCover).id, 'img_2');
  });

  test('yükleme tamamlanmadan yazma isteği çıkmıyor', () async {
    final response = Completer<FakeApiResponse>();
    final api = FakeApi(handler: (_) => response.future);
    final provider = JobGalleryViewModel(
      service: JobGalleryService.withClient(api.client),
    );

    final loading = provider.load('job_1');
    // Yükleme isteği sahte katmana ulaşana dek bekle: duvar saatinden pay
    // biçmek yerine olayın kendisini bekliyoruz (is-koala/koala#88).
    await api.requestsReach(1);
    expect(await provider.replaceGallery(const []), isFalse);
    expect(api.requests, hasLength(1));

    response.complete(
      FakeApiResponse(statusCode: 200, body: galleryBody(const [])),
    );
    await loading;
  });

  test('409 mesajını taşır ve eldeki galeriyi korur', () async {
    final api = FakeApi(
      handler: (request) => request.method == 'GET'
          ? FakeApiResponse(
              statusCode: 200,
              body: galleryBody(['img_1'], coverId: 'img_1'),
            )
          : const FakeApiResponse(
              statusCode: 409,
              body: {'success': false, 'message': 'Galeri sınırına ulaşıldı.'},
            ),
    );
    final provider = JobGalleryViewModel(
      service: JobGalleryService.withClient(api.client),
    );
    await provider.load('job_1');
    final file = File('${Directory.systemTemp.path}/koala_job_limit.png')
      ..writeAsBytesSync(const [1]);
    addTearDown(() => file.deleteSync());

    expect(await provider.addImage(file.path), isFalse);
    expect(provider.errorMessage, 'Galeri sınırına ulaşıldı.');
    expect(provider.images.single.id, 'img_1');
  });

  test('başarısız ilk yüklemeden sonra mutasyon kapalı kalır', () async {
    final api = FakeApi(
      handler: (_) => const FakeApiResponse(
        statusCode: 404,
        body: {'success': false, 'message': 'İlan bulunamadı.'},
      ),
    );
    final provider = JobGalleryViewModel(
      service: JobGalleryService.withClient(api.client),
    );
    await provider.load('job_1');

    expect(
      await provider.replaceGallery(const [GalleryImage(id: 'img_1', url: '')]),
      isFalse,
    );
    expect(api.requests, hasLength(1));
  });

  test('on bir görsel varken on birinci yükleme ağa çıkmaz', () async {
    final api = FakeApi(
      handler: (_) => FakeApiResponse(
        statusCode: 200,
        body: galleryBody([
          for (var index = 0; index < 10; index++) 'img_$index',
        ]),
      ),
    );
    final provider = JobGalleryViewModel(
      service: JobGalleryService.withClient(api.client),
    );
    await provider.load('job_1');

    expect(await provider.addImage('/tmp/new.png'), isFalse);
    expect(api.requests, hasLength(1));
  });

  test('şirket görseli de tam PUT listesine eklenebiliyor', () async {
    final api = FakeApi(
      handler: (request) => request.method == 'GET'
          ? FakeApiResponse(statusCode: 200, body: galleryBody(['img_1']))
          : FakeApiResponse(
              statusCode: 200,
              body: galleryBody(['img_1', 'company_img']),
            ),
    );
    final provider = JobGalleryViewModel(
      service: JobGalleryService.withClient(api.client),
    );
    await provider.load('job_1');

    await provider.replaceGallery([
      ...provider.images,
      const GalleryImage(id: 'company_img', url: 'company.png'),
    ]);

    final entries = (api.requests.last.data as Map)['images'] as List;
    expect(entries.map((entry) => (entry as Map)['imageId']), [
      'img_1',
      'company_img',
    ]);
  });

  test(
    'yazma sürerken başka ilana geçince yeni galeri meşgul kalmıyor',
    () async {
      final writeResponse = Completer<FakeApiResponse>();
      final api = FakeApi(
        handler: (request) {
          if (request.method != 'GET') return writeResponse.future;
          final jobId = request.uri.pathSegments[1];
          return FakeApiResponse(
            statusCode: 200,
            body: galleryBody(['${jobId}_img'], coverId: '${jobId}_img'),
          );
        },
      );
      final provider = JobGalleryViewModel(
        service: JobGalleryService.withClient(api.client),
      );
      await provider.load('job_1');

      final write = provider.replaceGallery(provider.images);
      // Yazma isteği gerçekten yola çıkmış olmalı; ikinci yükleme uçuştaki
      // isteğin üstüne binmezse test kendi senaryosunu kurmuyor demektir.
      await api.requestsReach(2);
      expect(api.requests, hasLength(2));
      expect(provider.isBusy, isTrue);

      await provider.load('job_2');

      expect(provider.isLoadedFor('job_2'), isTrue);
      expect(provider.isBusy, isFalse);
      expect(provider.canAddImage, isTrue);

      writeResponse.complete(
        FakeApiResponse(
          statusCode: 200,
          body: galleryBody(['job_1_img'], coverId: 'job_1_img'),
        ),
      );
      expect(await write, isFalse);
      expect(provider.isLoadedFor('job_2'), isTrue);
      expect(provider.isBusy, isFalse);
    },
  );

  test(
    'yazma sürerken aynı ilanı yenilemek meşgul durumunu sıfırlıyor',
    () async {
      final writeResponse = Completer<FakeApiResponse>();
      final api = FakeApi(
        handler: (request) => request.method == 'GET'
            ? FakeApiResponse(
                statusCode: 200,
                body: galleryBody(['img_1'], coverId: 'img_1'),
              )
            : writeResponse.future,
      );
      final provider = JobGalleryViewModel(
        service: JobGalleryService.withClient(api.client),
      );
      await provider.load('job_1');

      final write = provider.replaceGallery(provider.images);
      // Zorla yenileme de uçuştaki yazmanın üstüne binmeli; istek adaptöre
      // ulaşmadan devam etmek senaryoyu boşa çıkarır.
      await api.requestsReach(2);
      expect(api.requests, hasLength(2));
      expect(provider.isBusy, isTrue);

      await provider.load('job_1', force: true);

      expect(provider.isLoadedFor('job_1'), isTrue);
      expect(provider.isBusy, isFalse);
      expect(provider.canAddImage, isTrue);

      writeResponse.complete(
        FakeApiResponse(
          statusCode: 200,
          body: galleryBody(['img_1'], coverId: 'img_1'),
        ),
      );
      expect(await write, isFalse);
      expect(provider.isBusy, isFalse);
    },
  );
}
