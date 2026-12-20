import '../../../../../support/chat_page_host.dart';
import '../../../../../support/chat_page_realtime_harness.dart';

void main() {
  registerChatPageRealtimeTests(
    role: 'İşveren sohbeti',
    currentUserId: 'employer_me',
    isEmployer: true,
    buildPage: businessChatPage,
  );
}
