import 'package:dio/dio.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_user_profile_viewmodel.dart';
import 'package:koala/product/widgets/view_model_host.dart';
import 'package:koala/business/features/home/models/job_applicant.dart';
import 'package:koala/business/features/home/presentation/pages/b_user_profile_page.dart';
import 'package:koala/business/features/home/presentation/providers/b_talent_pool_provider.dart';
import 'package:koala/business/features/home/services/b_candidate_profile_service.dart';
import 'package:koala/employee/features/home/models/job_detail.dart';
import 'package:koala/employee/features/jobs/models/job_application.dart';
import 'package:koala/employee/features/jobs/services/review_service.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/services/availability_service.dart';
import 'package:koala/product/widgets/profile_cover.dart';
import 'package:provider/provider.dart';

import '../../../../../support/fake_api.dart';
import '../../../../../support/finders.dart';
import '../../../../../support/pump.dart';

const _applicant = JobApplicant(
  id: 'application-1',
  status: ApplicationStatus.applied,
  user: JobCreator(id: 'worker-1', firstName: 'Ayşe', lastName: 'Yılmaz'),
);

const _profileJson = {
  'id': 'worker-1',
  'firstName': 'Ayşe',
  'lastName': 'Yılmaz',
  'jobTitle': 'Barista',
};

const _badgeJson = {
  'code': 'GEZGIN_GOLD',
  'family': 'GEZGIN',
  'tier': 'GOLD',
  'name': 'Gezgin',
};

FakeApiResponse _ok(Object? data) =>
    FakeApiResponse(statusCode: 200, body: {'success': true, 'data': data});

const _failed = FakeApiResponse(
  statusCode: 500,
  body: {'success': false, 'message': 'Sunucu hatası.'},
);

