import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/auth/models/current_user.dart';
import 'package:koala/employee/features/auth/models/education.dart';
import 'package:koala/employee/features/auth/models/experience.dart';
import 'package:koala/employee/features/profile/repositories/availability_repository.dart';
import 'package:koala/employee/features/profile/repositories/user_repository.dart';
import 'package:koala/employee/features/profile/presentation/widgets/education_sheet.dart';
import 'package:koala/employee/features/profile/presentation/widgets/experience_sheet.dart';
import 'package:koala/employee/features/profile/services/education_service.dart';
import 'package:koala/employee/features/profile/services/experience_service.dart';
import 'package:koala/employee/features/settings/repositories/identity_review_repository.dart';
import 'package:koala/product/models/availability.dart';
import 'package:koala/product/utils/command.dart';
import 'package:koala/product/utils/result.dart';

/// Profilin paylaşılan kaynaklardan gösterdiği kısım. Kayıtların eşitliği
/// alan eşitliği: kullanıcı ve müsaitlik sağlayıcısı aynı veride eski nesneyi
/// tutuyor.
typedef _ProfileSnapshot = ({
  CurrentUser? user,
  bool userLoading,
  String? userError,
  Availability? availability,
  bool availabilityLoading,
  String? availabilityError,
});

/// Profil sekmesinin durumu ve eylemleri.
///
/// Sekme kabukta canlı kalıyor; kullanıcı kaydı başka ekranda tazelendiğinde
/// profil yalnız gösterdiği şey değiştiyse yeniden kurulur.
class ProfileViewModel extends ChangeNotifier {
  ProfileViewModel({
    required this._users,
    required this._availability,
    required this._identityReview,
    ExperienceService? experienceService,
    EducationService? educationService,
  }) : _experiences = experienceService ?? ExperienceService(),
       _educations = educationService ?? EducationService() {
    uploadCv = Command1(_users.uploadCv);
    deleteCv = Command0(_users.deleteCv);
    addExperience = Command1(
      (form) => _saveRecord(
        () => _experiences.create(
          title: form.title,
          startDate: form.startDate,
          companyName: form.companyName,
          employmentType: form.employmentType,
          cityName: form.cityName,
          endDate: form.endDate,
          description: form.description,
        ),
        'Deneyim eklendi',
      ),
    );
    updateExperience = Command1(
      (change) => _saveRecord(
        () => _experiences.update(
          experienceId: change.$1.id,
          title: change.$2.title,
          startDate: change.$2.startDate,
          companyName: change.$2.companyName,
          employmentType: change.$2.employmentType,
          cityName: change.$2.cityName,
          endDate: change.$2.endDate,
          description: change.$2.description,
        ),
        'Deneyim güncellendi',
      ),
    );
    deleteExperience = Command1(
      (experience) => _saveRecord(
        () => _experiences.delete(experience.id),
        'Deneyim silindi',
      ),
    );
    addEducation = Command1(
      (form) => _saveRecord(
        () => _educations.create(
          universityId: form.universityId,
          facultyId: form.facultyId,
          departmentId: form.departmentId,
          type: form.type,
          startDate: form.startDate,
          gpa: form.gpa,
          endDate: form.endDate,
        ),
        'Eğitim eklendi',
      ),
    );
    updateEducation = Command1(
      (change) => _saveRecord(
        () => _educations.update(
          educationId: change.$1.id,
          universityId: change.$2.universityId,
          facultyId: change.$2.facultyId,
          departmentId: change.$2.departmentId,
          type: change.$2.type,
          startDate: change.$2.startDate,
          gpa: change.$2.gpa,
          endDate: change.$2.endDate,
        ),
        'Eğitim güncellendi',
      ),
    );
    deleteEducation = Command1(
      (education) =>
          _saveRecord(() => _educations.delete(education.id), 'Eğitim silindi'),
    );

    _snapshot = _read();
    _users.addListener(_onSourceChanged);
    _availability.addListener(_onSourceChanged);
  }

  final UserRepository _users;
  final AvailabilityRepository _availability;
  final IdentityReviewRepository _identityReview;
  final ExperienceService _experiences;
  final EducationService _educations;

  late final Command1<void, String> uploadCv;
  late final Command0<void> deleteCv;

