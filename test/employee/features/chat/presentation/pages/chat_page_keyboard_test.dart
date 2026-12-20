import '../../../../../support/chat_page_host.dart';
import '../../../../../support/chat_page_keyboard_harness.dart';

void main() {
  registerChatPageKeyboardTests(
    role: 'Çalışan sohbeti',
    currentUserId: 'user_me',
    isEmployer: false,
    buildPage: employeeChatPage,
  );
}
