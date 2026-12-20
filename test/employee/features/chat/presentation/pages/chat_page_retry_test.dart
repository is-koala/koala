import '../../../../../support/chat_page_host.dart';
import '../../../../../support/chat_page_retry_harness.dart';

void main() {
  registerChatPageRetryTests(
    role: 'Çalışan sohbeti',
    currentUserId: 'user_me',
    isEmployer: false,
    buildPage: employeeChatPage,
  );
}
