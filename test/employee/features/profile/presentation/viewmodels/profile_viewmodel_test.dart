import 'package:flutter_test/flutter_test.dart';
import 'package:koala/employee/features/auth/models/current_user.dart';
import 'package:koala/employee/features/auth/services/user_service.dart';
import 'package:koala/employee/features/profile/presentation/providers/availability_provider.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/employee/features/profile/presentation/viewmodels/profile_viewmodel.dart';
import 'package:koala/employee/features/profile/services/experience_service.dart';
import 'package:koala/employee/features/settings/presentation/providers/identity_review_provider.dart';
import 'package:koala/employee/features/settings/services/identity_document_service.dart';
import 'package:koala/product/services/availability_service.dart';

import '../../../../../support/fake_api.dart';

Map<String, dynamic> _userJson({String about = 'Merhaba'}) => {
  'id': 'user-1',
  'firstName': 'Ali',
  'lastName': 'Çalışan',
  'email': 'ali@example.com',
  'isEmployer': false,
  'about': about,
};

({ProfileViewModel viewModel, UserProvider users}) _build(FakeApi api) {
  final users = UserProvider.withUser(
    CurrentUser.fromJson(_userJson()),
    userService: UserService.withClient(api.client),
  );
  final viewModel = ProfileViewModel(
    users: users,
    availability: AvailabilityProvider(
      service: AvailabilityService.withClient(api.client),
    ),
    identityReview: IdentityReviewProvider(
      service: IdentityDocumentService.withClient(api.client),
    ),
    experienceService: ExperienceService.withClient(api.client),
  );
  return (viewModel: viewModel, users: users);
}

void main() {
  group('ProfileViewModel', () {
    // Regresyon: kabukta canlı duran profil, başka ekrandaki sessiz tazeleme
    // aynı kullanıcıyı getirdiğinde de yeniden kuruluyor, geçiş takılıyordu.
    test('aynı veriyle tazeleme ekrana bildirim göndermez', () async {
      final api = FakeApi(
        handler: (_) => FakeApiResponse(
          statusCode: 200,
          body: {'success': true, 'data': _userJson()},
        ),
      );
      final (:viewModel, :users) = _build(api);
      final before = viewModel.user;
      var notified = 0;
      viewModel.addListener(() => notified++);

      await users.load(silent: true);

      expect(notified, 0);
      expect(identical(viewModel.user, before), isTrue);
    });

    test('değişen kullanıcı ekrana bildirilir', () async {
      final api = FakeApi(
        handler: (_) => FakeApiResponse(
          statusCode: 200,
          body: {
            'success': true,
            'data': _userJson(about: 'Yeni'),
          },
        ),
      );
      final (:viewModel, :users) = _build(api);
      var notified = 0;
      viewModel.addListener(() => notified++);

      await users.load(silent: true);

      expect(notified, 1);
      expect(viewModel.user?.about, 'Yeni');
    });

    test('kayıt silinince kullanıcı tazelenir ve mesaj döner', () async {
      final api = FakeApi(
        handler: (request) => request.method == 'DELETE'
            ? const FakeApiResponse(statusCode: 200, body: {'success': true})
            : FakeApiResponse(
                statusCode: 200,
                body: {'success': true, 'data': _userJson()},
              ),
      );
      final (:viewModel, users: _) = _build(api);
      final experience = CurrentUser.fromJson({
        ..._userJson(),
        'experiences': [
          {'id': 'exp-1', 'title': 'Garson', 'startDate': '2024-01-01'},
        ],
      }).experiences.single;

      await viewModel.deleteExperience.execute(experience);

      expect(viewModel.deleteExperience.result?.valueOrNull, 'Deneyim silindi');
      expect(api.requests.map((r) => r.method), ['DELETE', 'GET']);
    });

    test('kayıt hatası komutta kalır, kullanıcı tazelenmez', () async {
      final api = FakeApi(
        handler: (_) => const FakeApiResponse(
          statusCode: 400,
          body: {'success': false, 'message': 'Geçersiz'},
        ),
      );
      final (:viewModel, users: _) = _build(api);
      final experience = CurrentUser.fromJson({
        ..._userJson(),
        'experiences': [
          {'id': 'exp-1', 'title': 'Garson', 'startDate': '2024-01-01'},
        ],
      }).experiences.single;

      await viewModel.deleteExperience.execute(experience);

      expect(viewModel.deleteExperience.error, isTrue);
      expect(api.requests.map((r) => r.method), ['DELETE']);
    });
  });
}
