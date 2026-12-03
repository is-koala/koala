import 'package:flutter/foundation.dart';
import 'package:koala/employee/features/auth/models/current_user.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/employee/features/settings/models/identity_declaration.dart';
import 'package:koala/employee/features/settings/models/identity_document_error.dart';
import 'package:koala/employee/features/settings/models/identity_photo.dart';
import 'package:koala/employee/features/settings/models/identity_photo_slot.dart';
import 'package:koala/employee/features/settings/models/identity_review.dart';
import 'package:koala/employee/features/settings/presentation/providers/identity_review_provider.dart';
import 'package:koala/employee/features/settings/services/identity_document_service.dart';
import 'package:koala/employee/features/settings/services/identity_photo_picker.dart';
import 'package:koala/product/models/upload_progress.dart';
import 'package:koala/product/network/api_exception.dart';

enum IdentityDocumentsStage {
  loading,
  loadFailed,
  form,
  uploading,
  pending,
  approved,
}

class IdentityDocumentsFailure {
  const IdentityDocumentsFailure(this.message, {this.showSupport = false});

  final String message;

  final bool showSupport;
}

/// Gönderimden sonra ekranın vereceği bildirim. Hata formun içinde
/// [IdentityDocumentsViewModel.failure] olarak kalır, burada gelmez.
typedef IdentityDocumentsNotice = ({
  String message,
  bool isInfo,

  /// Kullanıcı zaten doğrulanmış: ekran `true` ile kapanır.
  bool closesVerified,
});

/// Fotoğraflı kimlik doğrulama: beyan, dört kare, tek istek; personel
/// onayından sonra kimlik damgalanır.
class IdentityDocumentsViewModel extends ChangeNotifier {
  IdentityDocumentsViewModel({
    required this._users,
    required this._identityReview,
    IdentityDocumentService? service,
    IdentityPhotoPicker? picker,
  }) : _service = service ?? IdentityDocumentService(),
       _picker = picker ?? const IdentityPhotoPicker();

  final UserProvider _users;
  final IdentityReviewProvider _identityReview;
  final IdentityDocumentService _service;
  final IdentityPhotoPicker _picker;
  bool _disposed = false;

  /// Kayıttaki değerler çoğu kullanıcıda kimliktekiyle aynı; form bununla
  /// dolar.
  CurrentUser get user => _users.requireUser;

  final Map<IdentityPhotoSlot, IdentityPhoto> _photos = {};
  Map<IdentityPhotoSlot, IdentityPhoto> get photos => Map.unmodifiable(_photos);

  IdentityDocumentsStage _stage = IdentityDocumentsStage.loading;
  IdentityDocumentsStage get stage => _stage;

  IdentityReview? _review;
  IdentityReview? get review => _review;

  String? _loadError;
  String? get loadError => _loadError;

  IdentityDocumentsFailure? _failure;
  IdentityDocumentsFailure? get failure => _failure;

  /// Toplam bilinmiyorsa `null`, çubuk belirsiz.
  double? _progress;
  double? get progress => _progress;

  bool _isRefreshing = false;
  bool get isRefreshing => _isRefreshing;

  bool canSubmit(IdentityDeclaration declaration) =>
      _stage == IdentityDocumentsStage.form &&
      declaration.isComplete &&
      _photos.length == IdentityPhotoSlot.values.length;

  /// Açılışta başlayan okuma sürüyorsa beklenir, bitmişse yeniden sorulur;
  /// durum şimdiki olmalı.
  Future<void> load() async {
    _set(() {
      _stage = IdentityDocumentsStage.loading;
      _loadError = null;
    });

    await _identityReview.load(silent: true);
    if (_disposed) return;

    if (!_identityReview.hasLoaded) {
      _set(() {
        _loadError = _identityReview.errorMessage;
        _stage = IdentityDocumentsStage.loadFailed;
      });
      return;
    }

    _applyReview(_identityReview.review);
  }

  /// Kullanıcı zaten doğrulanmışsa onay görünümü: bayrak son söz.
  void _applyReview(IdentityReview? current) {
    _set(() {
      _review = current;
      if (user.identityVerified || (current?.isApproved ?? false)) {
        _stage = IdentityDocumentsStage.approved;
      } else if (current?.isPending ?? false) {
        _stage = IdentityDocumentsStage.pending;
      } else {
        _stage = IdentityDocumentsStage.form;
      }
    });
  }

