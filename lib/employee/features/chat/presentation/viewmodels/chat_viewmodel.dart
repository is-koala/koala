import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/chat/models/chat_participant.dart';
import 'package:koala/employee/features/chat/models/conversation.dart';
import 'package:koala/employee/features/chat/models/message.dart';
import 'package:koala/employee/features/chat/models/message_sender.dart';
import 'package:koala/employee/features/chat/models/messaging_availability.dart';
import 'package:koala/employee/features/chat/presentation/providers/chat_thread_controller.dart';
import 'package:koala/employee/features/profile/repositories/user_repository.dart';

/// Sohbet ekranı; iki kabuk da kullanıyor, fark [asEmployer]. Mesajlar, canlı
/// bağlantı ve kapı [thread]'de.
class ChatViewModel extends ChangeNotifier {
  /// [thread] verilmezse kurulur ve burada kapatılır; verilirse sahibi
  /// dışarıda.
  ChatViewModel({
    required this.chat,
    required this.asEmployer,
    required this._users,
    ChatThreadController? thread,
  }) : _ownsThread = thread == null,
       thread =
           thread ??
           ChatThreadController(
             conversationId: chat.id,
             participants: chat.participants,
           ) {
    if (this.thread.conversationId != chat.id) {
      throw ArgumentError.value(
        this.thread.conversationId,
        'thread.conversationId',
        'Sohbet kimliğiyle aynı olmalı: ${chat.id}',
      );
    }
    this.thread.addListener(notifyListeners);
  }

  final Conversation chat;

  /// Kapının metni tarafa göre değişiyor.
  final bool asEmployer;

  final UserRepository _users;
  final ChatThreadController thread;
  final bool _ownsThread;

  String? _sessionError;
  bool _disposed = false;

  String? get currentUserId => _users.user?.id;

  /// Oturum sahibi alınamadıysa; liste boşken hata olarak çizilir.
  String? get errorMessage => _sessionError ?? thread.errorMessage;

  /// Kutunun yerine geçecek açıklama. Öncelik: sunucunun az önceki kapısı >
  /// listedeki `closed` > engel.
  String? get composerNotice {
    final gate =
        thread.gate ?? (chat.closed ? MessagingAvailability.closed : null);
    if (gate != null) return gate.noteFor(asEmployer: asEmployer);
    return thread.blockedMessage;
  }

  /// Kilit sebebi kapı mı, engel mi. Kapı hata değil, akışın beklenen durağı;
  /// şerit bilgi ikonuyla çizilir.
  bool get isComposerGated =>
      thread.gate != null || (chat.closed && thread.blockedMessage == null);

  /// Kendi mesajında ve ikili sohbette `null`; kimin yazdığı hizadan belli.
  MessageSender? senderFor(Message message) =>
      chat.isGroup && !message.isMe ? thread.senderOf(message) : null;

  /// İkili sohbette boş; orada okundu `readAt` üzerinden.
  List<ChatParticipant> readersFor(Message message) =>
      chat.isGroup && message.isMe ? thread.readersOf(message) : const [];

  /// Peş peşe balonlar yakın dursun; grupta iki farklı karşı tarafı ayırmak
  /// için gönderen kimliğine bakılıyor.
  static bool isNextSameSender(List<Message> messages, int index) =>
      index < messages.length - 1 &&
      messages[index + 1].senderId == messages[index].senderId;

  /// "Ben mi gönderdim" oturum sahibine göre; önce kullanıcı gerekiyor.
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
    await thread.load(currentUserId: userId);
  }

  /// Gönderilmediyse ve söylenecek bir şey varsa [error] dolu. Kapı hatası
  /// şeritteki cümleyle aynı olsun diye tarafa göre seçiliyor.
  Future<({bool sent, String? error})> send(String text) async {
    final sent = await thread.send(text);
    if (sent) return (sent: true, error: null);
    final error =
        thread.gate?.noteFor(asEmployer: asEmployer) ?? thread.errorMessage;
    return (sent: false, error: error);
  }

  @override
  void dispose() {
    _disposed = true;
    thread.removeListener(notifyListeners);
    if (_ownsThread) thread.dispose();
    super.dispose();
  }
}
