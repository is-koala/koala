import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:koala/business/features/home/models/b_pricing_breakdown.dart';
import 'package:koala/business/features/home/models/create_job_request.dart';
import 'package:koala/business/features/home/models/job_template.dart';
import 'package:koala/business/features/home/repositories/b_job_templates_repository.dart';
import 'package:koala/business/features/home/repositories/b_jobs_repository.dart';
import 'package:koala/business/features/home/services/b_payment_service.dart';
import 'package:koala/business/features/transport/models/transport_plan_draft.dart';
import 'package:koala/employee/features/home/models/job.dart';
import 'package:koala/employee/features/home/models/job_detail.dart';
import 'package:koala/employee/features/home/repositories/job_category_repository.dart';
import 'package:koala/employee/features/profile/repositories/user_repository.dart';
import 'package:koala/product/features/transport/services/transport_service.dart';
import 'package:koala/product/models/confirmed_address.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:provider/provider.dart';

/// Formun metin alanları; ekranın kontrolcülerinden okunur.
typedef CreateJobForm = ({
  String title,
  String description,
  String price,
  String sector,
  String position,
  String duties,
  String dressCode,
  String minAge,
  String maxAge,
});

/// Yayınlamanın sonucu: [error] doluysa ilan açılmadı; değilse [jobId] açılan
/// ilan, [transportError] ulaşım planı yazılamadıysa sunucunun mesajı.
typedef CreateJobOutcome = ({
  String? error,
  String? jobId,
  String? transportError,
});

/// Şablon seçicinin listesi; boşsa ya da düştüyse [notice] söylenecek cümle.
typedef TemplateChoices = ({
  List<JobTemplate> templates,
  String? notice,
  bool isError,
});

/// Rotadaki [BCreateViewModel]; paylaşılan sağlayıcılar üstteki ağaçtan.
BCreateViewModel bCreateViewModel(
  BuildContext context, {
  BPaymentService? paymentService,
  TransportService? transportService,
  ConfirmedAddress? initialAddress,
  TransportPlanDraft? initialTransport,
}) {
  return BCreateViewModel(
    users: context.read<UserRepository>(),
    categories: context.read<JobCategoryRepository>(),
    jobs: context.read<BJobsRepository>(),
    templates: context.read<BJobTemplatesRepository>(),
    paymentService: paymentService,
    transportService: transportService,
    initialAddress: initialAddress,
    initialTransport: initialTransport,
  );
}

/// İlan oluşturma formu. Seçimler, fiyat dökümü ve yayınlama burada; metin
/// alanları ekranın kontrolcülerinde.
class BCreateViewModel extends ChangeNotifier {
  BCreateViewModel({
    required this._users,
    required this._categories,
    required this._jobs,
    required this._templates,
    BPaymentService? paymentService,
    TransportService? transportService,
    ConfirmedAddress? initialAddress,
    TransportPlanDraft? initialTransport,
  }) : _paymentService = paymentService ?? BPaymentService(),
       _transportService = transportService ?? TransportService(),
       _address = initialAddress,
       _transport = initialTransport {
    _users.addListener(notifyListeners);
    _categories.addListener(notifyListeners);
  }

  /// Alt sınır backend'in `@Min(1)`'inden sıkı; üst sınır üç haneyi engelliyor.
  static const int minAllowedAge = 15;
  static const int maxAllowedAge = 99;

  static const Duration defaultShiftDuration = Duration(hours: 8);

  /// Art arda gelen odak/değer olayları tek fiyat isteği olsun.
  static const Duration pricingDebounce = Duration(milliseconds: 350);

  final UserRepository _users;
  final JobCategoryRepository _categories;
  final BJobsRepository _jobs;
  final BJobTemplatesRepository _templates;
  final BPaymentService _paymentService;
  final TransportService _transportService;

  bool _disposed = false;

  ConfirmedAddress? get address => _address;
  ConfirmedAddress? _address;

  /// Ulaşım taslağı (#197); ilan açıldıktan **sonra** ilanın kimliğiyle ayrıca
  /// yazılıyor.
  TransportPlanDraft? get transport => _transport;
  TransportPlanDraft? _transport;

  JobCategory? get selectedCategory => _selectedCategory;
  JobCategory? _selectedCategory;

  JobType get selectedType => _selectedType;
  JobType _selectedType = JobType.oneTime;

  SalaryType get selectedSalaryType => _selectedSalaryType;
  SalaryType _selectedSalaryType = SalaryType.daily;

  bool get experienceRequired => _experienceRequired;
  bool _experienceRequired = false;

