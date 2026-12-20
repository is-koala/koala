import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:koala/employee/features/settings/models/identity_review.dart';
import 'package:koala/employee/features/settings/repositories/identity_review_repository.dart';
import 'package:koala/employee/features/settings/services/identity_document_service.dart';
import 'package:koala/product/utils/result.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/identity_document_fixtures.dart';

void main() {
  IdentityReviewRepository repositoryFor(FakeApi api) =>
      IdentityReviewRepository(
        service: IdentityDocumentService.withClient(api.client),
      );

  test('yükleme sonrası inceleme ve hasLoaded dolu', () async {
    final api = FakeApi(
      handler: (_) => identityReviewResponse(status: 'PENDING'),
    );
    final reviews = repositoryFor(api);

    expect(reviews.hasLoaded, isFalse);
    final result = await reviews.load();

    expect(result, isA<Ok<IdentityReview?>>());
    expect(reviews.hasLoaded, isTrue);
    expect(reviews.review?.status, IdentityReviewStatus.pending);
  });

  test('hiç inceleme yoksa review null ama hasLoaded true', () async {
    // "bilinmiyor" ile "yok" ayrı: rozet ilkinde bayrağa, ikincisinde
    // duruma göre çiziliyor.
    final api = FakeApi(handler: (_) => noIdentityReviewResponse);
    final reviews = repositoryFor(api);

    await reviews.load();

    expect(reviews.hasLoaded, isTrue);
    expect(reviews.review, isNull);
    expect(
      reviews.statusFor(identityVerified: false),
      IdentityStatus.unverified,
    );
  });

  test('hata eldeki kaydı korur, mesaj sonuçta döner', () async {
    var fail = false;
    final api = FakeApi(
      handler: (_) => fail
          ? const FakeApiResponse.connectionError()
          : identityReviewResponse(status: 'REJECTED'),
    );
    final reviews = repositoryFor(api);
    await reviews.load();
    fail = true;

    final result = await reviews.load();

    expect(result.errorOrNull, isNotNull);
    expect(reviews.review?.status, IdentityReviewStatus.rejected);
    expect(reviews.hasLoaded, isTrue);
  });

  test('süren okuma varken ikinci load aynı yanıtı bekliyor', () async {
    // Açılışta başlayan okuma sürerken kimlik ekranı açılırsa, ekranın
    // kararı bitmemiş okumanın eski değerine değil yanıtına dayanmalı.
    final gate = Completer<void>();
    final api = FakeApi(
      handler: (_) async {
        await gate.future;
        return identityReviewResponse(status: 'PENDING');
      },
    );
    final reviews = repositoryFor(api);

    final first = reviews.load();
    final second = reviews.load();
    await api.requestsReach(1);
    expect(api.requests, hasLength(1));

    var secondDone = false;
    unawaited(second.then((_) => secondDone = true));
    await Future<void>.delayed(Duration.zero);
    expect(secondDone, isFalse, reason: 'ikinci çağrı hemen dönmemeli');

    gate.complete();
    await Future.wait([first, second]);

    expect(secondDone, isTrue);
    expect(reviews.review?.status, IdentityReviewStatus.pending);
    expect(api.requests, hasLength(1), reason: 'tek istek');
  });

  test('bitmiş okumadan sonra load yeniden soruyor', () async {
    var status = 'PENDING';
    final api = FakeApi(handler: (_) => identityReviewResponse(status: status));
    final reviews = repositoryFor(api);
    await reviews.load();
    status = 'APPROVED';

    await reviews.load();

    expect(api.requests, hasLength(2));
    expect(reviews.review?.status, IdentityReviewStatus.approved);
  });

  test('apply gönderim yanıtını istek atmadan yerine koyuyor', () {
    final api = FakeApi(handler: (_) => noIdentityReviewResponse);
    final reviews = repositoryFor(api);
    var notified = 0;
    reviews.addListener(() => notified++);

    reviews.apply(
      const IdentityReview(id: 'r', status: IdentityReviewStatus.pending),
    );

    expect(reviews.review?.isPending, isTrue);
    expect(reviews.hasLoaded, isTrue);
    expect(notified, 1);
    expect(api.requests, isEmpty);
  });

  test('clear sonrası geç gelen yanıt yeni oturuma yazmıyor', () async {
    final gate = Completer<void>();
    final api = FakeApi(
      handler: (_) async {
        await gate.future;
        return identityReviewResponse(status: 'REJECTED');
      },
    );
    final reviews = repositoryFor(api);

    final pending = reviews.load();
    reviews.clear();
    gate.complete();
    await pending;

    expect(reviews.review, isNull);
    expect(reviews.hasLoaded, isFalse);
    expect(
      reviews.statusFor(identityVerified: false),
      IdentityStatus.unverified,
    );
  });

  test('statusFor bayrağı incelemenin önüne koyuyor', () async {
    final api = FakeApi(
      handler: (_) => identityReviewResponse(status: 'REJECTED'),
    );
    final reviews = repositoryFor(api);
    await reviews.load();

    expect(reviews.statusFor(identityVerified: true), IdentityStatus.verified);
    expect(reviews.statusFor(identityVerified: false), IdentityStatus.rejected);
  });
}
