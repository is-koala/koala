import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/auth/services/legal_service.dart';
import 'package:koala/employee/features/jobs/presentation/providers/boarding_queue_provider.dart';
import 'package:koala/product/models/account_deletion.dart';
import 'package:koala/product/network/api_exception.dart';

typedef AccountDeletionRequest = Future<AccountDeletion> Function({
  String? reason,
});

/// Hesap silme talebi. Silme anlık değil (bekleme süresi, açık
/// yükümlülükler); bu yüzden oturum kapanmaz.
class AccountDeletionViewModel extends ChangeNotifier {
  /// [request] testin gerçek HTTP olmadan gözleyebilmesi için.
  AccountDeletionViewModel({
    BoardingQueueProvider? boardingQueue,
    AccountDeletionRequest? request,
  }) : _request =
           request ??
           (({String? reason}) =>
               _requestDeletion(boardingQueue, reason: reason));

  final AccountDeletionRequest _request;

  bool _isLoading = false;
  AccountDeletion? _deletion;
  String? _errorMessage;
  bool _disposed = false;

  bool get isLoading => _isLoading;

  /// Talep alındıysa sonucu.
  AccountDeletion? get deletion => _deletion;

  String? get errorMessage => _errorMessage;

  /// Talep kabul edilince cihazda bekleyen biniş okutmaları (token ve konum
  /// taşıyorlar) silinir (#217).
  static Future<AccountDeletion> _requestDeletion(
    BoardingQueueProvider? queue, {
    String? reason,
  }) async {
    final deletion = await LegalService().requestAccountDeletion(
      reason: reason,
    );
    await queue?.purgeActiveUser();
    return deletion;
  }

  Future<void> request(String reason) async {
    if (_isLoading) return;
    _set(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final trimmed = reason.trim();
    try {
      final deletion = await _request(reason: trimmed.isEmpty ? null : trimmed);
      _set(() => _deletion = deletion);
    } on ApiException catch (error) {
      _set(() => _errorMessage = error.message);
    } finally {
      _set(() => _isLoading = false);
    }
  }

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