  /// Kullanıcının sigorta tercihi. İsteğe giden [insuranceRequired]; ayrı
  /// tutuluyor ki kilit kalkınca tercih geri gelsin.
  bool get insurancePreference => _insurancePreference;
  bool _insurancePreference = false;

  /// "Adresi gizle"; varsayılan kapalı, yani tam konum açık. Bireysel ilanda
  /// isteğe girmiyor.
  bool get hideAddress => _hideAddress;
  bool _hideAddress = false;

  DateTime? get startDateTime => _startDateTime;
  DateTime? _startDateTime;

  DateTime? get endDateTime => _endDateTime;
  DateTime? _endDateTime;

  bool get isSubmitting => _isSubmitting;
  bool _isSubmitting = false;

  BPricingBreakdown? get pricingBreakdown => _pricingBreakdown;
  BPricingBreakdown? _pricingBreakdown;

  bool get isLoadingPricing => _isLoadingPricing;
  bool _isLoadingPricing = false;

  bool get pricingUnavailable => _pricingUnavailable;
  bool _pricingUnavailable = false;

  Timer? _pricingTimer;
  int _pricingGeneration = 0;

  String? get appliedTemplateName => _appliedTemplateName;
  String? _appliedTemplateName;

  bool get isLoadingTemplates => _isLoadingTemplates;
  bool _isLoadingTemplates = false;

  /// Kategoriler ve `/users/me`; ilanın kurumsal mı bireysel mi olduğunu
  /// kullanıcı belirliyor.
  void start() {
    unawaited(_loadCategories());
    unawaited(_users.ensure());
  }

  /// Onaylı şirket üyeliği varsa ilan kurumsal; kullanıcı seçmiyor ama
  /// görmeli.
  String? get companyName => _users.user?.activeCompany?.companyName;

  String? get categoriesError => _categoriesError;
  String? _categoriesError;

  /// Sunucuda kategori tanımlı değil; hata değil ama seçici yerine açıklama
  /// gerekir.
  bool get categoriesEmpty =>
      _categories.hasLoaded && _categories.categories.isEmpty;

  bool get hasCategories => _categories.categories.isNotEmpty;

  bool get categoriesLoading => _categoriesLoading;
  bool _categoriesLoading = false;

  Future<void> reloadCategories() => _loadCategories(force: true);

  Future<void> _loadCategories({bool force = false}) async {
    if (_categoriesLoading) return;
    _set(() {
      _categoriesLoading = true;
      _categoriesError = null;
    });
    final result = await _categories.load(force: force);
    _set(() {
      _categoriesLoading = false;
      _categoriesError = result.errorOrNull?.message;
    });
  }

  /// Bireysel ilanda sunucu sigortayı `false` yazıyor ve sigortalı kategoriyi
  /// kabul etmiyor.
  bool get isCompanyJob => _users.user?.activeCompany != null;

  /// Sigorta anahtarı kilitli mi. Değer **türetiliyor, saklanmıyor**: elle
  /// güncellenen alan kategoriyi değiştiren bir yolda unutulup kuralı sessizce
  /// düşürmüştü (#24).
  bool get insuranceLocked =>
      _selectedCategory?.requiresInsurance == true && isCompanyJob;

  bool get insuranceRequired => insuranceLocked || _insurancePreference;

  /// Bireysel işverende sigorta zorunlu kategoriler eleniyor; sunucu onları
  /// `400` ile reddediyor.
  List<JobCategory> get selectableCategories {
    final categories = _categories.categories;
    if (isCompanyJob) return categories;
    return categories.where((category) => !category.requiresInsurance).toList();
  }

  /// Bireysel ilan açan işverenin kimliği doğrulanmış mı. Şirket ilanında
  /// gerekmiyor: ödemede alıcı kimliği şirketin VKN'si; bireyselde TCKN ve o
  /// yalnız doğrulamayla doluyor.
  bool get needsIdentityVerification =>
      !isCompanyJob && _users.user?.identityVerified != true;

  /// Doğrulamadan dönünce uyarı kutusu kalksın diye.
  Future<void> refreshUser() => _users.load();

  void selectCategory(JobCategory category) =>
      _set(() => _selectedCategory = category);

  void selectType(JobType type) => _set(() => _selectedType = type);

  void selectSalaryType(SalaryType type) =>
      _set(() => _selectedSalaryType = type);

  void setExperienceRequired(bool value) =>
      _set(() => _experienceRequired = value);

  void setInsurancePreference(bool value) =>
      _set(() => _insurancePreference = value);

  void setHideAddress(bool value) => _set(() => _hideAddress = value);

  void setAddress(ConfirmedAddress address) => _set(() => _address = address);