  /// Kayıt komutlarının sonucu ekranda gösterilecek başarı mesajı.
  late final Command1<String, ExperienceFormResult> addExperience;
  late final Command1<String, (Experience, ExperienceFormResult)>
  updateExperience;
  late final Command1<String, Experience> deleteExperience;
  late final Command1<String, EducationFormResult> addEducation;
  late final Command1<String, (Education, EducationFormResult)> updateEducation;
  late final Command1<String, Education> deleteEducation;

  /// Ekran sonuçlarını tek yerden dinlesin diye.
  List<Command<String>> get recordCommands => [
    addExperience,
    updateExperience,
    deleteExperience,
    addEducation,
    updateEducation,
    deleteEducation,
  ];

  late _ProfileSnapshot _snapshot;
  bool _isLoadingUser = false;
  String? _userLoadError;
  bool _isLoadingAvailability = false;
  String? _availabilityError;
  bool _disposed = false;

  CurrentUser? get user => _snapshot.user;

  /// Yalnız kullanıcı yokken anlamlı; eldeki profil tazelenirken gösterge
  /// çizilmez.
  bool get userLoading => _snapshot.userLoading;

  String? get userError => _snapshot.userError;

  Availability? get availability => _snapshot.availability;

  bool get availabilityLoading => _snapshot.availabilityLoading;

  String? get availabilityError => _snapshot.availabilityError;

  /// Kullanıcıyı, müsaitliği ve kimlik incelemesini çeker. İnceleme her
  /// açılışta tazelenir ki personelin kararı rozette görünsün.
  Future<void> load({bool silent = false}) async {
    unawaited(_identityReview.load());
    await _loadUser();
    final user = _users.user;
    if (user != null && !_disposed) {
      await _loadAvailability(user.id, silent: silent);
    }
  }

  /// Elde kayıt varken sessiz tazeleme göstergeyi açmaz.
  Future<void> _loadAvailability(String userId, {bool silent = false}) async {
    _isLoadingAvailability = !silent || _availability.availability == null;
    _availabilityError = null;
    _onSourceChanged();
    final result = await _availability.load(userId);
    if (_disposed) return;
    _isLoadingAvailability = false;
    _availabilityError = result.errorOrNull?.message;
    _onSourceChanged();
  }

  /// Kullanıcının yükleniyor/hata durumu ekranın; depo yalnız veriyi tutar.
  Future<void> _loadUser() async {
    _isLoadingUser = true;
    _userLoadError = null;
    _onSourceChanged();
    final result = await _users.load();
    if (_disposed) return;
    _isLoadingUser = false;
    _userLoadError = result.errorOrNull?.message;
    _onSourceChanged();
  }

  Future<void> refresh() => load(silent: true);

  /// Düzenleme ekranı sağlayıcıyı zaten güncelliyor; dönüşte yalnız sunucuda o
  /// arada değişen yakalanır.
  Future<void> refreshUser() => _loadUser();

  void retryUser() => _loadUser();

  void retryAvailability() {
    final user = _users.user;
    if (user != null) _loadAvailability(user.id);
  }

  /// Eğitim ve deneyim `/users/me`'den okunuyor; her değişiklikten sonra
  /// kullanıcı tazelenir.
  Future<Result<String>> _saveRecord(
    Future<void> Function() call,
    String successMessage,
  ) async {
    final result = await Result.guard(call);
    switch (result) {
      case Ok():
        await _users.load();
        return Result.ok(successMessage);
      case Failure(:final error):
        return Result.failure(error);
    }
  }

  _ProfileSnapshot _read() {
    final user = _users.user;
    return (
      user: user,
      userLoading: user == null && _isLoadingUser,
      userError: user == null ? _userLoadError : null,
      availability: _availability.availability,
      availabilityLoading: _isLoadingAvailability,
      availabilityError: _availabilityError,
    );
  }

  void _onSourceChanged() {
    final next = _read();
    if (next == _snapshot) return;
    _snapshot = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _users.removeListener(_onSourceChanged);
    _availability.removeListener(_onSourceChanged);
    uploadCv.dispose();
    deleteCv.dispose();
    for (final command in recordCommands) {
      command.dispose();
    }
    super.dispose();
  }
}
