import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:koala/product/constants/app_assets.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_map.dart';
import 'package:koala/product/constants/app_map_style.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/models/canonical_address.dart';
import 'package:koala/product/models/confirmed_address.dart';
import 'package:koala/product/models/reference_location.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/viewmodels/map_first_address_viewmodel.dart';
import 'package:koala/product/services/maps_availability.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/form_page_body.dart';
import 'package:koala/product/widgets/empty_state.dart';
import 'package:koala/product/widgets/my_button.dart';
import 'package:koala/product/widgets/map_overlay.dart';
import 'package:koala/product/widgets/my_textfield.dart';
import 'package:koala/product/widgets/option_sheet.dart';
import 'package:koala/product/utils/result.dart';

/// Harita-öncelikli adres ekranı (ADR-0007): tam ekran harita, sabit pin, altta
/// kayan kart. Pin durunca ters geokod alanları doldurur; kullanıcı
/// daire/kat/tarif ekleyip kaydeder.
///
/// Sonuç [ConfirmedAddress] olarak döner. Kayıt eylemi
/// [MapFirstAddressViewModel]'da; hata verirse ekran kapanmaz. Konum izni zaten
/// verilmişse harita cihaza açılır; izin diyaloğu yalnız "Konumumu kullan"da.
class MapFirstAddressPage extends StatefulWidget {
  const MapFirstAddressPage({
    super.key,
    this.title = 'Adres',
    required this.viewModel,
  });

  final String title;

  final MapFirstAddressViewModel viewModel;

  @override
  State<MapFirstAddressPage> createState() => _MapFirstAddressPageState();
}

class _MapFirstAddressPageState extends State<MapFirstAddressPage> {
  /// Açılışta arama, durum satırı ve ilk alanlar görünür; pin üst yarıda.
  static const double _sheetInitialSize = 0.42;

  static const double _sheetMinSize = 0.18;

  /// Klavye açıkken de kaydet düğmesine kaydırılarak ulaşılsın.
  static const double _sheetMaxSize = 0.92;

  static const Duration _sheetAnimation = Duration(milliseconds: 250);

  static const Duration _cameraAnimation = Duration(milliseconds: 400);

  MapFirstAddressViewModel get controller => widget.viewModel;

  /// Haritasız derlemede (#172) `GoogleMap` hiç kurulmaz; iOS'ta kurulduğu anda
  /// çöküyor.
  late final bool mapsAvailable = MapsAvailability.of(context).isAvailable;

  /// Açılış karesi; sonraki hareketler animasyonla.
  late final CameraPosition initialCamera;
  final DraggableScrollableController sheetController =
      DraggableScrollableController();
  final FocusNode searchFocus = FocusNode();
  GoogleMapController? _mapController;

  @override
  void initState() {
    super.initState();
    initialCamera = CameraPosition(
      target: controller.initialCameraTarget,
      zoom: controller.pin != null ? AppMap.streetZoom : AppMap.initialZoom,
    );
    controller.addListener(_onControllerChanged);
    if (mapsAvailable) {
      controller.locateOnOpen();
    } else {
      controller.openWithoutMap();
    }
  }

  @override
  void dispose() {
    controller.removeListener(_onControllerChanged);
    searchFocus.dispose();
    sheetController.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    setState(() {});
    _followPendingCamera();
  }

  /// Bir alan odaklanınca kart açılır; küçülmeyen `Scaffold`'da odaklı alanı
  /// klavyenin üstünde tutmanın tek yolu bu.
  void onCardFocusChanged(bool hasFocus) {
    if (hasFocus) expandSheet();
  }

  Future<void> expandSheet() async {
    if (!sheetController.isAttached) return;
    await sheetController.animateTo(
      _sheetMaxSize,
      duration: _sheetAnimation,
      curve: Curves.easeOut,
    );
  }

  /// Bekleyen kamera hareketini uygular; harita kurulmadıysa `onMapCreated`
  /// yeniden çağırır.
  void _followPendingCamera() {
    final mapController = _mapController;
    if (mapController == null || controller.pendingCameraTarget == null) return;
    final target = controller.takePendingCameraTarget()!;
    mapController.animateCamera(
      CameraUpdate.newLatLngZoom(target, AppMap.streetZoom),
      duration: _cameraAnimation,
    );
  }

  void onMapCreated(GoogleMapController mapController) {
    _mapController = mapController;
    _followPendingCamera();
  }

  Future<void> useMyLocation() async {
    final message = await controller.useMyLocation();
    if (message != null && mounted) AppToast.info(context, message);
  }