  void setTransport(TransportPlanDraft? draft) =>
      _set(() => _transport = draft);

  /// Bitiş başlangıçtan önce kaldıysa bir vardiya kadar ileri alınır.
  void setStart(DateTime start) {
    _set(() {
      _startDateTime = start;
      final end = _endDateTime;
      if (end == null || !end.isAfter(start)) {
        _endDateTime = start.add(defaultShiftDuration);
      }
    });
  }

  void setEnd(DateTime end) => _set(() => _endDateTime = end);

  // --------------------------------------------------------------- Şablon

  /// Liste bir kez çekilir; boşken şablonun ilan detayından çıkarıldığı
  /// söylenir. Meşgulse `null`.
  Future<TemplateChoices?> loadTemplates() async {
    if (_isLoadingTemplates) return null;
    _set(() => _isLoadingTemplates = true);
    final result = await _templates.load();
    _set(() => _isLoadingTemplates = false);

    final error = result.errorOrNull?.message;
    if (error != null) {
      return (templates: const <JobTemplate>[], notice: error, isError: true);
    }
    if (_templates.templates.isEmpty) {
      return (
        templates: const <JobTemplate>[],
        notice:
            'Henüz şablonunuz yok. Yayınladığınız bir ilanın detayından '
            '"Şablon olarak kaydet" ile oluşturabilirsiniz.',
        isError: false,
      );
    }
    return (templates: _templates.templates, notice: null, isError: false);
  }

  /// Şablonun seçimlerini yazar; metinleri ekran doldurur. **Adres ve tarih
  /// değişmez.** Kategori ve sigortaya [JobTemplate.applyFor] karar verir;
  /// düşen alan varsa söylenecek cümle döner.
  String? applyTemplate(JobTemplate template) {
    final applied = template.applyFor(isCompanyJob: isCompanyJob);
    _set(() {
      _selectedCategory = applied.category;
      _selectedType = template.type;
      _selectedSalaryType = template.salaryType;
      _experienceRequired = template.experienceRequired;
      _insurancePreference = applied.insuranceRequired;
      _appliedTemplateName = template.templateName;
    });
    return applied.warning;
  }

  /// Tam sayıda ondalık gösterme (`1500.0` → `1500`); küsurat olduğu gibi
  /// kalır.
  static String salaryText(double? salary) {
    if (salary == null) return '';
    if (salary == salary.roundToDouble()) return salary.toStringAsFixed(0);
    return '$salary';
  }

  // ----------------------------------------------------------------- Fiyat

  /// Ücret yazılırken eski döküm düşer; yeni teklif alan bırakılınca istenir.
  void onPriceEdited() {
    _pricingGeneration++;
    _pricingTimer?.cancel();
    if (_pricingBreakdown == null && !_pricingUnavailable) return;
    _set(() {
      _pricingBreakdown = null;
      _pricingUnavailable = false;
    });
  }

  void schedulePricingQuote(String priceText) {
    _pricingTimer?.cancel();
    final workerPayout = normalizedWorkerPayout(priceText);
    if (workerPayout == null) {
      if (_pricingBreakdown != null || _pricingUnavailable) {
        _set(() {
          _pricingBreakdown = null;
          _pricingUnavailable = false;
        });
      }
      return;
    }

    final generation = ++_pricingGeneration;
    _pricingTimer = Timer(pricingDebounce, () {
      unawaited(_loadPricing(workerPayout, generation));
    });
  }

  /// En az 1 olan ondalıklı sayı; virgül noktaya çevrilir.
  static String? normalizedWorkerPayout(String text) {
    final value = text.trim().replaceAll(',', '.');
    final match = RegExp(r'^(\d+)(?:\.\d+)?$').firstMatch(value);
    if (match == null) return null;

    final wholePart = match.group(1)!;
    final isAtLeastOne = wholePart.contains(RegExp(r'[1-9]'));
    return isAtLeastOne ? value : null;
  }

  Future<void> _loadPricing(String workerPayout, int generation) async {
    bool isCurrent() => !_disposed && generation == _pricingGeneration;
    if (!isCurrent()) return;
    _set(() {
      _isLoadingPricing = true;
      _pricingUnavailable = false;
    });

    try {
      final breakdown = await _paymentService.quote(workerPayout);
      if (isCurrent()) _set(() => _pricingBreakdown = breakdown);
    } on ApiException {
      if (!isCurrent()) return;
      _set(() {
        _pricingBreakdown = null;
        _pricingUnavailable = true;
      });
    } finally {
      if (isCurrent()) _set(() => _isLoadingPricing = false);
    }
  }

