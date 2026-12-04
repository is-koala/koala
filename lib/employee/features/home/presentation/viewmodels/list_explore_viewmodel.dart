import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/home/models/job.dart';
import 'package:koala/employee/features/home/models/job_filter_selection.dart';
import 'package:koala/employee/features/home/models/job_search_query.dart';
import 'package:koala/employee/features/home/models/job_start_on.dart';
import 'package:koala/employee/features/home/repositories/job_category_repository.dart';
import 'package:koala/employee/features/home/presentation/viewmodels/job_search.dart';

/// Cihaz konumunu okur; izin yoksa ya da alınamazsa `null`.
typedef ExplorePositionReader = Future<Position?> Function();

/// Konum izni ister; verilirse `true`.
typedef ExplorePermissionRequester = Future<bool> Function();

/// Keşfet listesinin durumu: süzgeç seçimi, arama metni ve konumdan sunucu
/// sorgusu kurulur; sayfalar ve sonsuz kaydırma kendi [JobSearch]'ünde.
class ListExploreViewModel extends ChangeNotifier {
  ListExploreViewModel({
    JobSearch? search,
    required this._categories,
    ExplorePositionReader? readPosition,
    ExplorePermissionRequester? requestPermission,
  }) : _search = search ?? JobSearch(),
       _readPosition = readPosition ?? _devicePosition,
       _requestPermission = requestPermission ?? _requestDevicePermission {
    _search.addListener(notifyListeners);
  }

  final JobSearch _search;
  final JobCategoryRepository _categories;
  final ExplorePositionReader _readPosition;
  final ExplorePermissionRequester _requestPermission;

  /// Her tuşta istek dakikada 120'lik sınırı tek aramada tüketebilir.
  static const Duration searchDebounce = Duration(milliseconds: 400);

  Timer? _searchTimer;
  String _searchText = '';
  Position? _position;
  bool _disposed = false;

  /// Süzgecin uygulanmış hâli; sorgu bundan türetiliyor, tersi mümkün değil
  /// (kutudan yarıçapa dönülemez).
  JobFilterSelection _selection = const JobFilterSelection();

  JobFilterSelection get selection => _selection;

  String get searchText => _searchText;

  /// İzin yoksa mesafe süzgeci ve "En yakın" kapalı.
  bool get hasLocation => _position != null;

  List<Job> get jobs => _search.jobs;

  bool get isLoading => _search.isLoading;

  bool get hasMore => _search.hasMore;

  String? get errorMessage => _search.errorMessage;

  int get totalElements => _search.totalElements;

  JobSearchQuery get query => _search.query;

  List<JobCategory> get categories => _categories.categories;

  /// İlk açılış: süzgeç açıldığında kategoriler hazır olsun; konum gelince
  /// sorgu mesafeyle yeniden kurulur.
  void load() {
    _categories.load();
    _search.load();
    unawaited(_resolvePosition());
  }

  Future<void> refresh() => _search.load(silent: true);

  void retry() => _search.load();

  void loadMore() => _search.loadMore();

  /// Arama metni değişti; istek yazma bitince gider.
  void setSearchText(String text) {
    if (text == _searchText) return;
    _searchText = text;
    notifyListeners();
    _searchTimer?.cancel();
    _searchTimer = Timer(searchDebounce, _applyQuery);
  }

  void clearSearch() {
    _searchTimer?.cancel();
    _searchText = '';
    notifyListeners();
    _applyQuery();
  }

  void applySelection(JobFilterSelection selection) => _select(selection);

  void setSort(JobSortOption sort) => _select(_selection.copyWith(sort: sort));

  void setStartOn(JobStartOn? startOn) =>
      _select(_selection.copyWith(startOn: startOn));

  void removeFilter(JobFilterField field) => _select(_selection.without(field));

  void clearFilters() => _select(_selection.cleared());

  void _select(JobFilterSelection selection) {
    _selection = selection;
    notifyListeners();
    _applyQuery();
  }

  /// Mesafe süzgeci izinsiz çalışmaz; izin yoksa sessizce yok sayılmamalı.
  Future<bool> requestLocation() async {
    if (!await _requestPermission()) return false;
    await _resolvePosition();
    return hasLocation;
  }

  Future<void> _resolvePosition() async {
    final position = await _readPosition();
    if (_disposed) return;
    _position = position;
    notifyListeners();
    if (position != null) _applyQuery();
  }

  void _applyQuery() {
    if (_disposed) return;
    _search.applyQuery(
      _selection.toQuery(
        searchText: _searchText,
        latitude: _position?.latitude,
        longitude: _position?.longitude,
      ),
    );
  }

  static Future<Position?> _devicePosition() async {
    try {
      return await Geolocator.getCurrentPosition();
    } catch (_) {
      return null;
    }
  }

  static Future<bool> _requestDevicePermission() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return permission != LocationPermission.denied &&
          permission != LocationPermission.deniedForever;
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _searchTimer?.cancel();
    _search.removeListener(notifyListeners);
    _search.dispose();
    super.dispose();
  }
}