/// Uçları yola göre yanıtlayan tek sahte sunucu; her uç ayrı ayrı
/// düşürülebiliyor.
Future<FakeApi> _pumpProfile(
  WidgetTester tester, {
  required Brightness brightness,
  Map<String, Object?> profile = _profileJson,
  FutureOr<FakeApiResponse>? Function(RequestOptions request)? override,
  bool settle = true,
}) async {
  final api = FakeApi(
    handler: (request) {
      final overridden = override?.call(request);
      if (overridden != null) return overridden;
      return switch (request.path) {
        '/users/worker-1' => _ok(profile),
        '/users/worker-1/availability' => _ok(const {
          'slots': [],
          'exceptions': [],
        }),
        '/users/worker-1/rating-summary' => _ok(const {
          'userId': 'worker-1',
          'reviewCount': 12,
          'averageRating': 4.5,
        }),
        '/users/worker-1/reviews' => _ok(const {
          'content': [
            {
              'id': 'review-1',
              'rating': 5,
              'comment': 'Çok titiz çalıştı.',
              'author': {
                'id': 'employer-1',
                'firstName': 'Mehmet',
                'lastName': 'Kaya',
              },
              'createdAt': '2026-09-01T10:00:00Z',
            },
          ],
          'last': true,
        }),
        '/users/worker-1/badges' => _ok(const [_badgeJson]),
        _ => _ok(const []),
      };
    },
  );

  await pumpInApp(
    tester,
    ChangeNotifierProvider(
      create: (_) => BTalentPoolProvider(),
      child: ViewModelHost(
        create: (context) => BUserProfileViewModel(
          applicant: _applicant,
          profileService: BCandidateProfileService.withClient(api.client),
          availabilityService: AvailabilityService.withClient(api.client),
          reviewService: ReviewService.withClient(api.client),
        ),
        builder: (context, viewModel) => BUserProfilePage(viewModel: viewModel),
      ),
    ),
    brightness: brightness,
  );
  for (var index = 0; index < 20; index++) {
    await tester.pump(const Duration(milliseconds: 10));
  }
  // Profil yanıtı bekletilen testte yükleme halkası dönmeye devam ediyor;
  // orada `pumpAndSettle` hiç dönmez.
  if (settle) await tester.pumpAndSettle();
  return api;
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'puan, son yorumlar ve rozetler mevcut uçlardan gelir (${brightness.name})',
      (tester) async {
        final api = await _pumpProfile(tester, brightness: brightness);

        final paths = api.requests.map((request) => request.path).toList();
        expect(paths, contains('/users/worker-1/rating-summary'));
        expect(paths, contains('/users/worker-1/reviews'));
        expect(paths, contains('/users/worker-1/badges'));
        expect(
          api.requests
              .firstWhere((request) => request.path.endsWith('/reviews'))
              .queryParameters['size'],
          3,
        );

        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('candidate-review-review-1')),
          200,
        );
        expect(find.text('4.5'), findsOneWidget);
        expect(find.text('(12)'), findsOneWidget);
        expect(find.text('Gezgin · Altın'), findsOneWidget);
        expect(find.text('Çok titiz çalıştı.'), findsOneWidget);
        // Eski sunucu profilde tamamlanan iş sayısını göndermiyor; satır yok.
        expect(
          find.byKey(const ValueKey('candidate-completed-jobs')),
          findsNothing,
        );
      },
    );
  }

  // Kapak iki ekranın ortak `ProfileCover`'ı (is-koala/koala#182); işveren
  // aday sayfası mesleği ve konumu hâlâ aynı kapakta çizmeli.
  for (final brightness in Brightness.values) {
    testWidgets(
      'kapakta meslek ve konum etiketi çizilir (${brightness.name})',
      (tester) async {
        await _pumpProfile(
          tester,
          brightness: brightness,
          profile: const {
            ..._profileJson,
            'cityName': 'İstanbul',
            'districtName': 'Kadıköy',
          },
        );

        final cover = find.byType(ProfileCover);
        expect(cover, findsOneWidget);
        expect(
          find.descendant(of: cover, matching: find.text('Ayşe Yılmaz')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: cover, matching: find.text('Barista')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: cover, matching: find.text('Kadıköy/İstanbul')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: cover, matching: findAppIcon(AppIcons.location)),
          findsOneWidget,
        );
        // Aday sayfasında rol etiketi yok.
        expect(
          find.descendant(of: cover, matching: find.text('İşveren')),
          findsNothing,
        );
      },
    );
  }

  // koala-backend#282 profil yanıtına tamamlanan iş sayısını ekliyor.
  testWidgets('profil yanıtındaki tamamlanan iş sayısını yazar', (
    tester,
  ) async {
    await _pumpProfile(
      tester,
      brightness: Brightness.light,
      profile: const {
        ..._profileJson,
        'completedJobCount': 7,
        'averageRating': 4.5,
        'reviewCount': 12,
        'badges': [_badgeJson],
      },
    );

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('candidate-completed-jobs')),
      200,
    );
    expect(find.text('Tamamlanan iş: 7'), findsOneWidget);
  });

  // Rozet ucu düşse de profil yanıtı aynı listeyi taşıyorsa rozetler çizilir;
  // yorumlar geldiği için hata şeridi de yok.
  testWidgets('rozet ucu düşünce profildeki kopyaya düşer', (tester) async {
    await _pumpProfile(
      tester,
      brightness: Brightness.dark,
      profile: const {
        ..._profileJson,
        'badges': [_badgeJson],
      },
      override: (request) => request.path.endsWith('/badges') ? _failed : null,
    );

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('candidate-badge-GEZGIN_GOLD')),
      200,
    );
    expect(find.text('Gezgin · Altın'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('candidate-reputation-retry')),
      findsNothing,
    );
  });

  // Yarış: rozet ucu düştü, profil ondan SONRA geldi. Yedek kopya profil
  // gelince devreye girmeli; ilk değerlendirme anına takılı kalmamalı.
  testWidgets('profil rozet hatasından sonra gelse de kopyaya düşer', (
    tester,
  ) async {
    final profileResponse = Completer<FakeApiResponse>();
    await _pumpProfile(
      tester,
      brightness: Brightness.light,
      settle: false,
      override: (request) {
        if (request.path == '/users/worker-1') return profileResponse.future;
        if (request.path.endsWith('/badges')) return _failed;
        return null;
      },
    );

    // Profil hâlâ yolda: rozet için ne yedek var ne uç; "alınamadı".
    expect(
      find.byKey(
        const ValueKey('candidate-badges-failed'),
        skipOffstage: false,
      ),
      findsOneWidget,
    );

    profileResponse.complete(
      _ok(const {
        ..._profileJson,
        'badges': [_badgeJson],
      }),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('candidate-badge-GEZGIN_GOLD')),
      200,
    );
    expect(find.text('Gezgin · Altın'), findsOneWidget);
    expect(find.byKey(const ValueKey('candidate-badges-failed')), findsNothing);
    expect(
      find.byKey(const ValueKey('candidate-reputation-retry')),
      findsNothing,
    );
  });

  testWidgets('yorum ucu düşünce şerit çıkar, puan yerinde kalır', (
    tester,
  ) async {
    final api = await _pumpProfile(
      tester,
      brightness: Brightness.light,
      override: (request) => request.path.endsWith('/reviews') ? _failed : null,
    );

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('candidate-reputation-retry')),
      200,
    );
    expect(find.text('Sunucu hatası.'), findsOneWidget);
    expect(find.text('4.5'), findsOneWidget);

    final before = api.requests
        .where((request) => request.path.endsWith('/reviews'))
        .length;
    await tester.tap(find.byKey(const ValueKey('candidate-reputation-retry')));
    for (var index = 0; index < 20; index++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(
      api.requests.where((request) => request.path.endsWith('/reviews')).length,
      before + 1,
    );
  });
}
