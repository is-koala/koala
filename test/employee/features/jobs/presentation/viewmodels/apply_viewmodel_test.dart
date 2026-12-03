import 'package:flutter_test/flutter_test.dart';
import 'package:koala/employee/features/auth/models/current_user.dart';
import 'package:koala/employee/features/auth/services/user_service.dart';
import 'package:koala/employee/features/jobs/models/application_readiness.dart';
import 'package:koala/employee/features/jobs/presentation/providers/apply_provider.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/apply_viewmodel.dart';
import 'package:koala/employee/features/jobs/services/job_application_service.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';

import '../../../../../support/fake_api.dart';
import '../../../../../support/fixtures.dart';

Map<String, dynamic> _userJson({bool identityVerified = true}) => {
  'id': 'worker-1',
  'firstName': 'Ali',
  'lastName': 'Çalışan',
  'email': 'ali@example.com',
  'isEmployer': false,
  'identityVerified': identityVerified,
  'maskedIban': 'TR18***2315',
  'address': {'cityName': 'İstanbul', 'districtName': 'Kadıköy'},
};

({ApplyViewModel viewModel, UserProvider users, FakeApi api}) _build({
  Map<String, dynamic>? user,
  FakeApiResponse? Function(String path)? respond,
}) {
  final api = FakeApi(
    handler: (request) =>
        respond?.call(request.path) ??
        FakeApiResponse(
          statusCode: 200,
          body: {'success': true, 'data': _userJson()},
        ),
  );
  final users = user == null
      ? UserProvider(userService: UserService.withClient(api.client))
      : UserProvider.withUser(
          CurrentUser.fromJson(user),
          userService: UserService.withClient(api.client),
        );
  final applications = ApplyProvider(
    service: JobApplicationService.withClient(api.client),
  );
  final viewModel = ApplyViewModel(
    job: buildJob(id: 'job_1'),
    users: users,
    applications: applications,
  );
  return (viewModel: viewModel, users: users, api: api);
}

void main() {
  group('ApplyViewModel', () {
    test('kullanıcı bilinmeden gönder kapalı', () {
      final (:viewModel, users: _, api: _) = _build();
      viewModel.setAgreedToTerms(true);

      expect(viewModel.readinessKnown, isFalse);
      expect(viewModel.canSubmit, isFalse);
    });

    test('eksik varsa gönder kapalı ve etiket eksikleri söyler', () {
      final (:viewModel, users: _, api: _) = _build(
        user: _userJson(identityVerified: false),
      );
      viewModel.setAgreedToTerms(true);

      expect(viewModel.readiness.missing, [ApplicationRequirement.identity]);
      expect(viewModel.canSubmit, isFalse);
      expect(viewModel.submitLabel, 'Önce Eksikleri Tamamla');
    });

    test('eksik yoksa koşul onayıyla gönder açılır', () {
      final (:viewModel, users: _, api: _) = _build(user: _userJson());

      expect(viewModel.canSubmit, isFalse);
      viewModel.setAgreedToTerms(true);
      expect(viewModel.canSubmit, isTrue);
    });

    // Regresyon: sessiz tazeleme aynı kullanıcıyı getirince ekran sayfa
    // geçişinin ortasında yeniden kuruluyor, geçiş takılıyordu.
    test('aynı veriyle tazeleme ekrana bildirim göndermez', () async {
      final (:viewModel, :users, api: _) = _build(user: _userJson());
      var notified = 0;
      viewModel.addListener(() => notified++);

      await users.load(silent: true);

      expect(notified, 0);
    });

    test('eksik tamamlanınca ekrana bildirim gider', () async {
      final (:viewModel, :users, api: _) = _build(
        user: _userJson(identityVerified: false),
      );
      var notified = 0;
      viewModel.addListener(() => notified++);

      await users.load(silent: true);

      expect(notified, 1);
      expect(viewModel.readiness.isReady, isTrue);
    });

    test('sunucunun şart reddi errorCode ile döner', () async {
      final (:viewModel, users: _, api: _) = _build(
        user: _userJson(),
        respond: (path) => path == '/jobs/job_1/applications'
            ? const FakeApiResponse(
                statusCode: 400,
                body: {
                  'success': false,
                  'message': 'Adres gerekli',
                  'errorCode': 'APPLICANT_ADDRESS_REQUIRED',
                },
              )
            : null,
      );

      await viewModel.submit.execute(null);

      final error = viewModel.submit.result?.errorOrNull;
      expect(
        ApplicationRequirement.fromErrorCode(error?.errorCode),
        ApplicationRequirement.address,
      );
    });
  });
}
