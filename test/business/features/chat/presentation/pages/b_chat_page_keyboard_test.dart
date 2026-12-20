import '../../../../../support/chat_page_host.dart';
import '../../../../../support/chat_page_keyboard_harness.dart';

void main() {
  registerChatPageKeyboardTests(
    role: 'İşveren sohbeti',
    currentUserId: 'employer_me',
    isEmployer: true,
    buildPage: businessChatPage,
  );
}
