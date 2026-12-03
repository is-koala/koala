import 'package:material_ui/material_ui.dart';
import 'package:koala/business/features/home/models/company_contact_invitation.dart';
import 'package:koala/business/features/home/services/company_contact_service.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/product/network/api_exception.dart';

/// Şirket yetkilisi daveti: yükler ve cevaplar. Kabulde profil tazelenir, şirket
/// rolü oradan okunuyor.
class CompanyInvitationViewModel extends ChangeNotifier {
  CompanyInvitationViewModel({
    required this.invitationId,
    required this._users,
    CompanyContactService? service,
  }) : _service = service ?? CompanyContactService();

  final String invitationId;
  final UserProvider _users;
  final CompanyContactService _service;

  static const String _alreadyAnsweredCode = 'INVITATION_ALREADY_ANSWERED';

  CompanyContactInvitation? _invitation;
  bool _isLoading = false;
  bool _isBusy = false;
  String? _errorMessage;
  bool _disposed = false;

  CompanyContactInvitation? get invitation => _invitation;

  bool get isLoading => _isLoading;

  bool get isBusy => _isBusy;

  String? get errorMessage => _errorMessage;

  Future<void> load() async {
    if (invitationId.isEmpty) {
      _set(() {
        _errorMessage = 'Davet bulunamadı ya da size ait değil.';
        _isLoading = false;
      });
      return;
    }

    _set(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final invitation = await _service.fetchInvitation(invitationId);
      _set(() => _invitation = invitation);
    } on ApiException catch (error) {
      _set(() => _errorMessage = CompanyContactService.messageFor(error));
    } finally {
      _set(() => _isLoading = false);
    }
  }

  /// Başarıda `null`, değilse ekrana gösterilecek hata. Davet başka yerden
  /// cevaplandıysa yeniden yüklenir.
  Future<String?> answer({required bool accepted}) async {
    if (_isBusy) return null;

    _set(() => _isBusy = true);
    try {
      final invitation = await _service.answerInvitation(
        invitationId,
        accepted: accepted,
      );
      _set(() {
        _invitation = invitation;
        _isBusy = false;
      });
      if (accepted) await _users.load(silent: true);
      return null;
    } on ApiException catch (error) {
      _set(() => _isBusy = false);
      if (error.errorCode == _alreadyAnsweredCode) await load();
      return CompanyContactService.messageFor(error);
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
