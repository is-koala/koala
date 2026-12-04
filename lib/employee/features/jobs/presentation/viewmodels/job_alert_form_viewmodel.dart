import 'package:material_ui/material_ui.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/employee/features/home/models/job.dart';
import 'package:koala/employee/features/home/repositories/job_category_repository.dart';
import 'package:koala/employee/features/jobs/models/job_alert.dart';
import 'package:koala/employee/features/jobs/repositories/job_alerts_repository.dart';
import 'package:koala/product/models/reference_location.dart';
import 'package:koala/product/services/reference_location_service.dart';

/// İş alarmı formunun seçimleri ve kaydı. Metin alanları ekranda; kayıt
/// sırasında [submit]'e geçer.
class JobAlertFormViewModel extends ChangeNotifier {
  JobAlertFormViewModel({
    required this.alert,
    required this._alerts,
    required this._categories,
    ReferenceLocationService? locationService,
  }) : _locationService = locationService ?? ReferenceLocationService(),
       _selectedCategory = alert?.category,
       _selectedType = alert?.type,
       _isActive = alert?.isActive ?? true {
    _categories.addListener(notifyListeners);
  }

  /// Düzenlenen alarm; yeni alarmda `null`.
  final JobAlert? alert;
  final JobAlertsRepository _alerts;
  final JobCategoryRepository _categories;
  final ReferenceLocationService _locationService;

  JobCategory? _selectedCategory;
  ReferenceLocation? _selectedCity;
  ReferenceLocation? _selectedDistrict;
  JobType? _selectedType;
  List<ReferenceLocation> _cities = const [];
  List<ReferenceLocation> _districts = const [];
  bool _isActive;
  bool _isLoadingLocations = true;
  bool _isLoadingDistricts = false;
  bool _isSaving = false;

  /// İl değişince alarmın eski il/ilçesi artık geçerli değil.
  bool _cityWasChanged = false;
  String? _errorMessage;
  bool _disposed = false;

  List<JobCategory> get categories => _categories.categories;

  /// Liste henüz gelmediyse ya da kategori kalktıysa `null`.
  JobCategory? get selectedCategory =>
      categories.contains(_selectedCategory) ? _selectedCategory : null;

  ReferenceLocation? get selectedCity => _selectedCity;

  ReferenceLocation? get selectedDistrict => _selectedDistrict;

  JobType? get selectedType => _selectedType;

  List<ReferenceLocation> get cities => _cities;

  List<ReferenceLocation> get districts => _districts;

  bool get isActive => _isActive;

  bool get isLoadingLocations => _isLoadingLocations;

  bool get isLoadingDistricts => _isLoadingDistricts;

  bool get isSaving => _isSaving;

  String? get errorMessage => _errorMessage;

  void load() {
    _categories.load();
    loadLocations();
  }

  void selectCategory(JobCategory? category) =>
      _set(() => _selectedCategory = category);

  void selectDistrict(ReferenceLocation? district) =>
      _set(() => _selectedDistrict = district);

  void selectType(JobType? type) => _set(() => _selectedType = type);

  void setActive(bool value) => _set(() => _isActive = value);

  Future<void> loadLocations() async {
    _set(() {
      _isLoadingLocations = true;
      _errorMessage = null;
    });
    try {
      final countries = await _locationService.fetchCountries();
      final turkey = countries
          .where((country) => country.code == 'TR')
          .firstOrNull;
      if (turkey == null) {
        throw StateError('Türkiye referans kaydı bulunamadı.');
      }

      final loadedCities = await _locationService.fetchCities(turkey.id);
      final existingCity = loadedCities
          .where((city) => city.name == alert?.cityName)
          .firstOrNull;
      if (_disposed) return;
      _set(() {
        _cities = loadedCities;
        _selectedCity = existingCity;
      });
      if (existingCity != null) await _loadDistricts(existingCity);
    } catch (_) {
      _set(() => _errorMessage = 'İl ve ilçe listeleri alınamadı.');
    } finally {
      _set(() => _isLoadingLocations = false);
    }
  }

  Future<void> selectCity(ReferenceLocation? city) async {
    _set(() {
      _cityWasChanged = true;
      _selectedCity = city;
      _selectedDistrict = null;
      _districts = const [];
    });
    if (city != null) await _loadDistricts(city);
  }

  Future<void> _loadDistricts(ReferenceLocation city) async {
    _set(() => _isLoadingDistricts = true);
    try {
      final loaded = await _locationService.fetchDistricts(city.id);
      final existingDistrictName = _cityWasChanged ? null : alert?.districtName;
      final existingDistrict = loaded
          .where((district) => district.name == existingDistrictName)
          .firstOrNull;
      _set(() {
        _districts = loaded;
        _selectedDistrict = existingDistrict;
      });
    } catch (_) {
      _set(() => _errorMessage = 'İlçe listesi alınamadı.');
    } finally {
      _set(() => _isLoadingDistricts = false);
    }
  }

  /// Kaydedildiyse `true`; değilse [errorMessage] dolar.
  Future<bool> submit({
    required String name,
    required String salaryText,
  }) async {
    final normalizedSalary = salaryText.trim().replaceAll(',', '.');
    final parsedSalary = normalizedSalary.isEmpty
        ? null
        : double.tryParse(normalizedSalary);
    if (normalizedSalary.isNotEmpty && parsedSalary == null) {
      _set(() => _errorMessage = 'Asgari ücret geçerli bir sayı olmalıdır.');
      return false;
    }
    final draft = JobAlertDraft(
      name: name,
      category: _selectedCategory,
      cityName:
          _selectedCity?.name ?? (_cityWasChanged ? null : alert?.cityName),
      districtName:
          _selectedDistrict?.name ??
          (_cityWasChanged ? null : alert?.districtName),
      minimumSalary: parsedSalary,
      type: _selectedType,
      isActive: _isActive,
    );

    _set(() {
      _isSaving = true;
      _errorMessage = null;
    });
    final existing = alert;
    final result = existing == null
        ? await _alerts.create(draft)
        : await _alerts.update(existing.id, draft);
    _set(() {
      _isSaving = false;
      _errorMessage = result.errorOrNull?.message;
    });
    return result is Ok;
  }

  /// Tam sayı tutarlar ondalıksız yazılır.
  static String formatSalary(double? value) {
    if (value == null) return '';
    return value == value.truncateToDouble()
        ? value.toStringAsFixed(0)
        : value.toString();
  }

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _categories.removeListener(notifyListeners);
    super.dispose();
  }
}