  Future<void> selectSuggestion(AddressSuggestion suggestion) async {
    searchFocus.unfocus();
    await controller.selectSuggestion(suggestion);
  }

  Future<void> pickCity() async {
    if (controller.country == null) {
      final countries = await _loadOptions(controller.countryOptions);
      if (countries == null || !mounted) return;
      if (countries.length == 1) {
        controller.selectCountry(countries.single);
      } else {
        final country = await OptionSheet.show<ReferenceLocation>(
          context,
          title: 'Ülke',
          options: countries,
          selected: controller.country,
          labelOf: (option) => option.name,
        );
        if (country == null || !mounted) return;
        controller.selectCountry(country);
      }
    }

    final cities = await _loadOptions(controller.cityOptions);
    if (cities == null || !mounted) return;
    final city = await OptionSheet.show<ReferenceLocation>(
      context,
      title: 'İl',
      options: cities,
      selected: controller.city,
      labelOf: (option) => option.name,
    );
    if (city != null) controller.selectCity(city);
  }

  Future<void> pickDistrict() async {
    if (controller.city == null) {
      AppToast.info(context, 'Önce il seçin');
      return;
    }
    final districts = await _loadOptions(controller.districtOptions);
    if (districts == null || !mounted) return;
    final district = await OptionSheet.show<ReferenceLocation>(
      context,
      title: 'İlçe',
      options: districts,
      selected: controller.district,
      labelOf: (option) => option.name,
    );
    if (district != null) controller.selectDistrict(district);
  }

  /// Sunucu düşerse toast gösterip `null` döner.
  Future<List<ReferenceLocation>?> _loadOptions(
    Future<List<ReferenceLocation>> Function() load,
  ) async {
    try {
      return await load();
    } on ApiException catch (error) {
      if (mounted) AppToast.error(context, error.message);
      return null;
    }
  }

  /// Eksik alan varsa kartı açıp hataları gösterir; geçerliyse kaydeder ve
  /// döner.
  Future<void> save() async {
    if (controller.isSaving) return;
    FocusScope.of(context).unfocus();

    final address = controller.submit();
    if (address == null) {
      await expandSheet();
      return;
    }

    final result = await controller.persist(address);
    if (!mounted) return;

    switch (result) {
      case Ok():
        context.pop(address);
      case Failure(:final error):
        AppToast.error(context, error.message);
    }
  }

  /// Ucu kamera hedefine denk gelsin diye boyu kadar yukarıda.
  static const double _pinSize = AppSizes.mapPin;

  static const double _sheetShadowBlur = 16;