  // ---------------------------------------------------------------- Kareler

  /// Kareyi kaynaktan alır. Politika reddederse sebep döner, kare eklenmez;
  /// vazgeçildiyse ya da kabul edildiyse `null`.
  Future<String?> pick(
    IdentityPhotoSlot slot,
    IdentityPhotoSource source,
  ) async {
    final candidate = await _picker.pick(slot, source);
    if (candidate == null || _disposed) return null;

    final (:photo, :rejection) = IdentityPhotoPolicy.accept(candidate);
    final refused =
        rejection ??
        IdentityPhotoPolicy.checkTotal([
          for (final entry in _photos.entries)
            if (entry.key != slot) entry.value,
          photo!,
        ]);
    if (refused != null) return refused.message;

    _set(() {
      _photos[slot] = photo!;
      _failure = null;
    });
    return null;
  }

  void remove(IdentityPhotoSlot slot) => _set(() => _photos.remove(slot));

  // --------------------------------------------------------------- Gönderim

  /// Gönderilemiyorsa ya da hata formda gösterilecekse `null`.
  Future<IdentityDocumentsNotice?> submit(
    IdentityDeclaration declaration,
  ) async {
    if (!canSubmit(declaration)) return null;

    _set(() {
      _stage = IdentityDocumentsStage.uploading;
      _failure = null;
      _progress = 0;
    });

    try {
      final opened = await _service.submit(
        identity: declaration,
        photos: Map.of(_photos),
        onProgress: (sent, total) =>
            _set(() => _progress = uploadFraction(sent, total)),
      );
      if (_disposed) return null;

      _identityReview.apply(opened);
      _applyReview(opened);
      return (
        message: 'Belgelerin incelemeye alındı',
        isInfo: false,
        closesVerified: false,
      );
    } on ApiException catch (error) {
      if (_disposed) return null;
      return _handleSubmitFailure(error);
    } finally {
      _set(() => _progress = null);
    }
  }

  /// Tanınan kodda bizim metin ve eylem; tanınmayanda sunucunun metni.
  Future<IdentityDocumentsNotice?> _handleSubmitFailure(
    ApiException error,
  ) async {
    final known = IdentityDocumentError.of(error);

    switch (known?.action) {
      case IdentityDocumentAction.showStatus:
        // Okuma da düşerse form ve mesaj kalır.
        await _identityReview.load(silent: true);
        if (_disposed) return null;
        if (_identityReview.hasLoaded && _identityReview.review != null) {
          _applyReview(_identityReview.review);
          return (message: known!.message, isInfo: true, closesVerified: false);
        }
        _showFailure(known!.message);

      case IdentityDocumentAction.alreadyVerified:
        await _users.load(silent: true);
        if (_disposed) return null;
        return (message: known!.message, isInfo: false, closesVerified: true);

      case IdentityDocumentAction.contactSupport:
        _showFailure(known!.message, showSupport: true);

      case IdentityDocumentAction.reselectPhotos:
      case IdentityDocumentAction.retry:
        _showFailure(known!.message);

      case null:
        _showFailure(error.message);
    }
    return null;
  }

  void _showFailure(String message, {bool showSupport = false}) {
    _set(() {
      _failure = IdentityDocumentsFailure(message, showSupport: showSupport);
      _stage = IdentityDocumentsStage.form;
    });
  }

  // ------------------------------------------------------------------ Durum

  /// Okuma düşerse sebep döner, görünüm değişmez.
  Future<String?> refreshStatus() async {
    _set(() => _isRefreshing = true);
    await _identityReview.load(silent: true);
    if (_disposed) return null;
    _set(() => _isRefreshing = false);

    final message = _identityReview.errorMessage;
    if (message != null && !_identityReview.hasLoaded) return message;

    _applyReview(_identityReview.review);
    return null;
  }

  /// `/users/me` tazelenir; çağıran taze bayrağa bakar.
  Future<void> refreshUser() => _users.load(silent: true);

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
