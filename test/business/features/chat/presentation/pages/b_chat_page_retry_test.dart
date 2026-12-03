import '../../../../../support/chat_page_host.dart';
import '../../../../../support/chat_page_retry_harness.dart';

void main() {
  registerChatPageRetryTests(
    role: 'İşveren sohbeti',
    currentUserId: 'employer_me',
    isEmployer: true,
    buildPage: businessChatPage,
  );
}