  static const double _providerLogoSize = 16;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      // Klavye haritayı yeniden ölçtürmesin; kart kendi payını büyütüyor.
      resizeToAvoidBottomInset: false,
      body: LayoutBuilder(
        builder: (context, constraints) {
          // Kartın en kapalı boyu kadar alt pay: kart kapanınca pin görünen
          // haritanın ortasında, Google logosu kartın hemen üstünde kalıyor;
          // açılış boyunda da pin kartın üstünde. Pay kartla birlikte
          // değişmiyor: değişince kamera hedefi kayar ve pin elle sürüklenmiş
          // sayılır.
          final mapInset = constraints.maxHeight * _sheetMinSize;
          return Stack(
            children: [
              Positioned.fill(
                child: mapsAvailable ? _map(mapInset) : _mapPlaceholder(),
              ),
              if (mapsAvailable) _centerPin(mapInset),
              Positioned(top: 0, left: 0, right: 0, child: _topBar()),
              Positioned.fill(child: _card()),
            ],
          );
        },
      ),
    );
  }

  /// Harita anahtarı olmayan derlemede haritanın yerini tutan zemin (#172).
  Widget _mapPlaceholder() {
    return ColoredBox(
      key: const ValueKey('map-unavailable'),
      color: context.tileColor,
      child: const EmptyState(
        icon: AppIcons.location,
        title: 'Harita bu derlemede kullanılamıyor',
        description:
            'Adresinizi arayarak ya da il/ilçe seçip alanları doldurarak '
            'girebilirsiniz.',
      ),
    );
  }

  Widget _map(double bottomInset) {
    return GoogleMap(
      initialCameraPosition: initialCamera,
      // Kamera hedefi pay düşülmüş alanın merkezi; pin de oraya çiziliyor.
      padding: EdgeInsets.only(bottom: bottomInset),
      style: AppMapStyle.of(context),
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      myLocationEnabled: controller.locationGranted,
      myLocationButtonEnabled: false,
      cameraTargetBounds: CameraTargetBounds(AppMap.istanbulBounds),
      minMaxZoomPreference: const MinMaxZoomPreference(10, 20),
      onMapCreated: onMapCreated,
      onCameraMove: (position) => controller.cameraMoved(position.target),
      onCameraIdle: controller.cameraIdle,
    );
  }

  Widget _centerPin(double bottomInset) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      bottom: bottomInset,
      child: IgnorePointer(
        child: Center(
          // İkonun ucu merkezde dursun diye ikon boyu kadar yukarıda.
          child: Padding(
            padding: const EdgeInsets.only(bottom: _pinSize),
            child: AppIcon(
              AppIcons.location,
              size: _pinSize,
              color: AppColors.primaryColor,
              filled: true,
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: AppPadding.primaryAll,
        child: Row(
          children: [
            MapOverlayButton(
              icon: AppIcons.arrowLeft,
              tooltip: 'Geri',
              onPressed: () => context.pop(),
            ),
            Expanded(child: Center(child: MapOverlayLabel(widget.title))),
            MapOverlayButton(
              icon: AppIcons.myLocation,
              tooltip: 'Konumumu kullan',
              onPressed: controller.locating ? null : useMyLocation,
              isLoading: controller.locating,
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------- Kart

  Widget _card() {
    return DraggableScrollableSheet(
      controller: sheetController,
      initialChildSize: _sheetInitialSize,
      minChildSize: _sheetMinSize,
      maxChildSize: _sheetMaxSize,
      snap: true,
      snapSizes: const [_sheetInitialSize, _sheetMaxSize],
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: context.backgroundColor,
            borderRadius: AppRadius.sheetTop,
            boxShadow: [
              BoxShadow(
                color: AppColors.navShadow,
                blurRadius: _sheetShadowBlur,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          // Tembel liste değil: odaklanma ve kaydırma tek ağaçta çalışsın.
          child: FormPageBody(
            controller: scrollController,
            padding: AppPadding.sheet.copyWith(
              bottom: AppPadding.sheet.bottom + context.padding.bottom,
            ),
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onFocusChange: onCardFocusChanged,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _handle(),
                  const SizedBox(height: AppSizes.spaceMedium),
                  _searchSection(),
                  const SizedBox(height: AppSizes.spaceMedium),
                  ..._pinStatus(),
                  _sectionLabel('Adres bilgileri'),
                  const SizedBox(height: AppSizes.space),
                  ..._fields(),
                  const SizedBox(height: AppSizes.spaceLarge),
                  ..._saveSection(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _handle() {
    return Center(
      child: Container(
        width: AppSizes.sheetHandleWidth,
        height: AppSizes.sheetHandleHeight,
        decoration: BoxDecoration(
          color: context.dividerColor,
          borderRadius: AppRadius.stadiumCircular,
        ),
      ),
    );
  }

  Widget _sectionLabel(String title) =>
      Text(title, style: context.textTheme.titleMedium);

  /// "Adresi kaydet". Hizmet alanı dışındaki pinde kapalı (sunucu reddederdi);
  /// gerekçe hem metin hem [MyButton.semanticHint] olarak duruyor.
  List<Widget> _saveSection() {
    final blockedReason = controller.saveBlockedReason;
    return [
      MyButton(
        key: const ValueKey('address-save'),
        onPressed: blockedReason == null ? save : null,
        title: 'Adresi kaydet',
        isLoading: controller.isSaving,
        semanticHint: blockedReason,
      ),
      if (blockedReason != null) ...[
        const SizedBox(height: AppSizes.spaceSmall),
        Padding(
          padding: AppPadding.horizontalSmall,
          child: Text(
            blockedReason,
            key: const ValueKey('address-save-blocked-reason'),
            textAlign: TextAlign.center,
            style: context.textTheme.bodySmall?.copyWith(
              color: context.textSecondary,
            ),
          ),
        ),
      ],
    ];
  }

  // ------------------------------------------------------------------ Arama

  Widget _searchSection() {
    final search = controller.autocomplete;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MyTextfield(
          labelText: 'Adres ara (mahalle, cadde, bina)',
          controller: controller.searchText,
          focusNode: searchFocus,
          keyboardType: TextInputType.streetAddress,
          onChanged: search.queryChanged,
          showSuffixIcon: true,
          suffixIcon: Padding(
            padding: AppPadding.primaryRight,
            child: AppIcon(
              AppIcons.search,
              size: AppSizes.iconMedium,
              color: context.textTertiary,
            ),
          ),
        ),
        if (search.searching || search.resolving) ...[
          const SizedBox(height: AppSizes.spaceSmall),
          const LinearProgressIndicator(),
        ],
        if (search.errorMessage != null) ...[
          const SizedBox(height: AppSizes.spaceSmall),
          _strip(
            mapsAvailable
                ? '${search.errorMessage} Haritada pini bırakıp alanları elle '
                      'doldurmaya devam edebilirsiniz.'
                : '${search.errorMessage} Alanları elle doldurmaya devam '
                      'edebilirsiniz.',
            actionLabel: 'Tekrar dene',
            onAction: () => search.retry(controller.searchText.text),
          ),
        ],
        if (search.suggestions.isNotEmpty) ...[
          const SizedBox(height: AppSizes.spaceSmall),
          _suggestionList(search.suggestions, enabled: !search.resolving),
        ],
      ],
    );
  }

  Widget _suggestionList(
    List<AddressSuggestion> suggestions, {
    required bool enabled,
  }) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: context.dividerColor),
        borderRadius: AppRadius.innerCircular,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final suggestion in suggestions)
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: enabled ? () => selectSuggestion(suggestion) : null,
                child: Padding(
                  padding: AppPadding.infoTile,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        suggestion.mainText,
                        style: context.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (suggestion.secondaryText.isNotEmpty) ...[
                        const SizedBox(height: AppSizes.smallGap),
                        Text(
                          suggestion.secondaryText,
                          style: context.textTheme.bodySmall?.copyWith(
                            color: context.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          Padding(padding: AppPadding.chip, child: _providerRow('Google Maps')),
        ],
      ),
    );
  }

  Widget _providerRow(String label, {Widget? trailing}) {
    return Row(
      children: [
        Image.asset(
          AppAssets.googleLogo,
          width: _providerLogoSize,
          height: _providerLogoSize,
        ),
        const SizedBox(width: AppSizes.spaceSmall),
        Expanded(
          child: Text(
            label,
            style: context.textTheme.bodySmall?.copyWith(
              color: context.textSecondary,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }

  // ------------------------------------------------------------- Pin durumu

  /// Pinin altında ne olduğu: öneri hazırlanıyor, alınamadı ya da alanlar
  /// doldu. Hata metni ve eylem [ReverseGeocodeFailure]'dan.
  List<Widget> _pinStatus() {
    final failure = controller.reverseFailure;
    final maplessOrigin = controller.maplessPinOrigin;
    return [
      if (maplessOrigin != null) ...[
        Text(
          _maplessPinNote(maplessOrigin),
          key: const ValueKey('mapless-pin-note'),
          style: context.textTheme.bodySmall?.copyWith(
            color: context.textSecondary,
          ),
        ),
        const SizedBox(height: AppSizes.spaceMedium),
      ],
      if (controller.reverseGeocoding) ...[
        Row(
          children: [
            const SizedBox.square(
              dimension: AppSizes.iconSmall,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: AppSizes.spaceSmall),
            Expanded(
              child: Text(
                'Pin için adres önerisi hazırlanıyor…',
                style: context.textTheme.bodySmall?.copyWith(
                  color: context.textSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSizes.spaceMedium),
      ],
      if (failure != null) ...[
        _strip(
          failure.message,
          actionLabel: failure.retryLabel,
          onAction: controller.retryReverse,
        ),
        const SizedBox(height: AppSizes.spaceMedium),
      ],
      if (controller.providerAttribution != null) ...[
        _providerRow(
          '${controller.providerAttribution} önerisi · Konumu ve adresi '
          'kontrol edin',
          trailing: TextButton(
            onPressed: controller.usePinOnly,
            child: const Text('Sadece pini kullan'),
          ),
        ),
        if (controller.candidateNeedsReview)
          Text(
            'Öneri bazı adres ayrıntılarını bulamadı; zorunlu alanları '
            'tamamlayın.',
            style: context.textTheme.bodySmall?.copyWith(
              color: context.textSecondary,
            ),
          ),
        if (controller.buildingNumberHintVisible)
          Text(
            'Öneri bina düzeyine inemedi; bina numarasını girin.',
            style: context.textTheme.bodySmall?.copyWith(
              color: context.textSecondary,
            ),
          ),
        const SizedBox(height: AppSizes.spaceMedium),
      ],
    ];
  }

  /// Haritasız kipte pin görünmediği için konumun kaynağı söyleniyor.
  String _maplessPinNote(MaplessPinOrigin origin) => switch (origin) {
    MaplessPinOrigin.saved => 'Kayıtlı adresinizin konumu korunuyor.',
    MaplessPinOrigin.device => 'Konum cihazınızdan alındı.',
    MaplessPinOrigin.search => 'Konum arama sonucundan alındı.',
    MaplessPinOrigin.cityCenter =>
      'Konum İstanbul merkezi olarak kaydedilecek; daha kesin bir konum için '
          'adresinizi arayın ya da "Konumumu kullan" deyin.',
  };

  Widget _strip(
    String message, {
    required String? actionLabel,
    required VoidCallback onAction,
  }) {
    return Container(
      width: double.infinity,
      padding: AppPadding.card,
      decoration: BoxDecoration(
        color: context.tileColor,
        borderRadius: AppRadius.innerCircular,
      ),
      child: Row(
        children: [
          Expanded(child: Text(message, style: context.textTheme.bodySmall)),
          if (actionLabel != null)
            TextButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- Alanlar

  List<Widget> _fields() {
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _pickerField(
              label: 'İl *',
              value: controller.city?.name,
              onTap: pickCity,
              field: AddressField.city,
            ),
          ),
          const SizedBox(width: AppSizes.spaceSmall),
          Expanded(
            child: _pickerField(
              label: 'İlçe *',
              value: controller.district?.name,
              onTap: pickDistrict,
              field: AddressField.district,
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSizes.spaceMedium),
      _textField(
        label: 'Mahalle *',
        controller: controller.neighborhood,
        field: AddressField.neighborhood,
      ),
      const SizedBox(height: AppSizes.spaceMedium),
      _textField(
        label: 'Cadde / Sokak *',
        controller: controller.thoroughfare,
        field: AddressField.thoroughfare,
      ),
      const SizedBox(height: AppSizes.spaceMedium),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _textField(
              label: 'Bina No',
              controller: controller.buildingNumber,
              field: AddressField.buildingNumber,
            ),
          ),
          const SizedBox(width: AppSizes.spaceSmall),
          Expanded(
            child: _textField(
              label: 'Site / Tesis Adı',
              controller: controller.siteName,
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSizes.spaceMedium),
      Row(
        children: [
          Expanded(
            child: _textField(label: 'Blok', controller: controller.block),
          ),
          const SizedBox(width: AppSizes.spaceSmall),
          Expanded(
            child: _textField(label: 'Kat', controller: controller.floor),
          ),
          const SizedBox(width: AppSizes.spaceSmall),
          Expanded(
            child: _textField(
              label: 'Daire',
              controller: controller.unitNumber,
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSizes.spaceMedium),
      _textField(label: 'Bina Adı', controller: controller.buildingName),
      const SizedBox(height: AppSizes.spaceMedium),
      _textField(
        label: 'Posta Kodu *',
        controller: controller.postalCode,
        field: AddressField.postalCode,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(5),
        ],
      ),
      const SizedBox(height: AppSizes.spaceMedium),
      _textField(
        label: 'Adres Tarifi',
        controller: controller.additionalDirections,
      ),
      ?_inlineError(AddressField.position),
    ];
  }

  Widget _textField({
    required String label,
    required TextEditingController controller,
    AddressField? field,
    TextInputType keyboardType = TextInputType.streetAddress,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MyTextfield(
          labelText: label,
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
        ),
        if (field != null) ?_inlineError(field),
      ],
    );
  }

  /// Dokununca liste açan alan; yazılan alanlarla aynı çerçevede.
  Widget _pickerField({
    required String label,
    required String? value,
    required VoidCallback onTap,
    required AddressField field,
  }) {
    final hasValue = value != null && value.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: AppRadius.primaryCircular,
          child: Container(
            height: AppSizes.fieldHeight,
            padding: AppPadding.primaryHorizontal,
            decoration: BoxDecoration(
              border: Border.all(color: context.dividerColor),
              borderRadius: AppRadius.primaryCircular,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    hasValue ? value : label,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodyLarge?.copyWith(
                      color: hasValue
                          ? context.textPrimary
                          : context.textSecondary,
                    ),
                  ),
                ),
                AppIcon(
                  AppIcons.chevronDown,
                  size: AppSizes.iconMedium,
                  color: context.textTertiary,
                ),
              ],
            ),
          ),
        ),
        ?_inlineError(field),
      ],
    );
  }

  Widget? _inlineError(AddressField field) {
    final message = controller.errorFor(field);
    if (message == null) return null;

    return Padding(
      padding: const EdgeInsets.only(
        left: AppPadding.primary,
        top: AppSizes.spaceTiny,
      ),
      child: Text(
        message,
        style: context.textTheme.bodySmall?.copyWith(color: AppColors.danger),
      ),
    );
  }
}
