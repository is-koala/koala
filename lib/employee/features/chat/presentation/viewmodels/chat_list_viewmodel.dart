import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/chat/models/conversation.dart';
import 'package:koala/employee/features/chat/presentation/providers/chat_list_controller.dart';
import 'package:koala/employee/features/profile/repositories/user_repository.dart';

/// Sohbet listesinin ViewModel'i; çalışan ve işveren listesi aynı kuralla
/// çalışır. Liste, canlı olaylar ve varlık [ChatListController]'da; burada
/// oturum sahibi ve onun hatası var.
class ChatListViewModel extends ChangeNotifier {
  ChatListViewModel({required this._users, ChatListController? controller})
    : _controller = controller ?? ChatListController(),
      _ownsController = controller == null {
    _controller.addListener(notifyListeners);
  }

  final UserRepository _users;
  final ChatListController _controller;

  /// Testler denetleyiciyi kendisi kapatıyor.
  final bool _ownsController;

  String? _sessionError;
  bool _disposed = false;

  List<Conversation> get conversations => _controller.conversations;

  bool get isLoading => _controller.isLoading;

  /// Oturum sahibi alınamadıysa onun sebebi, yoksa listenin hatası.
  String? get errorMessage => _sessionError ?? _controller.errorMessage;

  /// Karşı taraf oturum sahibine göre belirlendiği için önce kullanıcı
  /// yüklenir.
  Future<void> load() async {
    final result = await _users.ensure();
    if (_disposed) return;

    final userId = result.valueOrNull?.id;
    if (userId == null) {
      _sessionError =
          result.errorOrNull?.message ?? 'Oturum bilgisi alınamadı.';
      notifyListeners();
      return;
    }

    if (_sessionError != null) {
      _sessionError = null;
      notifyListeners();
    }
    await _controller.load(currentUserId: userId);
  }

  /// Canlı olay gelmeyen değişiklikler (ödemeyle kurulan grup) için sessiz
  /// tazeleme.
  Future<void> refresh() => _controller.refresh();

  @override
  void dispose() {
    _disposed = true;
    _controller.removeListener(notifyListeners);
    if (_ownsController) _controller.dispose();
    super.dispose();
  }
}
