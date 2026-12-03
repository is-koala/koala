import 'package:material_ui/material_ui.dart';
import 'package:koala/business/features/chat/presentation/pages/b_chat_page.dart';
import 'package:koala/employee/features/chat/models/conversation.dart';
import 'package:koala/employee/features/chat/presentation/pages/chat_page.dart';
import 'package:koala/employee/features/chat/presentation/providers/chat_thread_controller.dart';
import 'package:koala/employee/features/chat/presentation/viewmodels/chat_viewmodel.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/product/widgets/view_model_host.dart';
import 'package:provider/provider.dart';

/// Rotadaki gibi kurulan sohbet sayfası. Anahtar [thread]: üst widget başka
/// konuşma verirse sayfa yeni ViewModel'le kurulur.
Widget employeeChatPage(Conversation chat, ChatThreadController? thread) =>
    _host(chat, thread, asEmployer: false);

Widget businessChatPage(Conversation chat, ChatThreadController? thread) =>
    _host(chat, thread, asEmployer: true);

Widget _host(
  Conversation chat,
  ChatThreadController? thread, {
  required bool asEmployer,
}) {
  return ViewModelHost(
    key: ObjectKey(thread),
    create: (context) => ChatViewModel(
      chat: chat,
      asEmployer: asEmployer,
      users: context.read<UserProvider>(),
      thread: thread,
    ),
    builder: (context, viewModel) => asEmployer
        ? BChatPage(viewModel: viewModel)
        : ChatPage(viewModel: viewModel),
  );
}