  // -------------------------------------------------------------- Yayınlama

  /// Doğrulayıp ilanı açar; ardından ulaşım taslağını yazar. Sunucunun reddi
  /// tek alan adı döndürüyor, eksikleri Türkçe ve sırayla söylemek daha
  /// anlaşılır. Meşgulse `null`.
  Future<CreateJobOutcome?> createJob(CreateJobForm form) async {
    if (_isSubmitting) return null;

    final (request, error) = buildRequest(form);
    if (request == null) {
      return (error: error, jobId: null, transportError: null);
    }

    _set(() => _isSubmitting = true);
    final result = await _jobs.createJobPost(
      request,
      companyId: _users.user?.activeCompany?.companyId,
    );
    final created = result.valueOrNull;
    if (created == null) {
      _set(() => _isSubmitting = false);
      return (
        error: result.errorOrNull?.message ?? 'İlan oluşturulamadı',
        jobId: null,
        transportError: null,
      );
    }

    final transportError = await _saveTransport(created);
    _set(() => _isSubmitting = false);
    return (error: null, jobId: created.id, transportError: transportError);
  }

  /// Boş taslak yazılmaz. Yazım düşerse ilan yine açıktır; başarı kutusu bunu
  /// söyler.
  Future<String?> _saveTransport(JobDetail created) async {
    final draft = _transport;
    if (draft == null || draft.isBlank) return null;

    try {
      await _transportService.savePlan(created.id, draft.toWrite());
      return null;
    } on ApiException catch (error) {
      return error.message;
    }
  }

  /// İstek ya da eksikse söylenecek cümle.
  (CreateJobRequest?, String?) buildRequest(CreateJobForm form) {
    (CreateJobRequest?, String?) warn(String message) => (null, message);

    final title = form.title.trim();
    if (title.isEmpty) return warn('İlan başlığı zorunlu');

    final category = _selectedCategory;
    if (category == null) return warn('Bir kategori seçin');
    // Seçici zaten elemiş olmalı; `400` yerine anlaşılır mesaj.
    if (category.requiresInsurance && !isCompanyJob) {
      return warn('Bu kategoride ilan yalnızca şirket adına açılabilir');
    }
    // Son savunma: kural kategoriden türetildiği için normalde buraya düşülmez.
    if (category.requiresInsurance && !insuranceRequired) {
      return warn('Bu kategoride sigortalı çalışma zorunlu');
    }

    final position = form.position.trim();
    if (position.isEmpty) return warn('Pozisyon zorunlu');

    final description = form.description.trim();
    if (description.isEmpty) return warn('Açıklama zorunlu');

    final salary = normalizedWorkerPayout(form.price);
    if (salary == null) return warn('Geçerli bir ücret girin');

    final start = _startDateTime;
    final end = _endDateTime;
    if (start == null) return warn('Başlangıç tarihini seçin');
    if (end == null) return warn('Bitiş tarihini seçin');
    if (!end.isAfter(start)) return warn('Bitiş, başlangıçtan sonra olmalı');

    final minAge = int.tryParse(form.minAge.trim());
    final maxAge = int.tryParse(form.maxAge.trim());
    if (minAge == null || maxAge == null) return warn('Yaş aralığını girin');
    if (minAge < minAllowedAge || maxAge > maxAllowedAge) {
      return warn('Yaş $minAllowedAge ile $maxAllowedAge arasında olmalı');
    }
    if (maxAge < minAge) {
      return warn('Üst yaş sınırı alt sınırdan küçük olamaz');
    }

    final address = _address;
    if (address == null) return warn('İlan adresini haritadan seçin');

    return (
      CreateJobRequest(
        categoryId: category.id,
        title: title,
        description: description,
        position: position,
        sector: _trimmedOrNull(form.sector),
        duties: _trimmedOrNull(form.duties),
        dressCode: _trimmedOrNull(form.dressCode),
        type: _selectedType,
        salaryType: _selectedSalaryType,
        salary: salary,
        startDateTime: start,
        endDateTime: end,
        minAge: minAge,
        maxAge: maxAge,
        experienceRequired: _experienceRequired,
        insuranceRequired: insuranceRequired,
        addressPublic: !_hideAddress,
        address: address.toWrite(),
      ),
      null,
    );
  }

  /// Sunucu boş metni de değer sayıyor; hiç gönderilmemeli.
  static String? _trimmedOrNull(String text) {
    final value = text.trim();
    return value.isEmpty ? null : value;
  }

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _pricingTimer?.cancel();
    _users.removeListener(notifyListeners);
    _categories.removeListener(notifyListeners);
    super.dispose();
  }
}
