import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:koala/employee/features/auth/services/user_service.dart';
import 'package:koala/employee/features/profile/repositories/user_repository.dart';
import 'package:koala/product/utils/result.dart';

import '../../../../support/fake_api.dart';

/// Sahte sunucudan dönen, en az alanla dolu bir kullanıcı gövdesi.
Map<String, dynamic> userBody({String firstName = 'Yakup', String? about}) {
  return {
    'id': 'user-1',
    'firstName': firstName,
    'lastName': 'Kahraman',
    'email': 'a@b.com',
    'about': about,
    'isEmployer': false,
  };
}

UserRepository buildRepository(FakeApi api) {
  return UserRepository(userService: UserService.withClient(api.client));
}

void main() {
  group('Kullanıcı durumunda profil fotoğrafı yükleme', () {
    test('yükleme sonrası kullanıcı görünür fotoğrafıyla tazelenir', () async {
      final api = FakeApi(
        handler: (options) => options.method == 'PUT'
            ? const FakeApiResponse(statusCode: 200, body: {'success': true})
            : FakeApiResponse(
                statusCode: 200,
                body: {
                  'success': true,
                  'data': {
                    ...userBody(),
                    'profilePictureUrl': 'https://cdn.test/avatar.jpg',
                  },
                },
              ),
      );
      final users = buildRepository(api);
      final file = File(
        '${Directory.systemTemp.path}/koala-provider-avatar.jpg',
      )..writeAsBytesSync(const [1, 2, 3]);
      addTearDown(() => file.deleteSync());

      final uploaded = await users.uploadProfilePicture(file.path);

      expect(uploaded, isA<Ok<void>>());
      expect(users.user?.profilePictureUrl, 'https://cdn.test/avatar.jpg');
      expect(api.requests.map((request) => request.method), ['PUT', 'GET']);
    });
  });

  group('Kullanıcı durumunda özgeçmiş yükleme', () {
    test('CV yüklendikten sonra profil durumu tazelenir', () async {
      final api = FakeApi(
        handler: (options) => options.method == 'PUT'
            ? const FakeApiResponse(
                statusCode: 200,
                body: {'success': true, 'data': '/users/me/cv/file'},
              )
            : FakeApiResponse(
                statusCode: 200,
                body: {
                  'success': true,
                  'data': {...userBody(), 'cvUrl': '/users/me/cv/file'},
                },
              ),
      );
      final users = buildRepository(api);
      final file = File('${Directory.systemTemp.path}/koala-provider-cv.pdf')
        ..writeAsBytesSync(const [1, 2, 3]);
      addTearDown(() => file.deleteSync());

      final uploaded = await users.uploadCv(file.path);

      expect(uploaded, isA<Ok<void>>());
      expect(users.user?.cvUrl, '/users/me/cv/file');
    });
  });

  group('Kullanıcı durumunda özgeçmiş kaldırma', () {
    test('CV silindikten sonra profil boş durumla tazelenir', () async {
      final api = FakeApi(
        handler: (options) => options.method == 'DELETE'
            ? const FakeApiResponse(statusCode: 200, body: {'success': true})
            : FakeApiResponse(
                statusCode: 200,
                body: {'success': true, 'data': userBody()},
              ),
      );
      final users = buildRepository(api);

      final deleted = await users.deleteCv();

      expect(deleted, isA<Ok<void>>());
      expect(users.user?.cvUrl, isNull);
      expect(api.requests.map((request) => request.method), ['DELETE', 'GET']);
    });
  });

  group('UserRepository.load', () {
    test('başlangıçta kullanıcı yok', () {
      final api = FakeApi(
        handler: (_) => const FakeApiResponse(statusCode: 200),
      );

      final users = buildRepository(api);

      expect(users.user, isNull);
    });

    test('başarılı yanıtta kullanıcı dolar', () async {
      final api = FakeApi(
        handler: (_) => FakeApiResponse(
          statusCode: 200,
          body: {
            'success': true,
            'data': userBody(about: 'Merhaba'),
          },
        ),
      );

      final users = buildRepository(api);
      final result = await users.load();

      expect(result.valueOrNull?.fullName, 'Yakup Kahraman');
      expect(users.user?.fullName, 'Yakup Kahraman');
      expect(users.user?.about, 'Merhaba');
    });

    test('hata Failure olarak döner, depoda iz bırakmaz', () async {
      final api = FakeApi(
        handler: (_) => const FakeApiResponse(
          statusCode: 500,
          body: {'success': false, 'message': 'Sunucu hatası'},
        ),
      );

      final users = buildRepository(api);
      var notified = false;
      users.addListener(() => notified = true);
      final result = await users.load();

      expect(users.user, isNull);
      expect(result.errorOrNull?.message, 'Sunucu hatası');
      expect(notified, isFalse);
    });

    test('hatadan sonraki yükleme kullanıcıyı getirir', () async {
      var shouldFail = true;
      final api = FakeApi(
        handler: (_) => shouldFail
            ? const FakeApiResponse(
                statusCode: 500,
                body: {'success': false, 'message': 'Sunucu hatası'},
              )
            : FakeApiResponse(
                statusCode: 200,
                body: {'success': true, 'data': userBody()},
              ),
      );

      final users = buildRepository(api);
      expect(await users.load(), isA<Failure<Object?>>());

      shouldFail = false;
      expect(await users.load(), isA<Ok<Object?>>());
      expect(users.user, isNotNull);
    });

    test('süren yükleme varken ikinci çağrı ağa çıkmaz', () async {
      final api = FakeApi(
        handler: (_) => FakeApiResponse(
          statusCode: 200,
          body: {'success': true, 'data': userBody()},
        ),
      );

      final users = buildRepository(api);
      await Future.wait([users.load(), users.load()]);

      expect(api.requests, hasLength(1));
    });

    // Soğuk açılışta işveren ana sayfası `/users/me`'yi başlatmışken gelen
    // push dokunması `await load()` deyip boş kullanıcı bulmamalı: ikinci
    // çağrı ağa çıkmaz ama süren isteğin bitmesini bekler.
    test('süren yükleme varken ikinci çağrı onun bitmesini bekler', () async {
      final response = Completer<FakeApiResponse>();
      final api = FakeApi(handler: (_) => response.future);
      final users = buildRepository(api);

      final first = users.load();
      await api.requestsReach(1);
      var secondDone = false;
      final second = users.load().whenComplete(() => secondDone = true);
      await Future<void>.delayed(Duration.zero);

      expect(secondDone, isFalse);
      expect(users.user, isNull);

      response.complete(
        FakeApiResponse(
          statusCode: 200,
          body: {'success': true, 'data': userBody()},
        ),
      );
      await Future.wait([first, second]);

      expect(secondDone, isTrue);
      expect(users.user?.id, 'user-1');
      expect(api.requests, hasLength(1));
    });

    test('elde kullanıcı varken tazelemeler de üst üste binmez', () async {
      final api = FakeApi(
        handler: (_) => FakeApiResponse(
          statusCode: 200,
          body: {'success': true, 'data': userBody()},
        ),
      );

      final users = buildRepository(api);
      await users.load();

      await Future.wait([users.load(), users.load()]);

      // İlk yükleme + tek tazeleme.
      expect(api.requests, hasLength(2));
    });

    test('aynı veriyle dönen tazeleme dinleyenlere haber vermez', () async {
      final api = FakeApi(
        handler: (_) => FakeApiResponse(
          statusCode: 200,
          body: {'success': true, 'data': userBody()},
        ),
      );

      final users = buildRepository(api);
      await users.load();

      var notifications = 0;
      users.addListener(() => notifications++);
      await users.load();

      expect(notifications, 0);
    });
  });

  group('UserRepository.ensure', () {
    test('elde kullanıcı varken ağa çıkmaz', () async {
      final api = FakeApi(
        handler: (_) => FakeApiResponse(
          statusCode: 200,
          body: {'success': true, 'data': userBody()},
        ),
      );
      final users = buildRepository(api);
      await users.load();

      final result = await users.ensure();

      expect(result.valueOrNull?.id, 'user-1');
      expect(api.requests, hasLength(1));
    });

    test('kullanıcı yokken yükler', () async {
      final api = FakeApi(
        handler: (_) => FakeApiResponse(
          statusCode: 200,
          body: {'success': true, 'data': userBody()},
        ),
      );
      final users = buildRepository(api);

      final result = await users.ensure();

      expect(result.valueOrNull?.id, 'user-1');
      expect(api.requests, hasLength(1));
    });
  });

  group('UserRepository.updateProfile', () {
    test('yanıttaki kullanıcı eldekinin yerine geçer', () async {
      final api = FakeApi(
        handler: (options) => options.method == 'GET'
            ? FakeApiResponse(
                statusCode: 200,
                body: {'success': true, 'data': userBody()},
              )
            : FakeApiResponse(
                statusCode: 200,
                body: {
                  'success': true,
                  'data': {
                    'user': userBody(firstName: 'Ahmet', about: 'Yeni'),
                    'pendingVerifications': const [],
                  },
                },
              ),
      );

      final users = buildRepository(api);
      await users.load();

      final pending = await users.updateProfile(about: 'Yeni');

      expect(pending.valueOrNull, isEmpty);
      expect(users.user?.firstName, 'Ahmet');
      expect(users.user?.about, 'Yeni');
    });

    test('hata Failure döner ve eldeki kullanıcı korunur', () async {
      final api = FakeApi(
        handler: (options) => options.method == 'GET'
            ? FakeApiResponse(
                statusCode: 200,
                body: {'success': true, 'data': userBody()},
              )
            : const FakeApiResponse(
                statusCode: 400,
                body: {'success': false, 'message': 'Ad değiştirilemez'},
              ),
      );

      final users = buildRepository(api);
      await users.load();

      final pending = await users.updateProfile(firstName: 'Ahmet');

      expect(pending.errorOrNull?.message, 'Ad değiştirilemez');
      expect(users.user?.firstName, 'Yakup');
    });
  });

  group('UserRepository.clear', () {
    test('çıkışta kullanıcı düşer', () async {
      final api = FakeApi(
        handler: (_) => FakeApiResponse(
          statusCode: 200,
          body: {'success': true, 'data': userBody()},
        ),
      );

      final users = buildRepository(api);
      await users.load();
      users.clear();

      expect(users.user, isNull);
    });

    test('geç eski yanıt yeni hesabın profilini ezmez', () async {
      final accountAResponse = Completer<FakeApiResponse>();
      final accountBResponse = Completer<FakeApiResponse>();
      var call = 0;
      final api = FakeApi(
        handler: (_) {
          call++;
          if (call == 1) return accountAResponse.future;
          return accountBResponse.future;
        },
      );
      final users = buildRepository(api);

      final accountALoad = users.load();
      await api.requestsReach(1);

      users.clear();
      final accountBLoad = users.load();
      final bStarted = await Future.any([
        api.requestsReach(2).then((_) => true),
        accountBLoad.then((_) => false),
      ]);
      expect(bStarted, isTrue, reason: 'Yeni oturumun isteği engellenmemeli');

      accountAResponse.complete(
        FakeApiResponse(
          statusCode: 200,
          body: {
            'success': true,
            'data': userBody(firstName: 'A'),
          },
        ),
      );
      expect(await accountALoad, isA<Failure<Object?>>());

      expect(users.user, isNull);

      accountBResponse.complete(
        FakeApiResponse(
          statusCode: 200,
          body: {
            'success': true,
            'data': userBody(firstName: 'B'),
          },
        ),
      );
      await accountBLoad;

      expect(api.requests, hasLength(2));
      expect(users.user?.firstName, 'B');
    });

    test(
      'eski fotoğraf yüklemesi yeni oturumla profil isteği başlatmaz',
      () async {
        final accountAUpload = Completer<FakeApiResponse>();
        final api = FakeApi(
          handler: (options) => options.method == 'PUT'
              ? accountAUpload.future
              : FakeApiResponse(
                  statusCode: 200,
                  body: {
                    'success': true,
                    'data': userBody(firstName: 'B'),
                  },
                ),
        );
        final users = buildRepository(api);
        final file = File(
          '${Directory.systemTemp.path}/koala-stale-provider-avatar.jpg',
        )..writeAsBytesSync(const [1, 2, 3]);
        addTearDown(() => file.deleteSync());

        final accountAUploadResult = users.uploadProfilePicture(file.path);
        await api.requestsReach(1);

        users.clear();
        await users.load();

        accountAUpload.complete(
          const FakeApiResponse(statusCode: 200, body: {'success': true}),
        );

        expect(await accountAUploadResult, isA<Failure<void>>());
        expect(users.user?.firstName, 'B');
        expect(api.requests.map((request) => request.method), [
          'PUT',
          'GET',
        ], reason: 'Eski yükleme B oturumunda /users/me çağırmamalı');
      },
    );
  });
}
