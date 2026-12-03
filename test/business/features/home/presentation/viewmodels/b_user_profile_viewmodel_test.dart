import 'package:flutter_test/flutter_test.dart';
import 'package:koala/business/features/home/models/job_applicant.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_user_profile_viewmodel.dart';
import 'package:koala/employee/features/home/models/job_detail.dart';
import 'package:koala/employee/features/jobs/models/job_application.dart';

void main() {
  const applicant = JobApplicant(
    id: 'app-1',
    status: ApplicationStatus.applied,
    user: JobCreator(id: 'worker-1', firstName: 'Ayşe', lastName: 'Yılmaz'),
  );

  test('profil extra başvuran kaydını korur', () {
    final target = BUserProfileViewModel.targetOf(applicant);

    expect(target.applicant, applicant);
    expect(target.userId, isNull);
  });

  test('profil extra kullanıcı kimliği ile açılır', () {
    final target = BUserProfileViewModel.targetOf('worker-1');

    expect(target.applicant, isNull);
    expect(target.userId, 'worker-1');
  });

  test('beklenmeyen extra tipi ArgumentError atar', () {
    expect(() => BUserProfileViewModel.targetOf(42), throwsArgumentError);
  });
}
