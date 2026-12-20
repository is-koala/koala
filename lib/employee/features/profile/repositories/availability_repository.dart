import 'package:material_ui/material_ui.dart';
import 'package:koala/product/services/availability_service.dart';
import 'package:koala/product/models/availability.dart';
import 'package:koala/product/models/availability_day.dart';
import 'package:koala/product/models/availability_exception.dart';
import 'package:koala/product/models/availability_slot.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/utils/result.dart';

/// Müsaitlik kaydı ve haftalık taslak; profil sekmesi ve müsaitlik ekranı aynı
/// kaydı okur. Taslak burada: `PUT` kısmi değil, her zaman **bütün** hafta
/// gidiyor. Yükleniyor/kaydediliyor/hata durumu ekranındır.
class AvailabilityRepository extends ChangeNotifier {
  AvailabilityRepository({AvailabilityService? service})
    : _service = service ?? AvailabilityService();

  static const int _maximumSlotCount = 50;
  static const int _maximumNoteLength = 255;

  final AvailabilityService _service;
  final List<AvailabilitySlot> _draftSlots = [];

  Availability? _availability;
  String? _loadedUserId;
  int _stateGeneration = 0;
  Future<Result<Availability>>? _loading;
  bool _isSaving = false;

  Availability? get availability => _availability;

  List<AvailabilitySlot> get draftSlots => List.unmodifiable(_draftSlots);

  bool isLoadedFor(String userId) =>
      _loadedUserId == userId && _availability != null;

  List<AvailabilitySlot> slotsForDay(AvailabilityDay day) =>
      _draftSlots.where((slot) => slot.day == day).toList(growable: false);

  /// Süren yükleme varsa onu bekler.
  Future<Result<Availability>> load(String userId) {
    final pending = _loading;
    if (pending != null) return pending;

    late final Future<Result<Availability>> loading;
    loading = _fetch(userId).whenComplete(() {
      if (identical(_loading, loading)) _loading = null;
    });
    return _loading = loading;
  }

  Future<Result<Availability>> _fetch(String userId) async {
    final generation = ++_stateGeneration;
    final result = await Result.guard(() => _service.fetchForUser(userId));
    if (generation != _stateGeneration) {
      return const Result.failure(ApiException.sessionChanged);
    }
    if (result case Ok(value: final availability)) {
      _availability = availability;
      _loadedUserId = userId;
      _draftSlots
        ..clear()
        ..addAll(_ordered(availability.slots));
      notifyListeners();
    }
    return result;
  }

  bool replaceDaySlots(
    String userId,
    AvailabilityDay day,
    List<AvailabilitySlot> slots,
  ) {
    if (!_canMutate(userId) || _isSaving) return false;

    _draftSlots
      ..removeWhere((slot) => slot.day == day)
      ..addAll(slots.map((slot) => slot.copyWith(day: day)));
    _draftSlots.sort(_compareSlots);
    notifyListeners();
    return true;
  }

  Future<Result<void>> saveWeekly(String userId) async {
    if (!_canMutate(userId)) return _notEditable;

    final validationMessage = _validateSlots(_draftSlots);
    if (validationMessage != null) return _invalid(validationMessage);

    return _runSave<Availability>(
      userId: userId,
      request: () => _service.replaceSlots(_ordered(_draftSlots)),
      apply: (saved) {
        // Haftalık `PUT` istisnaları boş döndürüyor; eldeki liste korunur.
        _availability = Availability(
          slots: saved.slots,
          exceptions: _availability?.exceptions ?? const [],
        );
        _draftSlots
          ..clear()
          ..addAll(_ordered(saved.slots));
      },
    );
  }

  /// Aynı tarihteki kayıt varsa günceller.
  Future<Result<void>> saveException({
    required String userId,
    required DateTime date,
    required bool available,
    String? note,
  }) async {
    if (!_canMutate(userId)) return _notEditable;

    final today = DateUtils.dateOnly(DateTime.now());
    final selectedDate = DateUtils.dateOnly(date);
    if (selectedDate.isBefore(today)) {
      return _invalid('Geçmiş bir tarih için istisna ekleyemezsin.');
    }
    if ((note?.length ?? 0) > _maximumNoteLength) {
      return _invalid('Not en fazla 255 karakter olabilir.');
    }

    return _runSave<AvailabilityException>(
      userId: userId,
      request: () => _service.saveException(
        date: selectedDate,
        available: available,
        note: note,
      ),
      apply: (saved) {
        final exceptions = [
          ...?_availability?.exceptions.where(
            (item) => !DateUtils.isSameDay(item.date, saved.date),
          ),
          saved,
        ]..sort((left, right) => left.date.compareTo(right.date));

        _availability = Availability(
          slots: _availability?.slots ?? const [],
          exceptions: exceptions,
        );
      },
    );
  }

  Future<Result<void>> deleteException(String userId, String exceptionId) {
    return _runSave<void>(
      userId: userId,
      request: () => _service.deleteException(exceptionId),
      apply: (_) {
        _availability = Availability(
          slots: _availability?.slots ?? const [],
          exceptions: [
            ...?_availability?.exceptions.where(
              (item) => item.id != exceptionId,
            ),
          ],
        );
      },
    );
  }

  void clear() {
    _stateGeneration++;
    _availability = null;
    _loadedUserId = null;
    _draftSlots.clear();
    _loading = null;
    _isSaving = false;
    notifyListeners();
  }

  /// Yükleme sürerken ya da kayıt başka kullanıcınınken düzenleme yok.
  bool _canMutate(String userId) => _loading == null && isLoadedFor(userId);

  static const Result<void> _notEditable = Result.failure(
    ApiException.sessionChanged,
  );

  static Result<void> _invalid(String message) => Result.failure(
    ApiException(message: message, type: ApiErrorType.validation),
  );

  Future<Result<void>> _runSave<T>({
    required String userId,
    required Future<T> Function() request,
    required void Function(T value) apply,
  }) async {
    if (_isSaving || !_canMutate(userId)) return _notEditable;

    final generation = _stateGeneration;
    _isSaving = true;
    final result = await Result.guard(request);
    if (generation != _stateGeneration || !isLoadedFor(userId)) {
      return _notEditable;
    }
    _isSaving = false;
    switch (result) {
      case Ok(:final value):
        apply(value);
        notifyListeners();
        return const Result.ok(null);
      case Failure(:final error):
        return Result.failure(error);
    }
  }

  static String? _validateSlots(List<AvailabilitySlot> slots) {
    if (slots.length > _maximumSlotCount) {
      return 'En fazla 50 saat aralığı ekleyebilirsin.';
    }

    try {
      for (final slot in slots) {
        if (slot.startMinutes >= slot.endMinutes) {
          return 'Bitiş saati başlangıç saatinden sonra olmalı.';
        }
      }

      final ordered = _ordered(slots);
      for (var index = 1; index < ordered.length; index++) {
        final previous = ordered[index - 1];
        final current = ordered[index];
        if (previous.day == current.day &&
            current.startMinutes < previous.endMinutes) {
          return 'Aynı gün içindeki saat aralıkları çakışamaz.';
        }
      }
    } on FormatException {
      return 'Saat bilgisi geçerli değil.';
    }

    return null;
  }

  static List<AvailabilitySlot> _ordered(List<AvailabilitySlot> slots) {
    return [...slots]..sort(_compareSlots);
  }

  static int _compareSlots(AvailabilitySlot left, AvailabilitySlot right) {
    final dayComparison = left.day.order.compareTo(right.day.order);
    if (dayComparison != 0) return dayComparison;
    return left.startMinutes.compareTo(right.startMinutes);
  }
}
