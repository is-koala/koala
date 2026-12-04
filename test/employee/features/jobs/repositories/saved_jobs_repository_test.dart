import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:koala/employee/features/jobs/repositories/saved_jobs_repository.dart';
import 'package:koala/employee/features/jobs/services/saved_jobs_service.dart';
import 'package:koala/product/utils/result.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/fixtures.dart';

Map<String, dynamic> jobBody({String id = 'job_1', String title = 'Garson'}) {
  return {
    'id': id,
    'title': title,
    'category': {'id': 'c', 'code': 'WAITER', 'name': 'Garsonluk'},
    'type': 'ONE_TIME',
    'salary': 800,
    'status': 'OPEN',
  };
}

FakeApiResponse okList(List<Map<String, dynamic>> jobs) {
  return FakeApiResponse(
    statusCode: 200,
    body: {'success': true, 'data': jobs},
  );
}

const _ok = FakeApiResponse(statusCode: 200, body: {'success': true});

const _fail = FakeApiResponse(
  statusCode: 500,
  body: {'success': false, 'message': 'Sunucu hatası'},
);

SavedJobsRepository buildRepository(FakeApi api) {
  return SavedJobsRepository(service: SavedJobsService.withClient(api.client));
}

void main() {
  group('başlangıç', () {
    test('liste boş', () {
      final savedJobs = buildRepository(
        FakeApi(handler: (_) => okList(const [])),
      );

      expect(savedJobs.savedJobs, isEmpty);
      expect(savedJobs.isSaved('job_1'), isFalse);
    });
  });

  group('SavedJobsRepository.load', () {
    test('kayıtlı ilanlar çekilir', () async {
      final api = FakeApi(handler: (_) => okList([jobBody()]));
      final savedJobs = buildRepository(api);

      await savedJobs.load();

      expect(api.requests.single.path, '/users/me/saved-jobs');
      expect(savedJobs.savedJobs.single.title, 'Garson');
      expect(savedJobs.isSaved('job_1'), isTrue);
    });

    test('ikinci çağrı ağa çıkmaz, force ile çıkar', () async {
      final api = FakeApi(handler: (_) => okList(const []));
      final savedJobs = buildRepository(api);

      await savedJobs.load();
      await savedJobs.load();
      expect(api.requests, hasLength(1));

      await savedJobs.load(force: true);
      expect(api.requests, hasLength(2));
    });

    test('hata Failure olarak döner', () async {
      final api = FakeApi(handler: (_) => _fail);
      final savedJobs = buildRepository(api);

      final result = await savedJobs.load();

      expect(result.errorOrNull?.message, 'Sunucu hatası');
      expect(savedJobs.savedJobs, isEmpty);
    });
  });

  group('SavedJobsRepository.toggleSave', () {
    test('kaydetme POST atar ve listeye ekler', () async {
      final api = FakeApi(handler: (_) => _ok);
      final savedJobs = buildRepository(api);

      final ok = await savedJobs.toggleSave(buildJob(id: 'job_1'));

      expect(ok, isA<Ok<void>>());
      expect(api.requests.single.method, 'POST');
      expect(api.requests.single.path, '/users/me/saved-jobs/job_1');
      expect(savedJobs.isSaved('job_1'), isTrue);
    });

    test('ikinci çağrı DELETE atar ve listeden çıkarır', () async {
      final api = FakeApi(handler: (_) => _ok);
      final savedJobs = buildRepository(api);
      final job = buildJob(id: 'job_1');

      await savedJobs.toggleSave(job);
      await savedJobs.toggleSave(job);

      expect(api.requests.map((r) => r.method), ['POST', 'DELETE']);
      expect(savedJobs.isSaved('job_1'), isFalse);
    });

    // İkon dokunur dokunmaz değişmeli; istek arkada gidiyor.
    test('istek bitmeden liste güncellenir', () async {
      final api = FakeApi(handler: (_) => _ok);
      final savedJobs = buildRepository(api);

      final pending = savedJobs.toggleSave(buildJob(id: 'job_1'));

      expect(
        savedJobs.isSaved('job_1'),
        isTrue,
        reason: 'iyimser güncelleme beklenmeden görünmeli',
      );
      await pending;
    });

    test('sunucu reddederse değişiklik geri alınır', () async {
      final api = FakeApi(handler: (_) => _fail);
      final savedJobs = buildRepository(api);

      final ok = await savedJobs.toggleSave(buildJob(id: 'job_1'));

      expect(ok.errorOrNull?.message, 'Sunucu hatası');
      expect(savedJobs.isSaved('job_1'), isFalse, reason: 'geri alınmalı');
    });

    test('kaldırma başarısız olursa ilan listede kalır', () async {
      var shouldFail = false;
      final api = FakeApi(handler: (_) => shouldFail ? _fail : _ok);
      final savedJobs = buildRepository(api);
      final job = buildJob(id: 'job_1');

      await savedJobs.toggleSave(job);
      shouldFail = true;
      final ok = await savedJobs.toggleSave(job);

      expect(ok, isA<Failure<void>>());
      expect(savedJobs.isSaved('job_1'), isTrue, reason: 'geri alınmalı');
    });

    test('aynı id\'li farklı nesne kopya kayıt açmaz', () async {
      final api = FakeApi(handler: (_) => _ok);
      final savedJobs = buildRepository(api);

      await savedJobs.toggleSave(buildJob(id: 'job_1', title: 'A'));
      await savedJobs.toggleSave(buildJob(id: 'job_1', title: 'B'));

      expect(savedJobs.savedJobs, isEmpty);
    });

    test('birden fazla ilan bağımsız tutulur', () async {
      final api = FakeApi(handler: (_) => _ok);
      final savedJobs = buildRepository(api);

      await savedJobs.toggleSave(buildJob(id: 'job_1'));
      await savedJobs.toggleSave(buildJob(id: 'job_2'));

      expect(savedJobs.savedJobs, hasLength(2));
      expect(savedJobs.isSaved('job_1'), isTrue);
      expect(savedJobs.isSaved('job_2'), isTrue);
    });

    test('eski kaldırma hatası yeni hesabın listesine geri alınmaz', () async {
      final accountARemove = Completer<FakeApiResponse>();
      var listCall = 0;
      final api = FakeApi(
        handler: (options) {
          if (options.method == 'DELETE') return accountARemove.future;

          listCall++;
          return okList([jobBody(id: listCall == 1 ? 'hesap_a' : 'hesap_b')]);
        },
      );
      final savedJobs = buildRepository(api);
      await savedJobs.load();

      final accountARemoval = savedJobs.toggleSave(savedJobs.savedJobs.single);
      await api.requestsReach(2);

      savedJobs.clear();
      await savedJobs.load();

      accountARemove.complete(_fail);
      expect(await accountARemoval, isA<Failure<void>>());

      expect(savedJobs.savedJobs.map((job) => job.id), ['hesap_b']);
      expect(api.requests, hasLength(3));
    });
  });

  group('SavedJobsRepository.removeJob', () {
    test('kaydı siler', () async {
      final api = FakeApi(handler: (_) => _ok);
      final savedJobs = buildRepository(api);
      await savedJobs.toggleSave(buildJob(id: 'job_1'));

      final ok = await savedJobs.removeJob('job_1');

      expect(ok, isA<Ok<void>>());
      expect(savedJobs.savedJobs, isEmpty);
    });

    test('olmayan id ile çağrılınca listeyi bozmaz ve istek atmaz', () async {
      final api = FakeApi(handler: (_) => _ok);
      final savedJobs = buildRepository(api);
      await savedJobs.toggleSave(buildJob(id: 'job_1'));
      final istekSayisi = api.requests.length;

      final ok = await savedJobs.removeJob('yok');

      expect(ok, isA<Ok<void>>());
      expect(savedJobs.savedJobs, hasLength(1));
      expect(api.requests, hasLength(istekSayisi));
    });
  });

  group('kapsülleme', () {
    test('savedJobs dışarıdan değiştirilemez', () {
      final savedJobs = buildRepository(
        FakeApi(handler: (_) => okList(const [])),
      );

      expect(() => savedJobs.savedJobs.clear(), throwsUnsupportedError);
    });

    test('clear çıkışta kayıtları düşürür', () async {
      final api = FakeApi(handler: (_) => okList([jobBody()]));
      final savedJobs = buildRepository(api);
      await savedJobs.load();

      savedJobs.clear();

      expect(savedJobs.savedJobs, isEmpty);
      expect(savedJobs.hasLoaded, isFalse);
    });

    test('geç eski yanıt yeni hesabın kayıtlı ilanlarını ezmez', () async {
      final accountAResponse = Completer<FakeApiResponse>();
      final accountBResponse = Completer<FakeApiResponse>();
      var call = 0;
      final api = FakeApi(
        handler: (_) {
          call++;
          return call == 1 ? accountAResponse.future : accountBResponse.future;
        },
      );
      final savedJobs = buildRepository(api);

      final accountALoad = savedJobs.load();
      await api.requestsReach(1);

      savedJobs.clear();
      final accountBLoad = savedJobs.load();
      final bStarted = await Future.any([
        api.requestsReach(2).then((_) => true),
        accountBLoad.then((_) => false),
      ]);
      expect(bStarted, isTrue, reason: 'Yeni oturumun isteği engellenmemeli');

      accountAResponse.complete(okList([jobBody(id: 'hesap_a')]));
      await accountALoad;

      expect(savedJobs.savedJobs, isEmpty);
      expect(savedJobs.hasLoaded, isFalse);

      accountBResponse.complete(okList([jobBody(id: 'hesap_b')]));
      await accountBLoad;

      expect(savedJobs.savedJobs.map((job) => job.id), ['hesap_b']);
      expect(savedJobs.hasLoaded, isTrue);
    });
  });
}
